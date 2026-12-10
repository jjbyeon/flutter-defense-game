import 'dart:math';

import '../data/tower_def.dart';
import 'board.dart';
import 'combat.dart';
import 'economy.dart';
import 'field.dart';
import 'mana.dart';
import 'monster.dart';
import 'tower.dart';
import 'utility.dart';

/// 공격 한 번의 결과. 화면 연출(공격선, 스킬 표시)에 쓴다.
class AttackEvent {
  const AttackEvent({
    required this.towerId,
    required this.from,
    required this.to,
    required this.isSkill,
    required this.isArea,
  });

  final int towerId;
  final Cell from;
  final Point<double> to;
  final bool isSkill;
  final bool isArea;
}

/// 타워별 전투 상태: 다음 공격까지 남은 시간과 마나.
class TowerCombatState {
  TowerCombatState(Tower tower) : mana = ManaGauge(tower.def.maxMana);

  final ManaGauge mana;
  double cooldown = 0;
}

/// 타워 공격 처리. 순수 로직이라 Flame 없이 테스트한다.
///
/// 초안 규칙 (기획서에 없음):
/// - 사거리: 타워 중심에서 [range] 칸 (기본 3칸. 가운데 타워도 길에 닿는다)
/// - 타겟: 사거리 안에서 가장 멀리 간(먼저 나온) 몬스터
/// - 범위 공격·범위 스킬: 대상 주변 [splashRadius] 칸 안 모두
class Battle {
  Battle({required this.field, Random? rng}) : rng = rng ?? Random();

  static const double range = 3.0;
  static const double splashRadius = 1.0;

  final Field field;
  final Random rng;
  final Map<int, TowerCombatState> _states = {};

  BoardLayout get layout => field.layout;

  TowerCombatState stateOf(Tower t) =>
      _states.putIfAbsent(t.id, () => TowerCombatState(t));

  /// 사라진 타워(판매·합성 재료)의 상태를 정리한다.
  void prune(Iterable<Tower> alive) {
    final ids = {for (final t in alive) t.id};
    _states.removeWhere((id, _) => !ids.contains(id));
  }

  static Point<double> cellCenter(Cell c) => Point(c.x + 0.5, c.y + 0.5);

  /// 사거리 안 타겟. 없으면 null.
  Monster? findTarget(Cell cell) {
    final center = cellCenter(cell);
    Monster? best;
    for (final m in field.monsters) {
      if (!m.isAlive) continue;
      if (layout.positionAt(m.distance).distanceTo(center) > range) continue;
      if (best == null || m.distance > best.distance) best = m;
    }
    return best;
  }

  List<Monster> _splash(Monster target) {
    final p = layout.positionAt(target.distance);
    return [
      for (final m in field.monsters)
        if (m.isAlive && layout.positionAt(m.distance).distanceTo(p) <= splashRadius) m,
    ];
  }

  /// [dt] 초 진행. 이번 프레임의 공격 이벤트와 처치 보상 골드를 돌려준다.
  ({List<AttackEvent> events, int gold}) update(
    double dt,
    Map<Cell, Tower> towers, {
    double upgradeBonus = 0,
  }) {
    final events = <AttackEvent>[];
    var gold = 0;
    towers.forEach((cell, tower) {
      final state = stateOf(tower);
      state.cooldown -= dt;
      if (state.cooldown > 0) return;
      final target = findTarget(cell);
      if (target == null) {
        state.cooldown = 0; // 대기: 적이 들어오면 바로 쏜다
        return;
      }
      state.cooldown += tower.attackInterval;
      if (state.cooldown < 0) state.cooldown = 0;

      final isSkill = tower.skillId != null && state.mana.onAttackTurn();
      final result = _attack(tower, target, isSkill, upgradeBonus);
      for (final m in result.killed) {
        gold += killReward(m);
      }
      events.add(AttackEvent(
        towerId: tower.id,
        from: cell,
        to: layout.positionAt(target.distance),
        isSkill: isSkill,
        isArea: result.area,
      ));
    });
    return (events: events, gold: gold);
  }

  /// 처치 보상: 일반 몹은 처치 골드, 보스는 보스 골드 (나온 라운드 기준).
  static int killReward(Monster m) => m.isBoss
      ? Economy.bossGold(m.spawnRound)
      : Economy.killGold(m.spawnRound);

  ({List<Monster> killed, bool area}) _attack(
    Tower tower,
    Monster target,
    bool isSkill,
    double upgradeBonus,
  ) {
    final atk = tower.finalAttack(upgradeBonus: upgradeBonus);
    final ratio = tower.attackRatio(upgradeBonus: upgradeBonus);
    final skill = isSkill ? _skill(tower) : null;
    final area = skill?.area ?? tower.def.attackStyle == AttackStyle.area;
    final targets = area ? _splash(target) : [target];
    final utilityScale =
        skill != null && skill.kind == SkillKind.utility ? skill.coefficient : 1.0;

    final killed = <Monster>[];
    for (final m in targets) {
      final type = typeMultiplier(tower.def.attackType, m.armorType);
      final dmg = skill != null && skill.kind == SkillKind.damage
          ? skillDamage(
              finalAttack: atk,
              skillCoefficient: skill.coefficient,
              enemyArmor: m.currentArmor,
              typeMultiplier: type,
            )
          : basicDamage(finalAttack: atk, enemyArmor: m.currentArmor, typeMultiplier: type);
      _applyUtility(tower, m, ratio * utilityScale);
      if (m.takeDamage(dmg)) killed.add(m);
    }
    return (killed: killed, area: area);
  }

  SkillDef? _skill(Tower tower) => tower.skill;

  void _applyUtility(Tower tower, Monster m, double ratio) {
    final kind = tower.def.utility;
    // 흔함은 옵션이 없어 유틸도 없다.
    if (kind == null || !tower.tier.hasOptions) return;
    final value = utilityEffect(kind, attackRatio: ratio, isBoss: m.isBoss);
    if (kind == UtilityKind.stun) {
      if (rng.nextDouble() < value) m.effects.apply(UtilityKind.stun, 1);
    } else {
      m.effects.apply(kind, value);
    }
  }
}
