/// 경제 공식: 소환 비용, 소환 레벨 확률, 판매 환급, 라운드 수입.
///
/// 수치는 기획서 "경제와 진행 목표" 초안. 한곳에 모아 두어 밸런스 조정 시 여기만 고친다.
library;

import 'dart:math';

import 'tier.dart';

class Economy {
  const Economy._();

  static const int startingGold = 100;
  static const int summonCost = 20;
  static const double sellRefundRate = 0.8;
  static const int maxSummonLevel = 5;

  /// 다음 소환 레벨로 올리는 비용. 인덱스 = 현재 레벨 (1→2 는 100).
  static const Map<int, int> summonLevelUpgradeCost = {1: 100, 2: 200, 3: 400, 4: 800};

  /// 소환 레벨별 등급 확률 (흔함, 안흔함, 특별함, 희귀함). 합계 1.0.
  static const Map<int, List<double>> summonOdds = {
    1: [0.70, 0.25, 0.05, 0.00],
    2: [0.60, 0.30, 0.09, 0.01],
    3: [0.50, 0.33, 0.14, 0.03],
    4: [0.40, 0.35, 0.20, 0.05],
    5: [0.30, 0.35, 0.27, 0.08],
  };

  /// 레벨 업그레이드 비용. 최대 레벨이면 null.
  static int? upgradeCost(int currentLevel) => summonLevelUpgradeCost[currentLevel];

  /// 소환 등급을 확률표대로 뽑는다.
  static Tier rollSummonTier(int level, Random rng) {
    final odds = summonOdds[level] ?? (throw ArgumentError('level $level'));
    final u = rng.nextDouble();
    var acc = 0.0;
    for (var i = 0; i < odds.length; i++) {
      acc += odds[i];
      if (u < acc) return Tier.values[i];
    }
    return Tier.common; // 부동소수 오차 대비
  }

  /// 소환 1회의 평균 흔함 환산 개수.
  static double expectedCommonEquivalent(int level) {
    final odds = summonOdds[level]!;
    var sum = 0.0;
    for (var i = 0; i < odds.length; i++) {
      sum += odds[i] * Tier.values[i].commonEquivalent;
    }
    return sum;
  }

  /// 판매 환급 = 구매 금액의 80% (내림).
  static int sellRefund(int purchaseCost) => (purchaseCost * sellRefundRate).floor();

  // ---- 라운드 ----

  /// 보스는 10라운드마다. 보스 라운드에는 일반 몹이 나오지 않는다.
  static bool isBossRound(int round) => round % 10 == 0;

  /// 일반 라운드 몹 수. 1~10: 20, 11~20: 25, 21부터 5라운드마다 +5.
  static int normalMobCount(int round) {
    if (isBossRound(round)) return 0;
    if (round <= 10) return 20;
    if (round <= 20) return 25;
    return 25 + 5 * ((round - 16) ~/ 5);
  }

  /// 처치 골드(마리당). 1~30: 1, 31부터 2 (기획서 "1~2" 의 해석, 초안).
  static int killGold(int round) => round <= 30 ? 1 : 2;

  /// 라운드 클리어 보너스. 1~10: 20, 11~20: 30, 이후 10라운드마다 +10.
  static int clearBonus(int round) => 20 + 10 * ((round - 1) ~/ 10);

  /// 보스 처치 골드. 10R: 50, 20R: 100, 이후 10라운드마다 +50.
  static int bossGold(int round) => isBossRound(round) ? 50 * (round ~/ 10) : 0;

  /// 몹을 모두 잡았을 때 그 라운드 총 수입 (시작 골드 제외).
  static int fullClearIncome(int round) =>
      normalMobCount(round) * killGold(round) + clearBonus(round) + bossGold(round);

  /// [fromRound]~[toRound] 라운드 전부 클리어 시 수입 합.
  static int incomeBetween(int fromRound, int toRound) {
    var sum = 0;
    for (var r = fromRound; r <= toRound; r++) {
      sum += fullClearIncome(r);
    }
    return sum;
  }
}
