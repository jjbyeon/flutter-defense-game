import 'dart:math';

import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_data.dart';

void main() {
  final data = loadTestData();
  late GameState game;
  setUp(() => game = GameState(data: data, mode: RollMode.standard, rng: Random(1)));

  Tower put(Cell c, String id, Tier tier, [int cost = 20]) =>
      game.board[c] = game.factory.create(data.tower(id), tier, purchaseCost: cost);

  group('소환', () {
    test('시작 100골드로 5회 소환, 6번째는 골드 부족', () {
      for (var i = 0; i < 5; i++) {
        expect(game.summon(), SummonResult.ok);
      }
      expect(game.gold, 0);
      expect(game.summon(), SummonResult.notEnoughGold);
      expect(game.board.length, 5);
      expect(game.board.keys.every(game.layout.isBuildable), isTrue);
    });

    test('25칸이 차면 소환 불가, 골드도 쓰지 않음', () {
      for (final c in game.layout.buildCells) {
        put(c, 'archer', Tier.common);
      }
      game.gold = 1000;
      expect(game.summon(), SummonResult.boardFull);
      expect(game.gold, 1000);
    });

    test('소환 레벨 업: 100골드, 골드 부족이면 실패', () {
      game.gold = 99;
      expect(game.upgradeSummonLevel(), isFalse);
      game.gold = 150;
      expect(game.upgradeSummonLevel(), isTrue);
      expect(game.summonLevel, 2);
      expect(game.gold, 50);
      expect(game.summonLevelUpgradeCost, 200);
    });
  });

  group('드래그 놓기', () {
    const a = (x: 1, y: 1), b = (x: 2, y: 1), c = (x: 3, y: 1);

    test('빈 칸이면 이동', () {
      final t = put(a, 'archer', Tier.common);
      expect(game.drop(a, b), DropAction.move);
      expect(game.board[b], t);
      expect(game.board.containsKey(a), isFalse);
    });

    test('같은 등급이면 합성, 결과는 놓은 칸에', () {
      put(a, 'archer', Tier.uncommon, 40);
      put(b, 'mage', Tier.uncommon, 40);
      expect(game.previewDrop(a, b), DropAction.merge);
      expect(game.mergeableWith(a), [b]);
      expect(game.drop(a, b), DropAction.merge);
      expect(game.board[b]!.tier, Tier.special);
      expect(game.board[b]!.purchaseCost, 80);
      expect(game.board.containsKey(a), isFalse);
    });

    test('다른 등급, 희귀함끼리는 자리 바꿈', () {
      final x = put(a, 'archer', Tier.common);
      final y = put(b, 'mage', Tier.special);
      expect(game.drop(a, b), DropAction.swap);
      expect(game.board[a], y);
      expect(game.board[b], x);

      final r1 = put(a, 'archer', Tier.rare);
      final r2 = put(c, 'archer', Tier.rare);
      expect(game.drop(a, c), DropAction.swap);
      expect(game.board[a], r2);
      expect(game.board[c], r1);
    });

    test('길이나 제자리에는 놓을 수 없음', () {
      put(a, 'archer', Tier.common);
      expect(game.previewDrop(a, (x: 0, y: 0)), DropAction.none);
      expect(game.previewDrop(a, a), DropAction.none);
      expect(game.drop(a, (x: 0, y: 3)), DropAction.none);
      expect(game.board.containsKey(a), isTrue);
    });
  });

  group('판매와 조합', () {
    test('판매: 구매 금액 80% 환급', () {
      put((x: 1, y: 1), 'archer', Tier.uncommon, 40);
      game.gold = 0;
      expect(game.sell((x: 1, y: 1)), 32);
      expect(game.gold, 32);
      expect(game.board, isEmpty);
      expect(game.sell((x: 1, y: 1)), 0);
    });

    test('조합 버튼: 결과는 누른 칸에, 재료 칸은 비워짐', () {
      put((x: 1, y: 1), 'archer', Tier.rare, 160);
      put((x: 2, y: 2), 'archer', Tier.rare, 160);
      put((x: 3, y: 3), 'mage', Tier.rare, 160);
      put((x: 4, y: 4), 'cannon', Tier.rare, 160);
      expect(game.recipesFor((x: 4, y: 4)), isEmpty);
      final recipes = game.recipesFor((x: 3, y: 3));
      expect(recipes.map((r) => r.id), ['r_marksman']);

      final made = game.combine(recipes.single, (x: 3, y: 3))!;
      expect(made.def.id, 'marksman');
      expect(game.board[(x: 3, y: 3)], made);
      expect(game.board.length, 2); // 명궁 + 대포
      expect(made.purchaseCost, 480);
    });
  });

  group('진행', () {
    test('타워가 없으면 몬스터가 쌓이고, 있으면 잡아서 골드를 번다', () {
      for (var i = 0; i < 100; i++) {
        game.update(0.1); // 10초
      }
      expect(game.field.fieldCount, 20);
      expect(game.gold, Economy.startingGold);

      final withTowers = GameState(data: data, mode: RollMode.standard, rng: Random(2));
      for (final c in withTowers.layout.buildCells) {
        withTowers.board[c] =
            withTowers.factory.create(data.tower('mage'), Tier.special, purchaseCost: 0);
      }
      for (var i = 0; i < 150; i++) {
        withTowers.update(0.1);
      }
      expect(withTowers.field.fieldCount, lessThan(5));
      expect(withTowers.gold, greaterThan(Economy.startingGold + 15));
    });
  });
}
