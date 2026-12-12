import 'dart:math';

import '../data/round_config.dart';
import 'combat.dart';
import 'economy.dart';
import 'monster.dart';

/// 몬스터 한 마리 스폰 정보.
class SpawnSpec {
  const SpawnSpec({
    required this.kind,
    required this.maxHp,
    required this.armor,
    required this.armorType,
    required this.fieldWeight,
    required this.round,
  });

  final int round;
  final MonsterKind kind;
  final double maxHp;
  final double armor;
  final ArmorType armorType;
  final int fieldWeight;
}

/// 라운드 공식: 라운드 번호 → 몬스터 수, HP, 방어력, 구성.
class RoundRules {
  const RoundRules(this.config);

  final RoundConfig config;

  bool isBossRound(int round) => round % config.bossEvery == 0;

  /// 일반 몬스터 HP = baseHp × hpGrowth^(min(R, L)-1) × hpGrowthLate^(max(R-L, 0)),
  /// L = lateFromRound. 후반은 증가율을 따로 둔다.
  double monsterHp(int round) {
    final r = max(round, 1);
    final early = min(r, config.lateFromRound) - 1;
    final late = max(r - config.lateFromRound, 0);
    return config.baseHp *
        pow(config.hpGrowth, early).toDouble() *
        pow(config.hpGrowthLate, late).toDouble();
  }

  /// 일반 몬스터 방어력 = baseArmor × armorGrowth^(라운드-1)
  double monsterArmor(int round) =>
      config.baseArmor * pow(config.armorGrowth, max(round, 1) - 1).toDouble();

  /// 보스 HP 배율 = bossHpMultiplier × bossHpGrowth^(보스 번째-1)
  double bossHpMultiplier(int round) =>
      config.bossHpMultiplier *
      pow(config.bossHpGrowth, max(round ~/ config.bossEvery, 1) - 1).toDouble();

  /// 라운드 [round] 에 나올 몬스터 목록 (나오는 순서대로).
  ///
  /// 보스 라운드는 보스 1마리만. 일반 라운드는 [Economy.normalMobCount] 마리이고,
  /// 5라운드부터 5마리마다 빠른 몹, 12라운드부터 4마리마다 방어 몹이 섞인다.
  List<SpawnSpec> spawnsFor(int round, ArmorType armorType) {
    final hp = monsterHp(round);
    final armor = monsterArmor(round);
    if (isBossRound(round)) {
      return [
        SpawnSpec(
          kind: MonsterKind.boss,
          maxHp: hp * bossHpMultiplier(round),
          armor: armor * 2,
          armorType: armorType,
          fieldWeight: config.bossFieldWeight,
          round: round,
        ),
      ];
    }
    final count = Economy.normalMobCount(round);
    return [
      for (var i = 1; i <= count; i++)
        if (round >= MonsterKind.armored.firstRound && i % 4 == 0)
          SpawnSpec(
            kind: MonsterKind.armored,
            maxHp: hp * config.armoredHpMultiplier,
            armor: armor * config.armoredArmorMultiplier,
            armorType: armorType,
            fieldWeight: 1,
            round: round,
          )
        else if (round >= MonsterKind.fast.firstRound && i % 5 == 0)
          SpawnSpec(
            kind: MonsterKind.fast,
            maxHp: hp * config.fastHpMultiplier,
            armor: armor,
            armorType: armorType,
            fieldWeight: 1,
            round: round,
          )
        else
          SpawnSpec(
            kind: MonsterKind.normal,
            maxHp: hp,
            armor: armor,
            armorType: armorType,
            fieldWeight: 1,
            round: round,
          ),
    ];
  }

  /// 판마다 라운드별 아머 타입을 미리 정한다. 같은 타입이 3번 넘게 이어지지 않게 한다.
  /// 다음 라운드 타입을 화면에 미리 보여줄 수 있도록 처음에 전부 만든다.
  static List<ArmorType> rollArmorTypes(int rounds, Random rng) {
    final list = <ArmorType>[];
    for (var r = 0; r < rounds; r++) {
      ArmorType t;
      do {
        t = ArmorType.values[rng.nextInt(ArmorType.values.length)];
      } while (list.length >= 2 && list[list.length - 1] == t && list[list.length - 2] == t);
      list.add(t);
    }
    return list;
  }
}
