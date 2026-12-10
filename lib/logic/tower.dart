import 'combat.dart' as combat;
import '../data/tower_def.dart';
import 'roll_mode.dart';
import 'tier.dart';

/// 보드 위 타워 하나 (인스턴스). 굴린 수치와 붙은 스킬을 저장한다.
class Tower {
  Tower({
    required this.id,
    required this.def,
    required this.tier,
    required this.roll,
    this.skill,
    required this.purchaseCost,
  });

  /// 인스턴스 고유 번호.
  final int id;
  final TowerDef def;
  final Tier tier;
  final StatRoll roll;

  /// 붙은 스킬. 흔함은 null.
  final SkillDef? skill;

  String? get skillId => skill?.id;

  /// 구매 금액. 소환은 소환비, 합성·조합은 재료 구매 금액 합. 판매 환급의 기준.
  final int purchaseCost;

  double get baseAttack => def.baseAttackFor(tier);

  /// 최종 공격력. [upgradeBonus] 는 등급 공통 강화 (+20% → 0.2).
  double finalAttack({double upgradeBonus = 0}) => combat.finalAttack(
        baseAttack: baseAttack,
        attackRoll: roll.attack,
        upgradeBonus: upgradeBonus,
      );

  /// 공격력 비율 = 최종 공격력 / 기준 공격력. 유틸 효과 크기에 쓴다.
  double attackRatio({double upgradeBonus = 0}) =>
      finalAttack(upgradeBonus: upgradeBonus) / baseAttack;

  double get attackInterval => combat.attackInterval(
        baseAttackSpeed: def.baseAttackSpeed,
        speedRoll: roll.speed,
      );

  @override
  String toString() =>
      'Tower#$id(${tier.label} ${def.name}, $roll, skill: $skillId, cost: $purchaseCost)';
}
