import 'dart:math';

import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_data.dart';

void main() {
  final data = loadTestData();
  TowerFactory factory([int seed = 1]) =>
      TowerFactory(data: data, mode: RollMode.chaos, rng: Random(seed));

  group('데이터', () {
    test('기본 6종과 공격 타입 배정이 기획서와 같다', () {
      final types = {for (final t in data.baseTowers) t.id: t.attackType};
      expect(types, {
        'archer': AttackType.pierce,
        'ice': AttackType.pierce,
        'mage': AttackType.magic,
        'lightning': AttackType.magic,
        'cannon': AttackType.siege,
        'breaker': AttackType.siege,
      });
    });

    test('모든 스킬·레시피 참조가 존재한다', () {
      for (final t in data.towers.values) {
        for (final s in t.skillIds) {
          expect(data.skills.containsKey(s), isTrue, reason: '${t.id} → $s');
        }
      }
      for (final r in data.recipes) {
        expect(data.towers.containsKey(r.resultTowerId), isTrue);
        for (final i in r.ingredients) {
          expect(data.tower(i.towerId).tiers, contains(i.tier), reason: '${r.id} $i');
        }
      }
    });

    test('카오스는 전설 이상에만', () {
      for (final t in data.towers.values.where((t) => t.attackType == AttackType.chaos)) {
        expect(t.tiers.every((tier) => tier.isRecipeOnly), isTrue, reason: t.id);
      }
    });
  });

  group('소환', () {
    test('흔함은 옵션 없음: 100% 고정, 스킬 없음', () {
      final f = factory();
      final common = f.create(data.tower('archer'), Tier.common, purchaseCost: 20);
      expect(common.roll.attack, 1.0);
      expect(common.roll.speed, 1.0);
      expect(common.skillId, isNull);
    });

    test('안흔함 이상은 굴림 + 자기 후보 중 스킬 1개', () {
      final f = factory(2);
      for (var i = 0; i < 200; i++) {
        final t = f.summon(5);
        if (t.tier == Tier.common) continue;
        expect(t.def.skillIds, contains(t.skillId));
        expect(t.roll.attack, inInclusiveRange(RollMode.chaos.min, RollMode.chaos.max));
      }
    });

    test('소환 타워 구매 금액은 20, 고유 타워는 소환되지 않음', () {
      final f = factory(3);
      for (var i = 0; i < 500; i++) {
        final t = f.summon(5);
        expect(t.purchaseCost, Economy.summonCost);
        expect(t.tier.isSummonable, isTrue);
        expect(t.def.tiers.length, greaterThan(1));
      }
    });

    test('스킬 후보 3개가 모두 나온다 (랜덤 1개)', () {
      final f = factory(4);
      final seen = <String>{};
      for (var i = 0; i < 100; i++) {
        seen.add(f.create(data.tower('mage'), Tier.special, purchaseCost: 0).skillId!);
      }
      expect(seen, data.tower('mage').skillIds.toSet());
    });
  });

  group('합성', () {
    test('같은 등급이면 종류가 달라도 합성, 결과는 두 재료 중 하나 (대략 50:50)', () {
      final f = factory(5);
      final a = f.create(data.tower('archer'), Tier.uncommon, purchaseCost: 40);
      final b = f.create(data.tower('mage'), Tier.uncommon, purchaseCost: 40);
      final counts = <String, int>{};
      for (var i = 0; i < 2000; i++) {
        final r = MergeRules.merge(a, b, f);
        expect(r.tier, Tier.special);
        counts[r.def.id] = (counts[r.def.id] ?? 0) + 1;
      }
      expect(counts.keys.toSet(), {'archer', 'mage'});
      expect(counts['archer']! / 2000, closeTo(0.5, 0.05));
    });

    test('결과 수치는 새로 굴리고, 구매 금액은 재료 합', () {
      final f = factory(6);
      final a = f.create(data.tower('ice'), Tier.special, purchaseCost: 80);
      final b = f.create(data.tower('ice'), Tier.special, purchaseCost: 60);
      final r = MergeRules.merge(a, b, f);
      expect(r.tier, Tier.rare);
      expect(r.purchaseCost, 140);
      expect(r.roll.attack, isNot(anyOf(a.roll.attack, b.roll.attack)));
    });

    test('흔함 2개 합성 시 처음 굴림이 붙는다 (환급 32)', () {
      final f = factory(7);
      final a = f.create(data.tower('cannon'), Tier.common, purchaseCost: 20);
      final b = f.create(data.tower('cannon'), Tier.common, purchaseCost: 20);
      final r = MergeRules.merge(a, b, f);
      expect(r.tier, Tier.uncommon);
      expect(r.skillId, isNotNull);
      expect(Economy.sellRefund(r.purchaseCost), 32);
    });

    test('희귀함끼리, 다른 등급끼리, 자기 자신과는 합성 불가', () {
      final f = factory(8);
      final r1 = f.create(data.tower('archer'), Tier.rare, purchaseCost: 0);
      final r2 = f.create(data.tower('archer'), Tier.rare, purchaseCost: 0);
      final s = f.create(data.tower('archer'), Tier.special, purchaseCost: 0);
      expect(MergeRules.canMerge(r1, r2), isFalse);
      expect(MergeRules.canMerge(r1, s), isFalse);
      expect(MergeRules.canMerge(s, s), isFalse);
      expect(() => MergeRules.merge(r1, r2, f), throwsStateError);
    });
  });

  group('조합식 (버튼 탭)', () {
    late TowerFactory f;
    setUp(() => f = factory(9));
    Tower make(String id, Tier tier, [int cost = 160]) =>
        f.create(data.tower(id), tier, purchaseCost: cost);

    test('전설 명궁 = 희귀함 궁수 2 + 희귀함 얼음술사 1', () {
      final board = [
        make('archer', Tier.rare),
        make('archer', Tier.rare),
        make('ice', Tier.rare),
        make('ice', Tier.special, 80),
      ];
      final recipe = data.recipes.firstWhere((r) => r.id == 'r_marksman');
      expect(RecipeRules.availableRecipes(data.recipes, board), [recipe]);

      final res = RecipeRules.combine(recipe, board, f);
      expect(res.result.def.id, 'marksman');
      expect(res.result.tier, Tier.legend);
      expect(res.result.purchaseCost, 480);
      expect(res.consumed.length, 3);
      expect(res.consumed, isNot(contains(board[3])));
    });

    test('재료가 하나라도 모자라면 버튼이 뜨지 않는다', () {
      final board = [make('archer', Tier.rare), make('ice', Tier.rare)];
      expect(RecipeRules.availableRecipes(data.recipes, board), isEmpty);
      final recipe = data.recipes.firstWhere((r) => r.id == 'r_marksman');
      expect(() => RecipeRules.combine(recipe, board, f), throwsStateError);
    });

    test('버튼은 재료 타워에만 뜬다, 누른 타워는 꼭 재료로 쓴다', () {
      final a1 = make('archer', Tier.rare);
      final a2 = make('archer', Tier.rare);
      final a3 = make('archer', Tier.rare);
      final m = make('ice', Tier.rare);
      final other = make('cannon', Tier.rare);
      final board = [a1, a2, a3, m, other];
      expect(RecipeRules.recipesUsing(other, data.recipes, board), isEmpty);
      expect(RecipeRules.recipesUsing(a3, data.recipes, board), hasLength(1));

      final recipe = data.recipes.firstWhere((r) => r.id == 'r_marksman');
      final res = RecipeRules.combine(recipe, board, f, preferred: a3);
      expect(res.consumed, contains(a3));
    });

    test('히든 빙룡과 히어로 검성 (전설 + 하위 재료)', () {
      final hidden = data.recipes.firstWhere((r) => r.id == 'r_ice_dragon');
      final hb = [make('ice', Tier.rare), make('breaker', Tier.rare), make('ice', Tier.special, 80)];
      final dragon = RecipeRules.combine(hidden, hb, f).result;
      expect(dragon.tier, Tier.hidden);
      expect(dragon.purchaseCost, 400);

      final heroRecipe = data.recipes.firstWhere((r) => r.id == 'r_sword_saint');
      final marksman = make('marksman', Tier.legend, 480);
      final heroBoard = [marksman, make('breaker', Tier.rare), make('lightning', Tier.special, 80)];
      final hero = RecipeRules.combine(heroRecipe, heroBoard, f).result;
      expect(hero.tier, Tier.hero);
      expect(hero.skillId, data.tower('sword_saint').skillIds.first);
      expect(hero.def.attackType, AttackType.chaos);
    });
  });

  group('타워 수치', () {
    test('공격력 비율 = 굴림 × (1+강화)', () {
      final t = factory(10).create(data.tower('ice'), Tier.rare, purchaseCost: 0);
      expect(t.attackRatio(upgradeBonus: 0.2), closeTo(t.roll.attack * 1.2, 1e-9));
      expect(t.finalAttack(), closeTo(80 * 0.6 * t.roll.attack, 1e-9)); // 얼음술사 계수 60%
    });

    test('궁수 공격 간격 0.8초 (굴림 100%)', () {
      final archer = data.tower('archer');
      final t = Tower(
          id: 0, def: archer, tier: Tier.common, roll: StatRoll.fixed, purchaseCost: 20);
      expect(t.attackInterval, closeTo(0.8, 1e-12));
    });
  });
}
