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
    this.radius = 0,
    this.chain = const [],
    this.skillName,
  });

  final int towerId;
  final Cell from;
  final Point<double> to;
  final bool isSkill;
  final bool isArea;

  /// 범위 연출 반경 (칸).
  final double radius;

  /// 연쇄 공격이 튄 위치들.
  final List<Point<double>> chain;
  final String? skillName;
}

/// 타워별 전투 상태: 다음 공격까지 남은 시간, 마나, 받은 가속.
class TowerCombatState {
  TowerCombatState(Tower tower) : mana = ManaGauge(tower.def.maxMana);

  final ManaGauge mana;
  double cooldown = 0;
  double haste = 0;
  double hasteLeft = 0;
}

/// 장판 (화염 장판, 눈보라): 일정 시간 범위 안 적에게 초당 피해.
class Zone {
  Zone({
    required this.center,
    required this.radius,
    required this.dps,
    required this.remaining,
    required this.attackType,
    this.utility,
    this.utilityValue = 0,
  });

  final Point<double> center;
  final double radius;
  final double dps;
  double remaining;
  final AttackType attackType;
  final UtilityKind? utility;
  final double utilityValue;
}

/// 타워 공격 처리. 순수 로직이라 Flame 없이 테스트한다.
///
/// - 사거리: 타워 정의의 [TowerDef.range] (중심에서 칸 단위)
/// - 타겟: 사거리 안에서 가장 멀리 간(먼저 나온) 몬스터
/// - 평타: single / area(반경) / chain(가까운 순 N마리)
/// - 스킬: [SkillDef] 부품 조합 (대상, 계수, 타수, 유틸, 빙결, 장판, 넉백, 가속)
class Battle {
  Battle({required this.field, Random? rng}) : rng = rng ?? Random();

  /// 범위 연출 기본값 (평타 area 반경은 타워 정의를 따른다).
  static const double splashRadius = 1.0;

  final Field field;
  final Random rng;
  final Map<int, TowerCombatState> _states = {};
  final List<Zone> zones = [];

  BoardLayout get layout => field.layout;

  TowerCombatState stateOf(Tower t) =>
      _states.putIfAbsent(t.id, () => TowerCombatState(t));

  /// 사라진 타워(판매·합성 재료)의 상태를 정리한다.
  void prune(Iterable<Tower> alive) {
    final ids = {for (final t in alive) t.id};
    _states.removeWhere((id, _) => !ids.contains(id));
  }

  static Point<double> cellCenter(Cell c) => Point(c.x + 0.5, c.y + 0.5);

  Point<double> posOf(Monster m) => layout.positionAt(m.distance);

  /// 사거리 안 타겟. 없으면 null.
  Monster? findTarget(Cell cell, double range) {
    final center = cellCenter(cell);
    Monster? best;
    for (final m in field.monsters) {
      if (!m.isAlive) continue;
      if (posOf(m).distanceTo(center) > range) continue;
      if (best == null || m.distance > best.distance) best = m;
    }
    return best;
  }

  List<Monster> _within(Point<double> p, double radius) => [
        for (final m in field.monsters)
          if (m.isAlive && posOf(m).distanceTo(p) <= radius) m,
      ];

  /// 대상과 가까운 순으로 [count] 마리 (대상 포함).
  List<Monster> _chain(Monster target, int count) {
    final p = posOf(target);
    final others = field.monsters.where((m) => m.isAlive && m != target).toList()
      ..sort((a, b) => posOf(a).distanceTo(p).compareTo(posOf(b).distanceTo(p)));
    return [target, ...others.take(count - 1)];
  }

  /// 길의 어느 변에 있는지 (0 위, 1 오른쪽, 2 아래, 3 왼쪽).
  int _sideOf(Monster m) {
    final side = (layout.gridSize - 1).toDouble();
    final d = m.distance % layout.loopLength;
    return min((d / side).floor(), 3);
  }

