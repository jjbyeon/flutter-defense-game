import '../logic/tier.dart';

/// 조합 재료 하나: "희귀함 궁수" 처럼 종류 + 등급.
class Ingredient {
  const Ingredient(this.towerId, this.tier);

  final String towerId;
  final Tier tier;

  factory Ingredient.fromJson(Map<String, dynamic> json) => Ingredient(
        json['tower'] as String,
        Tier.values.byName(json['tier'] as String),
      );

  @override
  bool operator ==(Object other) =>
      other is Ingredient && other.towerId == towerId && other.tier == tier;

  @override
  int get hashCode => Object.hash(towerId, tier);

  @override
  String toString() => '${tier.name}:$towerId';
}

/// 전설·히든·히어로 조합식. 모두 처음부터 도감에 공개된다.
class Recipe {
  const Recipe({
    required this.id,
    required this.resultTowerId,
    required this.ingredients,
  });

  final String id;
  final String resultTowerId;
  final List<Ingredient> ingredients;

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
        id: json['id'] as String,
        resultTowerId: json['result'] as String,
        ingredients: [
          for (final i in json['ingredients'] as List)
            Ingredient.fromJson(i as Map<String, dynamic>),
        ],
      );
}
