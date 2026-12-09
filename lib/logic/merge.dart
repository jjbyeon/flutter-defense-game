import 'tower.dart';
import 'tower_factory.dart';

/// 같은 등급 2개 합성 (흔함→안흔함→특별함→희귀함).
///
/// 종류가 달라도 등급만 같으면 합성된다. 결과 종류는 두 재료 중 하나(50:50),
/// 수치와 스킬은 새로 뽑고, 구매 금액은 두 재료의 합이다.
class MergeRules {
  const MergeRules._();

  static bool canMerge(Tower a, Tower b) =>
      a.id != b.id && a.tier == b.tier && a.tier.canMerge;

  static Tower merge(Tower a, Tower b, TowerFactory factory) {
    if (!canMerge(a, b)) {
      throw StateError('합성 불가: $a + $b');
    }
    final pick = factory.rng.nextBool() ? a.def : b.def;
    return factory.create(
      pick,
      a.tier.mergeResult!,
      purchaseCost: a.purchaseCost + b.purchaseCost,
    );
  }

  /// 합성 미리보기용: 나올 수 있는 종류 (같은 종류면 1개).
  static Set<String> possibleResults(Tower a, Tower b) => {a.def.id, b.def.id};
}
