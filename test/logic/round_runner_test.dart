import 'dart:math';

import 'package:flutter_defense_game/data/round_config.dart';
import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const config = RoundConfig();
  late Field field;
  late RoundRunner runner;
  setUp(() {
    field = Field();
    runner = RoundRunner(field: field, config: config, rng: Random(1));
  });

  /// [seconds] 초를 0.1초씩 진행하고 받은 보너스 골드 합을 돌려준다.
  int run(double seconds) {
    var gold = 0;
    for (var t = 0.0; t < seconds - 1e-9; t += 0.1) {
      gold += runner.update(0.1);
    }
    return gold;
  }

  group('라운드 공식', () {
    const rules = RoundRules(config);

    test('보스는 10라운드마다 1마리, 10마리분', () {
      final s = rules.spawnsFor(10, ArmorType.light);
      expect(s, hasLength(1));
      expect(s.single.kind, MonsterKind.boss);
      expect(s.single.fieldWeight, 10);
      expect(s.single.maxHp, rules.monsterHp(10) * config.bossHpMultiplier);
      expect(rules.bossHpMultiplier(20), config.bossHpMultiplier * config.bossHpGrowth);
    });

    test('몹 수는 경제 표와 같고, 빠른 몹은 5R부터, 방어 몹은 12R부터', () {
      expect(rules.spawnsFor(1, ArmorType.light), hasLength(20));
      expect(rules.spawnsFor(11, ArmorType.light), hasLength(25));
      expect(rules.spawnsFor(4, ArmorType.light).any((s) => s.kind == MonsterKind.fast), isFalse);
      expect(rules.spawnsFor(5, ArmorType.light).where((s) => s.kind == MonsterKind.fast),
          hasLength(4));
      expect(rules.spawnsFor(11, ArmorType.light).any((s) => s.kind == MonsterKind.armored),
          isFalse);
      final r12 = rules.spawnsFor(12, ArmorType.light);
      final armored = r12.firstWhere((s) => s.kind == MonsterKind.armored);
      final normal = r12.firstWhere((s) => s.kind == MonsterKind.normal);
      expect(armored.armor, normal.armor * config.armoredArmorMultiplier);
    });

    test('HP 와 방어력은 라운드마다 곱셈으로 증가', () {
      expect(rules.monsterHp(1), config.baseHp);
      expect(rules.monsterHp(11) / rules.monsterHp(10), closeTo(config.hpGrowth, 1e-9));
      expect(rules.monsterArmor(3), closeTo(config.baseArmor * config.armorGrowth * config.armorGrowth, 1e-9));
      expect(rules.monsterHp(31) / rules.monsterHp(30), closeTo(config.hpGrowthLate, 1e-9));
    });

    test('아머 타입은 3번 넘게 연속되지 않는다', () {
      final types = RoundRules.rollArmorTypes(500, Random(3));
      for (var i = 3; i < types.length; i++) {
        expect(types[i] == types[i - 1] && types[i - 1] == types[i - 2] && types[i - 2] == types[i - 3],
            isFalse);
      }
      expect(types.toSet(), ArmorType.values.toSet());
    });
  });

  group('진행', () {
    test('20초마다 다음 라운드, 라운드 끝에 클리어 보너스', () {
      expect(run(0.1), 0);
      expect(runner.round, 1);
      expect(run(19.9), Economy.clearBonus(1));
      expect(runner.round, 2);
      expect(field.monsters, hasLength(20));
    });

    test('몬스터는 0.5초 간격으로 나온다', () {
      run(2.0);
      expect(field.monsters.length, inInclusiveRange(4, 5));
    });

    test('몬스터에 라운드 아머 타입이 붙고, 다음 라운드 타입을 미리 안다', () {
      run(0.1);
      expect(field.monsters.first.armorType, runner.armorTypeOf(1));
      expect(runner.nextArmorType, runner.armorTypeOf(2));
    });

    test('타워가 없으면 결국 패배 (한도 80 + 10초 카운트다운)', () {
      while (!runner.isOver) {
        runner.update(0.1);
      }
      expect(runner.outcome, GameOutcome.defeat);
      // 4라운드에 80마리 도달 → 10초 뒤 패배
      expect(runner.round, 4);
    });

    test('한도 아래로 줄이면 카운트다운 해제', () {
      while (field.fieldCount < config.fieldLimit && !runner.isOver) {
        runner.update(0.1);
      }
      runner.update(0.1);
      expect(runner.countdown, isNotNull);
      for (final m in field.monsters.take(5)) {
        m.takeDamage(1e9);
      }
      field.update(0);
      runner.update(0.1);
      expect(runner.countdown, isNull);
    });

    test('10라운드가 끝나면 카운트다운 초기화: 다시 10초부터', () {
      final r = RoundRunner(
        field: field,
        config: const RoundConfig(fieldLimit: 1),
        rng: Random(1),
      );
      // 10라운드 12초까지는 몬스터를 계속 죽여 카운트다운이 없게 한다
      while (r.round < 10 || r.roundElapsed < 12) {
        r.update(0.1);
        for (final m in field.monsters) {
          m.takeDamage(1e9);
        }
        field.update(0);
      }
      // 이후 보스·몹이 남아 카운트다운이 시작되지만, 10초가 다 되기 전에 라운드가 끝난다
      while (r.round == 10 && !r.isOver) {
        r.update(0.1);
        if (field.fieldCount == 0) field.spawn();
      }
      expect(r.isOver, isFalse);
      expect(r.round, 11);
      expect(r.countdown, closeTo(10, 0.11));
    });

    test('마지막 라운드 시간이 끝날 때까지 버티면 클리어', () {
      final r = RoundRunner(field: field, config: const RoundConfig(maxRound: 3), rng: Random(1));
      while (!r.isOver) {
        r.update(0.1);
        for (final m in field.monsters) {
          m.takeDamage(1e9);
        }
        field.update(0);
      }
      expect(r.outcome, GameOutcome.victory);
      expect(r.round, 3);
      expect(r.totalElapsed, closeTo(60, 0.2));
    });
  });
}