  /// [dt] 초 진행. 이번 프레임의 공격 이벤트와 처치 보상 골드를 돌려준다.
  /// [upgradeBonusOf] 는 타워별 등급 공통 강화 보너스.
  ({List<AttackEvent> events, int gold}) update(
    double dt,
    Map<Cell, Tower> towers, {
    double Function(Tower tower)? upgradeBonusOf,
  }) {
    final events = <AttackEvent>[];
    final killed = <Monster>[];

    _tickZones(dt, killed);

    towers.forEach((cell, tower) {
      final state = stateOf(tower);
      if (state.hasteLeft > 0) {
        state.hasteLeft -= dt;
        if (state.hasteLeft <= 0) state.haste = 0;
      }
      state.cooldown -= dt;
      if (state.cooldown > 0) return;
      final target = findTarget(cell, tower.def.range);
      if (target == null) {
        state.cooldown = 0; // 대기: 적이 들어오면 바로 쏜다
        return;
      }
      state.cooldown += tower.attackInterval / (1 + state.haste);
      if (state.cooldown < 0) state.cooldown = 0;

      final upgradeBonus = upgradeBonusOf?.call(tower) ?? 0;
      final isSkill = tower.skill != null && state.mana.onAttackTurn();
      events.add(isSkill
          ? _castSkill(cell, tower, target, upgradeBonus, towers, killed)
          : _basicAttack(cell, tower, target, upgradeBonus, killed));
    });

    var gold = 0;
    for (final m in killed.toSet()) {
      gold += killReward(m);
    }
    return (events: events, gold: gold);
  }

  /// 처치 보상: 일반 몹은 처치 골드, 보스는 보스 골드 (나온 라운드 기준).
  static int killReward(Monster m) => m.isBoss
      ? Economy.bossGold(m.spawnRound)
      : Economy.killGold(m.spawnRound);

  // ---- 평타 ----

  AttackEvent _basicAttack(
    Cell cell,
    Tower tower,
    Monster target,
    double upgradeBonus,
    List<Monster> killed,
  ) {
    final def = tower.def;
    final atk = tower.finalAttack(upgradeBonus: upgradeBonus);
    final ratio = tower.attackRatio(upgradeBonus: upgradeBonus);
    final targets = switch (def.attackStyle) {
      AttackStyle.single => [target],
      AttackStyle.area => _within(posOf(target), def.splashRadius),
      AttackStyle.chain => _chain(target, def.chainCount),
    };
    for (final m in targets) {
      _applyOnHitUtility(tower, m, ratio);
      _hit(m, atk, def.attackType, killed);
    }
    return AttackEvent(
      towerId: tower.id,
      from: cell,
      to: posOf(target),
      isSkill: false,
      isArea: def.attackStyle == AttackStyle.area,
      radius: def.attackStyle == AttackStyle.area ? def.splashRadius : 0,
      chain: def.attackStyle == AttackStyle.chain ? [for (final m in targets) posOf(m)] : const [],
    );
  }

  /// 평타 유틸. 흔함은 옵션이 없어 유틸도 없다.
  void _applyOnHitUtility(Tower tower, Monster m, double ratio) {
    final kind = tower.def.utility;
    if (kind == null || !tower.tier.hasOptions) return;
    _applyUtility(kind, m, ratio, tower.def.utilityCapBonus);
  }

  void _applyUtility(UtilityKind kind, Monster m, double ratio, double capBonus) {
    final value = utilityEffect(kind, attackRatio: ratio, isBoss: m.isBoss, capBonus: capBonus);
    if (kind == UtilityKind.stun) {
      if (rng.nextDouble() < value) m.effects.apply(UtilityKind.stun, 1);
    } else {
      m.effects.apply(kind, value);
    }
  }

  /// 피해 한 번. 받는 피해 증가를 반영하고, 죽으면 [killed] 에 넣는다.
  void _hit(
    Monster m,
    double amount,
    AttackType type,
    List<Monster> killed, {
    bool ignoreArmor = false,
  }) {
    if (!m.isAlive) return;
    final dmg = amount *
        (ignoreArmor ? 1.0 : armorFactor(m.currentArmor)) *
        typeMultiplier(type, m.armorType) *
        (1 + m.effects.strength(UtilityKind.vulnerable));
    if (m.takeDamage(dmg)) killed.add(m);
  }

