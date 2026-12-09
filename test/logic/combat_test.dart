import 'package:flutter_defense_game/logic/combat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('최종 공격력과 피해', () {
    test('기획서 예시: 기준 100, 굴림 110%, 강화 +20% → 132', () {
      final atk = finalAttack(baseAttack: 100, attackRoll: 1.1, upgradeBonus: 0.2);
      expect(atk, closeTo(132, 1e-9));
    });

    test('기획서 예시: 스킬 계수 250% 는 방어력 0 에게 발당 330', () {
      final dmg = skillDamage(finalAttack: 132, skillCoefficient: 2.5, enemyArmor: 0);
      expect(dmg, closeTo(330, 1e-9));
    });

    test('공격 간격 = 1 / (기준 공속 × 굴림)', () {
      expect(attackInterval(baseAttackSpeed: 1.25, speedRoll: 1.0), closeTo(0.8, 1e-12));
      expect(attackInterval(baseAttackSpeed: 1.0, speedRoll: 2.0), closeTo(0.5, 1e-12));
    });

    test('방어력 100 이면 피해 절반, 아무리 커도 0 이하가 되지 않음', () {
      expect(basicDamage(finalAttack: 100, enemyArmor: 100), closeTo(50, 1e-9));
      expect(basicDamage(finalAttack: 100, enemyArmor: 1e9), greaterThan(0));
    });

    test('방깎으로 방어력이 음수가 되어도 피해가 기본보다 커지지 않음', () {
      expect(basicDamage(finalAttack: 100, enemyArmor: -50), closeTo(100, 1e-9));
    });

    test('타입 배율이 피해에 곱해진다', () {
      final dmg = basicDamage(
        finalAttack: 100,
        enemyArmor: 0,
        typeMultiplier: typeMultiplier(AttackType.pierce, ArmorType.light),
      );
      expect(dmg, closeTo(120, 1e-9));
    });
  });

  group('타입 상성', () {
    test('기획서 표와 일치', () {
      const expected = {
        AttackType.pierce: [1.2, 1.0, 0.8],
        AttackType.magic: [0.8, 1.2, 1.0],
        AttackType.siege: [1.0, 0.8, 1.2],
        AttackType.chaos: [1.0, 1.0, 1.0],
      };
      expected.forEach((atk, row) {
        for (final armor in ArmorType.values) {
          expect(typeMultiplier(atk, armor), row[armor.index],
              reason: '${atk.label} vs ${armor.label}');
        }
      });
    });

    test('카오스를 빼면 모든 타입이 강점 1개, 약점 1개 (가위바위보)', () {
      for (final atk in AttackType.values.where((a) => a != AttackType.chaos)) {
        final values = ArmorType.values.map((a) => typeMultiplier(atk, a)).toList();
        expect(values.where((v) => v == 1.2).length, 1);
        expect(values.where((v) => v == 0.8).length, 1);
      }
      for (final armor in ArmorType.values) {
        final values = [AttackType.pierce, AttackType.magic, AttackType.siege]
            .map((a) => typeMultiplier(a, armor))
            .toList();
        expect(values.where((v) => v == 1.2).length, 1, reason: armor.label);
      }
    });
  });
}
