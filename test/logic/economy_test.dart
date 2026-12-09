import 'dart:math';

import 'package:flutter_defense_game/logic/economy.dart';
import 'package:flutter_defense_game/logic/tier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('소환 확률', () {
    test('모든 레벨의 확률 합이 100%', () {
      Economy.summonOdds.forEach((level, odds) {
        expect(odds.reduce((a, b) => a + b), closeTo(1.0, 1e-9), reason: 'Lv$level');
      });
    });

    test('기획서 표의 소환 1회 평균 흔함 환산 (1.4 / 1.6 / 2.0 / 2.3 / 2.7)', () {
      const expected = {1: 1.4, 2: 1.6, 3: 2.0, 4: 2.3, 5: 2.7};
      expected.forEach((level, value) {
        expect(Economy.expectedCommonEquivalent(level), closeTo(value, 0.06),
            reason: 'Lv$level');
      });
    });

    test('실제 뽑기 분포가 확률표를 따른다 (레벨 5)', () {
      final rng = Random(11);
      final counts = <Tier, int>{};
      const n = 100000;
      for (var i = 0; i < n; i++) {
        final t = Economy.rollSummonTier(5, rng);
        counts[t] = (counts[t] ?? 0) + 1;
      }
      final odds = Economy.summonOdds[5]!;
      for (var i = 0; i < 4; i++) {
        expect((counts[Tier.values[i]] ?? 0) / n, closeTo(odds[i], 0.01));
      }
    });

    test('레벨 1 에서는 희귀함이 나오지 않는다', () {
      final rng = Random(5);
      for (var i = 0; i < 10000; i++) {
        expect(Economy.rollSummonTier(1, rng), isNot(Tier.rare));
      }
    });

    test('업그레이드 비용 100/200/400/800, 최대 레벨은 null', () {
      expect([for (var l = 1; l <= 4; l++) Economy.upgradeCost(l)], [100, 200, 400, 800]);
      expect(Economy.upgradeCost(Economy.maxSummonLevel), isNull);
    });
  });

  group('판매', () {
    test('구매 금액의 80% 환급: 소환 20 → 16, 안흔함(40) → 32', () {
      expect(Economy.sellRefund(20), 16);
      expect(Economy.sellRefund(40), 32);
    });
  });

  group('라운드 수입', () {
    test('1~10라운드: 시작 100 + 처치 180 + 보너스 200 + 보스 50 = 530', () {
      var kills = 0, bonus = 0, boss = 0;
      for (var r = 1; r <= 10; r++) {
        kills += Economy.normalMobCount(r) * Economy.killGold(r);
        bonus += Economy.clearBonus(r);
        boss += Economy.bossGold(r);
      }
      expect([kills, bonus, boss], [180, 200, 50]);
      expect(Economy.startingGold + Economy.incomeBetween(1, 10), 530);
    });

    test('11~20라운드: 처치 225 + 보너스 300 + 보스 100 = 625', () {
      expect(Economy.incomeBetween(11, 20), 625);
    });

    test('누적 골드가 진행 목표 역산(20라운드 약 1,150)과 맞는다', () {
      expect(Economy.startingGold + Economy.incomeBetween(1, 20), 1155);
    });

    test('21라운드 이후 5라운드마다 몹 +5', () {
      expect(Economy.normalMobCount(21), 30);
      expect(Economy.normalMobCount(25), 30);
      expect(Economy.normalMobCount(26), 35);
      expect(Economy.normalMobCount(31), 40);
      expect(Economy.normalMobCount(30), 0); // 보스 라운드
    });

    test('보스는 10라운드마다, 보상은 10라운드마다 +50', () {
      expect([for (var r = 10; r <= 50; r += 10) Economy.bossGold(r)],
          [50, 100, 150, 200, 250]);
      expect(Economy.bossGold(15), 0);
    });
  });
}