  // ---- 스킬 ----

  AttackEvent _castSkill(
    Cell cell,
    Tower tower,
    Monster target,
    double upgradeBonus,
    Map<Cell, Tower> towers,
    List<Monster> killed,
  ) {
    final skill = tower.skill!;
    final def = tower.def;
    final atk = tower.finalAttack(upgradeBonus: upgradeBonus);
    final ratio = tower.attackRatio(upgradeBonus: upgradeBonus);
    final at = posOf(target);

    if (skill.target == SkillTarget.allies) {
      _applyHaste(cell, skill, towers);
      return AttackEvent(
        towerId: tower.id,
        from: cell,
        to: cellCenter(cell),
        isSkill: true,
        isArea: true,
        radius: skill.radius,
        skillName: skill.name,
      );
    }

    final targets = switch (skill.target) {
      SkillTarget.single => [target],
      SkillTarget.splash => _within(at, skill.radius),
      SkillTarget.side => [
          for (final m in field.monsters)
            if (m.isAlive && _sideOf(m) == _sideOf(target)) m,
        ],
      SkillTarget.chain => _chain(target, skill.chainCount),
      SkillTarget.global => field.monsters.where((m) => m.isAlive).toList(),
      SkillTarget.allies => const <Monster>[],
    };

    for (final m in targets) {
      if (skill.utility != null) {
        _applyUtility(skill.utility!, m, ratio * skill.utilityScale, def.utilityCapBonus);
      }
      if (skill.freezeSeconds > 0 && !m.isBoss) {
        m.effects.apply(UtilityKind.stun, 1, duration: skill.freezeSeconds);
      }
      if (skill.knockback > 0) {
        m.distance = max(0, m.distance - skill.knockback);
      }
      if (skill.coefficient > 0) {
        final per = atk * skill.coefficient * (m.isBoss ? skill.bossMultiplier : 1.0);
        for (var i = 0; i < skill.hits; i++) {
          _hit(m, per, def.attackType, killed, ignoreArmor: skill.ignoreArmor);
        }
      }
      if (skill.percentMaxHp > 0) {
        _hit(m, m.maxHp * skill.percentMaxHp * ratio, def.attackType, killed,
            ignoreArmor: true);
      }
    }

    if (skill.zoneSeconds > 0) {
      zones.add(Zone(
        center: at,
        radius: skill.radius,
        dps: atk * skill.zoneDps,
        remaining: skill.zoneSeconds,
        attackType: def.attackType,
        utility: skill.utility,
        utilityValue: ratio * skill.utilityScale,
      ));
    }

    final area = skill.target != SkillTarget.single && skill.target != SkillTarget.chain;
    return AttackEvent(
      towerId: tower.id,
      from: cell,
      to: at,
      isSkill: true,
      isArea: area,
      radius: switch (skill.target) {
        SkillTarget.splash => skill.radius,
        SkillTarget.global || SkillTarget.side => 0,
        _ => 0,
      },
      chain: skill.target == SkillTarget.chain ? [for (final m in targets) posOf(m)] : const [],
      skillName: skill.name,
    );
  }

  void _applyHaste(Cell cell, SkillDef skill, Map<Cell, Tower> towers) {
    final c = cellCenter(cell);
    towers.forEach((other, t) {
      if (cellCenter(other).distanceTo(c) > skill.radius) return;
      final s = stateOf(t);
      if (skill.haste >= s.haste) {
        s.haste = skill.haste;
        s.hasteLeft = skill.hasteSeconds;
      }
    });
  }

  void _tickZones(double dt, List<Monster> killed) {
    for (final z in zones) {
      final step = min(dt, z.remaining);
      for (final m in _within(z.center, z.radius)) {
        if (z.utility != null) _applyUtility(z.utility!, m, z.utilityValue, 0);
        _hit(m, z.dps * step, z.attackType, killed);
      }
      z.remaining -= dt;
    }
    zones.removeWhere((z) => z.remaining <= 0);
  }
}
