import 'dart:math';

import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_data.dart';

void main() {
  test('등급 7개는 강화 묶음 3개 중 하나에 속한다', () {
    for (final t in Tier.values) {
      expect(UpgradeGroup.values.where((g) => g.tiers.contains(t)), hasLength(1), reason: t.name);
    }
    expect(UpgradeGroup.of(Tier.rare), UpgradeGroup.mid);
    expect(UpgradeGroup.of(Tier.hidden), UpgradeGroup.high);
  });

  test('레벨당 +10%, 비용 60 × 다음 레벨, 최대 10레벨', () {
    final u = Upgrades();
    expect(u.cost(UpgradeGroup.mid), 60);
    expect(u.buy(UpgradeGroup.mid, 59), 0);
    expect(u.buy(UpgradeGroup.mid, 60), 60);
    expect(u.cost(UpgradeGroup.mid), 120);
    expect(u.bonusFor(Tier.special), closeTo(0.1, 1e-12));
    expect(u.bonusFor(Tier.rare), closeTo(0.1, 1e-12));
    expect(u.bonusFor(Tier.common), 0);
    for (var i = 0; i < 20; i++) {
      u.buy(UpgradeGroup.mid, 1 << 20);
    }
    expect(u.level(UpgradeGroup.mid), Upgrades.maxLevel);
    expect(u.cost(UpgradeGroup.mid), isNull);
  });

  test('강화는 최종 공격력과 유틸에 곱해진다 (게임 상태)', () {
    final data = loadTestData();
    final game = GameState(data: data, mode: RollMode.stable, rng: Random(1));
    final ice = Tower(
        id: 1, def: data.tower('ice'), tier: Tier.uncommon, roll: StatRoll.fixed, purchaseCost: 0);
    game.board[(x: 1, y: 1)] = ice;
    game.gold = 1000;
    expect(game.buyUpgrade(UpgradeGroup.low), isTrue);
    expect(game.buyUpgrade(UpgradeGroup.low), isTrue);
    expect(game.gold, 1000 - 60 - 120);
    expect(game.upgradeBonusOf(ice), closeTo(0.2, 1e-12));

    final m = game.field.spawn(maxHp: 1e9, armorType: ArmorType.spirit)..distance = 1;
    game.battle.update(0.01, game.board, upgradeBonusOf: game.upgradeBonusOf);
    // 얼음술사 안흔함: 20 × 0.6 × 1.2 = 14.4, 둔화 20% × 1.2 = 24%
    expect(1e9 - m.hp, closeTo(14.4, 1e-6));
    expect(m.slow, closeTo(0.24, 1e-9));
  });
}
