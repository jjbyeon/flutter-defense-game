import '../data/recipe.dart';
import 'tower.dart';
import 'tower_factory.dart';

/// 전설·히든·히어로 조합식 처리.
///
/// 드래그로는 조합되지 않는다. 보드에 재료가 모두 있으면 재료 타워에 조합 버튼을 띄우고,
/// 버튼을 탭하면 [combine] 을 호출한다.
class RecipeRules {
  const RecipeRules._();

  /// 보드 타워 중에서 레시피 재료를 고른다. 못 채우면 null.
  ///
  /// [preferred] 가 있으면 그 타워(버튼을 누른 타워)를 반드시 재료에 넣는다.
  /// 같은 재료 후보가 여럿이면 굴림이 낮은 타워부터 소모해서 좋은 타워를 남긴다.
  static List<Tower>? findIngredients(
    Recipe recipe,
    Iterable<Tower> board, {
    Tower? preferred,
  }) {
    final available = board.toList()
      ..sort((x, y) =>
          (x.roll.attack + x.roll.speed).compareTo(y.roll.attack + y.roll.speed));
    if (preferred != null) {
      final slot = recipe.ingredients
          .indexWhere((i) => i.towerId == preferred.def.id && i.tier == preferred.tier);
      if (slot < 0) return null;
      available
        ..remove(preferred)
        ..insert(0, preferred);
    }
    final used = <Tower>[];
    for (final ingredient in recipe.ingredients) {
      final match = available.where((t) =>
          !used.contains(t) &&
          t.def.id == ingredient.towerId &&
          t.tier == ingredient.tier);
      if (match.isEmpty) return null;
      used.add(match.first);
    }
    return used;
  }

  /// 지금 보드에서 만들 수 있는 레시피 목록.
  static List<Recipe> availableRecipes(Iterable<Recipe> recipes, Iterable<Tower> board) =>
      [for (final r in recipes) if (findIngredients(r, board) != null) r];

  /// 이 타워가 재료로 들어가는, 지금 만들 수 있는 레시피 (조합 버튼 표시용).
  static List<Recipe> recipesUsing(
    Tower tower,
    Iterable<Recipe> recipes,
    Iterable<Tower> board,
  ) =>
      [
        for (final r in recipes)
          if (findIngredients(r, board, preferred: tower) != null) r,
      ];

  /// 조합 실행. 재료를 소모하고 결과 타워를 돌려준다. 구매 금액은 재료 합.
  static CombineResult combine(
    Recipe recipe,
    Iterable<Tower> board,
    TowerFactory factory, {
    Tower? preferred,
  }) {
    final ingredients = findIngredients(recipe, board, preferred: preferred);
    if (ingredients == null) {
      throw StateError('재료 부족: ${recipe.id}');
    }
    final def = factory.data.tower(recipe.resultTowerId);
    final result = factory.create(
      def,
      def.tiers.single,
      purchaseCost: ingredients.fold(0, (sum, t) => sum + t.purchaseCost),
    );
    return CombineResult(result: result, consumed: ingredients);
  }
}

class CombineResult {
  const CombineResult({required this.result, required this.consumed});

  final Tower result;
  final List<Tower> consumed;
}
