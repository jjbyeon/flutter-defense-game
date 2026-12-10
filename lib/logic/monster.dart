import 'combat.dart';
import 'status_effects.dart';
import 'utility.dart';

/// 몬스터 종류. 수치는 기획서 초안 (HP 배율은 이후 시뮬레이션으로 맞춘다).
enum MonsterKind {
  /// 기본 체력과 속도, 1라운드부터.
  normal(label: '일반', speedFactor: 1.0, firstRound: 1),

  /// 체력 낮고 이동 속도 1.5배, 5라운드부터.
  fast(label: '빠른 몹', speedFactor: 1.5, firstRound: 5),

  /// 방어력 높음, 12라운드부터.
  armored(label: '방어 몹', speedFactor: 1.0, firstRound: 12),

  /// 10라운드마다. 몬스터 수를 셀 때 여러 마리분, 둔화 저항 50%.
  boss(label: '보스', speedFactor: 0.7, firstRound: 10);

  const MonsterKind({
    required this.label,
    required this.speedFactor,
    required this.firstRound,
  });

  final String label;
  final double speedFactor;
  final int firstRound;
}

/// 필드 위 몬스터 하나의 상태. Flame 컴포넌트는 이 상태를 읽어 그리기만 한다.
class Monster {
  Monster({
    required this.id,
    required this.kind,
    required this.maxHp,
    required this.armor,
    required this.armorType,
    this.baseSpeed = defaultSpeed,
    this.fieldCountWeight = 1,
    this.spawnRound = 1,
  }) : hp = maxHp;

  /// 나온 라운드. 처치 골드는 이 라운드 기준.
  final int spawnRound;

  /// 기본 이동 속도 (타일/초). 초안: 1바퀴(24칸)에 약 24초.
  static const double defaultSpeed = 1.0;

  /// 보스 1마리를 필드 몬스터 몇 마리로 셀지 (초안 10).
  static const int bossFieldWeight = 10;

  final int id;
  final MonsterKind kind;
  final double maxHp;
  final double armor;
  final ArmorType armorType;
  final double baseSpeed;

  /// 패배 카운트에 몇 마리분으로 들어가는지.
  final int fieldCountWeight;

  double hp;

  /// 입구에서부터 이동한 거리 (타일 단위, 바퀴 수 누적).
  double distance = 0;

  /// 걸린 유틸 효과 (둔화, 방깎, 기절).
  final StatusEffects effects = StatusEffects();

  bool get isAlive => hp > 0;
  bool get isBoss => kind == MonsterKind.boss;

  /// 현재 둔화 비율. 가장 강한 둔화 하나만 적용된다.
  double get slow => effects.strength(UtilityKind.slow);

  /// 테스트·디버그용: 둔화를 직접 건다.
  set slow(double value) => effects.apply(UtilityKind.slow, value, duration: 1e9);

  bool get isStunned => effects.has(UtilityKind.stun);

  /// 방깎을 반영한 현재 방어력.
  double get currentArmor => armor * (1 - effects.strength(UtilityKind.armorBreak));

  /// 둔화·기절을 반영한 현재 이동 속도.
  double get currentSpeed => isStunned
      ? 0
      : baseSpeed * kind.speedFactor * (1 - slow.clamp(0.0, 0.95));

  /// [dt] 초 동안 길을 따라 이동하고 효과 시간을 줄인다.
  void advance(double dt) {
    if (!isAlive) return;
    distance += currentSpeed * dt;
    effects.tick(dt);
  }

  /// 피해를 받고, 이 피해로 죽었으면 true.
  bool takeDamage(double amount) {
    if (!isAlive) return false;
    hp -= amount;
    return !isAlive;
  }
}
