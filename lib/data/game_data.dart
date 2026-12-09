import 'dart:convert';

import 'recipe.dart';
import 'tower_def.dart';

/// 밸런스 데이터 묶음. JSON 문자열에서 만든다.
///
/// 앱에서는 `rootBundle.loadString('assets/data/towers.json')` 으로 읽어 넘기고,
/// 테스트에서는 파일을 직접 읽어 넘긴다. 이 클래스는 Flutter 를 모른다.
class GameData {
  GameData({
    required List<TowerDef> towers,
    required List<SkillDef> skills,
    required this.recipes,
  })  : towers = {for (final t in towers) t.id: t},
        skills = {for (final s in skills) s.id: s};

  final Map<String, TowerDef> towers;
  final Map<String, SkillDef> skills;
  final List<Recipe> recipes;

  factory GameData.fromJsonString(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return GameData(
      skills: [
        for (final s in json['skills'] as List)
          SkillDef.fromJson(s as Map<String, dynamic>),
      ],
      towers: [
        for (final t in json['towers'] as List)
          TowerDef.fromJson(t as Map<String, dynamic>),
      ],
      recipes: [
        for (final r in json['recipes'] as List)
          Recipe.fromJson(r as Map<String, dynamic>),
      ],
    );
  }

  TowerDef tower(String id) =>
      towers[id] ?? (throw ArgumentError('unknown tower: $id'));

  SkillDef skill(String id) =>
      skills[id] ?? (throw ArgumentError('unknown skill: $id'));

  /// 소환·합성으로 나오는 기본 타워 (흔함~희귀함에 존재하는 종류).
  List<TowerDef> get baseTowers =>
      towers.values.where((t) => t.tiers.length > 1).toList();
}
