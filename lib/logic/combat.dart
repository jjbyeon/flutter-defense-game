/// 전투 공식: 최종 공격력, 공격 간격, 피해량, 타입 상성.
library;

/// 타워 공격 타입.
enum AttackType {
  pierce('관통'),
  magic('마법'),
  siege('공성'),

  /// 전설 이상 특정 캐릭터만. 어떤 아머에도 항상 100%.
  chaos('카오스');

  const AttackType(this.label);
  final String label;
}

/// 몬스터 아머 타입.
enum ArmorType {
  light('경갑'),
  spirit('영체'),
  heavy('중갑');

  const ArmorType(this.label);
  final String label;
}

/// 타입 상성 배율. 관통>경갑, 마법>영체, 공성>중갑 순환, 카오스는 항상 1.0.
///
/// |      | 경갑 | 영체 | 중갑 |
/// |------|------|------|------|
/// | 관통 | 1.2  | 1.0  | 0.8  |
/// | 마법 | 0.8  | 1.2  | 1.0  |
/// | 공성 | 1.0  | 0.8  | 1.2  |
double typeMultiplier(AttackType attack, ArmorType armor) {
  const table = <AttackType, Map<ArmorType, double>>{
    AttackType.pierce: {
      ArmorType.light: 1.2,
      ArmorType.spirit: 1.0,
      ArmorType.heavy: 0.8,
    },
    AttackType.magic: {
      ArmorType.light: 0.8,
      ArmorType.spirit: 1.2,
      ArmorType.heavy: 1.0,
    },
    AttackType.siege: {
      ArmorType.light: 1.0,
      ArmorType.spirit: 0.8,
      ArmorType.heavy: 1.2,
    },
  };
  if (attack == AttackType.chaos) return 1.0;
  return table[attack]![armor]!;
}

/// 최종 공격력 = 기준 공격력 × 굴림 배율 × (1 + 등급 강화 보너스)
double finalAttack({
  required double baseAttack,
  required double attackRoll,
  double upgradeBonus = 0,
}) =>
    baseAttack * attackRoll * (1 + upgradeBonus);

/// 공격 간격(초) = 1 / (기준 공격속도 × 굴림 배율)
///
/// [baseAttackSpeed] 는 초당 공격 횟수.
double attackInterval({
  required double baseAttackSpeed,
  required double speedRoll,
}) {
  assert(baseAttackSpeed > 0 && speedRoll > 0);
  return 1 / (baseAttackSpeed * speedRoll);
}

/// 방어력 감쇠 배율 = 100 / (100 + 방어력). 방어력이 커져도 0 이나 음수가 되지 않는다.
/// 방어력이 방깎으로 음수가 되지 않도록 0 으로 막는다.
double armorFactor(double armor) {
  final a = armor < 0 ? 0.0 : armor;
  return 100 / (100 + a);
}

/// 평타 피해 = 최종 공격력 × 100/(100+방어력) × 타입 배율
double basicDamage({
  required double finalAttack,
  required double enemyArmor,
  double typeMultiplier = 1.0,
}) =>
    finalAttack * armorFactor(enemyArmor) * typeMultiplier;

/// 스킬 피해 = 최종 공격력 × 스킬 계수 × 100/(100+방어력) × 타입 배율
double skillDamage({
  required double finalAttack,
  required double skillCoefficient,
  required double enemyArmor,
  double typeMultiplier = 1.0,
}) =>
    finalAttack * skillCoefficient * armorFactor(enemyArmor) * typeMultiplier;
