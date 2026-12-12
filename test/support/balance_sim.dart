import 'dart:math';

import 'package:flutter_defense_game/data/game_data.dart';
import 'package:flutter_defense_game/data/round_config.dart';
import 'package:flutter_defense_game/logic/logic.dart';

/// 목표 보드 한 칸: (타워 id, 등급).
typedef BoardSpec = List<(String, Tier)>;

/// 보드를 굴림 100% 로 만든다 (스킬은 후보 중 첫 번째, 배치는 가운데부터).
Map<Cell, Tower> buildBoard(GameData data, BoardSpec spec) {
  const order = [
    (x: 3, y: 3), (x: 2, y: 2), (x: 4, y: 2), (x: 2, y: 4), (x: 4, y: 4),
    (x: 3, y: 2), (x: 2, y: 3), (x: 4, y: 3), (x: 3, y: 4), (x: 1, y: 1),
    (x: 5, y: 1), (x: 1, y: 5), (x: 5, y: 5),
  ];
  var id = 1;
  return {
    for (var i = 0; i < spec.length; i++)
      order[i]: Tower(
        id: id++,
        def: data.tower(spec[i].$1),
        tier: spec[i].$2,
        roll: StatRoll.fixed,
        purchaseCost: 0,
        skill: spec[i].$2.hasOptions
            ? data.skill(data.tower(spec[i].$1).skillIds.first)
            : null,
      ),
  };
}

/// 라운드 하나를 따로 돌려서, 라운드 시간([seconds] 를 주면 그 시간) 안에 잡은 비율을 구한다.
/// 아머 타입은 세 가지 평균. [upgradeBonus] 는 모든 타워에 같은 등급 공통 강화.
double killRate(
  GameData data,
  BoardSpec spec,
  int round, {
  RoundConfig config = const RoundConfig(),
  double? seconds,
  double upgradeBonus = 0,
}) {
  var total = 0.0;
  for (final armor in ArmorType.values) {
    final field = Field();
    final battle = Battle(field: field, rng: Random(round));
    final board = buildBoard(data, spec);
    final spawns = RoundRules(config).spawnsFor(round, armor);
    final monsters = <Monster>[];
    const dt = 0.05;
    var clock = 0.0;
    var next = 0;
    for (var t = 0.0; t < (seconds ?? config.roundSeconds); t += dt) {
      while (next < spawns.length && clock >= next * config.spawnInterval) {
        monsters.add(field.spawnSpec(spawns[next++]));
      }
      battle.update(dt, board, upgradeBonusOf: (_) => upgradeBonus);
      field.update(dt);
      clock += dt;
    }
    final weight = monsters.fold<int>(0, (s, m) => s + m.fieldCountWeight);
    final killed = monsters
        .where((m) => !m.isAlive)
        .fold<int>(0, (s, m) => s + m.fieldCountWeight);
    total += killed / weight;
  }
  return total / ArmorType.values.length;
}
