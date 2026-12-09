import 'package:flutter_defense_game/logic/mana.dart';
import 'package:flutter_defense_game/logic/utility.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('유틸 효과 (공격력 비례 %)', () {
    test('기획서 예시: 얼음술사 비율 1.3 → 둔화 26%, 보스 13%', () {
      expect(utilityEffect(UtilityKind.slow, attackRatio: 1.3), closeTo(0.26, 1e-9));
      expect(utilityEffect(UtilityKind.slow, attackRatio: 1.3, isBoss: true),
          closeTo(0.13, 1e-9));
    });

    test('상한을 넘지 않는다', () {
      for (final kind in UtilityKind.values) {
        expect(utilityEffect(kind, attackRatio: 100), closeTo(kind.cap, 1e-12));
        expect(utilityEffect(kind, attackRatio: 100, curve: UtilityCurve.asymptotic),
            lessThan(kind.cap));
      }
    });

    test('보스: 방깎 그대로, 기절 무효', () {
      expect(utilityEffect(UtilityKind.armorBreak, attackRatio: 1, isBoss: true), 0.15);
      expect(utilityEffect(UtilityKind.stun, attackRatio: 2, isBoss: true), 0.0);
    });

    test('같은 유틸은 합산하지 않고 가장 강한 값 하나만', () {
      expect(strongestEffect([0.2, 0.26, 0.1]), 0.26);
      expect(strongestEffect(const []), 0.0);
    });
  });

  group('마나', () {
    test('최대 마나 10: 평타 10번 뒤 11번째 차례에 스킬, 마나는 0으로', () {
      final mana = ManaGauge(10);
      final turns = [for (var i = 0; i < 22; i++) mana.onAttackTurn()];
      expect(turns.where((s) => s).length, 2);
      expect(turns[10], isTrue);
      expect(turns[21], isTrue);
      expect(mana.current, 0);
    });

    test('스킬 주기 = (최대 마나 + 1) × 공격 간격', () {
      expect(skillCycleSeconds(maxMana: 10, attackInterval: 0.8), closeTo(8.8, 1e-9));
    });
  });
}
