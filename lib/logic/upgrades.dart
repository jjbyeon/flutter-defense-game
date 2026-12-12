import 'tier.dart';

/// 등급 공통 강화 묶음. 등급 7개를 버튼 3개로 묶는다 (초안).
enum UpgradeGroup {
  low('하급', [Tier.common, Tier.uncommon]),
  mid('중급', [Tier.special, Tier.rare]),
  high('상급', [Tier.legend, Tier.hidden, Tier.hero]);

  const UpgradeGroup(this.label, this.tiers);

  final String label;
  final List<Tier> tiers;

  static UpgradeGroup of(Tier tier) => values.firstWhere((g) => g.tiers.contains(tier));
}

/// 등급 공통 강화 상태.
///
/// 기획서: 골드로 등급별 공통 강화를 사고, 굴린 수치 위에 곱해진다.
/// 최종 공격력 = 기준 × 굴림 × (1 + 강화 보너스). 공격력 비율이 오르므로 유틸도 함께 강해진다.
///
/// 초안 수치: 레벨당 +10%, 최대 10레벨, 다음 레벨 비용 = 60 × (현재 레벨 + 1).
class Upgrades {
  static const double bonusPerLevel = 0.10;
  static const int maxLevel = 10;
  static const int costStep = 60;

  final Map<UpgradeGroup, int> _levels = {for (final g in UpgradeGroup.values) g: 0};

  int level(UpgradeGroup g) => _levels[g]!;

  /// 이 등급 타워의 강화 보너스 (0.2 = +20%).
  double bonusFor(Tier tier) => level(UpgradeGroup.of(tier)) * bonusPerLevel;

  /// 다음 레벨 비용. 최대 레벨이면 null.
  int? cost(UpgradeGroup g) => level(g) >= maxLevel ? null : costStep * (level(g) + 1);

  /// 골드가 충분하면 레벨을 올리고 쓴 골드를 돌려준다. 못 올리면 0.
  int buy(UpgradeGroup g, int gold) {
    final c = cost(g);
    if (c == null || gold < c) return 0;
    _levels[g] = level(g) + 1;
    return c;
  }
}
