import 'dart:io';

import 'package:flutter_defense_game/data/round_config.dart';
import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/balance_sim.dart';
import '../test_data.dart';

/// 기획서 "경제와 진행 목표": 몹 체력은 시뮬레이션으로 맞춘다.
/// 목표 보드가 그 라운드 몹의 95% 이상을 라운드 시간 안에 잡아야 하고,
/// 목표에 못 미친 보드로는 다음 구간을 버티기 어려워야 한다.
///
/// HP 배율(rounds.json 의 baseHp, hpGrowth, bossHpMultiplier)을 바꾸면 이 테스트로 확인한다.
/// 보드 구성은 수치 100% 기준이며, 종류 조합은 실제 판과 다를 수 있는 대표 예시다.
void main() {
  final data = loadTestData();
  final config = RoundConfig.fromJsonString(File('assets/data/rounds.json').readAsStringSync());

  // 10라운드 목표: 희귀함 1 + 특별함 3 + 잔여 (흔함 환산 약 23)
  final board10 = [
    ('archer', Tier.rare),
    ('mage', Tier.special),
    ('ice', Tier.special),
    ('cannon', Tier.special),
    ('breaker', Tier.uncommon),
    ('lightning', Tier.common),
  ];
  // 20라운드 목표: 전설 1 + 잔여 (흔함 환산 약 47). 명궁 = 희귀함 궁수 2 + 희귀함 얼음술사
  final board20 = [
    ('marksman', Tier.legend),
    ('mage', Tier.rare),
    ('cannon', Tier.rare),
    ('ice', Tier.special),
    ('breaker', Tier.uncommon),
    ('lightning', Tier.common),
  ];

  test('rounds.json 이 기본값과 같다 (설정 파일 읽기 확인)', () {
    expect(config.maxRound, 50);
    expect(config.hpGrowth, const RoundConfig().hpGrowth);
  });

  test('10라운드 목표 보드는 1~9라운드 몹을 95% 이상 잡는다', () {
    for (final r in [1, 5, 9]) {
      expect(killRate(data, board10, r, config: config), greaterThanOrEqualTo(0.95),
          reason: 'R$r');
    }
  });

  test('20라운드 목표 보드는 11~19라운드 몹을 95% 이상 잡는다', () {
    for (final r in [11, 15, 19]) {
      expect(killRate(data, board20, r, config: config), greaterThanOrEqualTo(0.95),
          reason: 'R$r');
    }
  });

  test('10라운드 보드에 머물면 19라운드는 못 막는다', () {
    expect(killRate(data, board10, 19, config: config), lessThan(0.5));
  });

  test('20라운드 보드에 머물면 25라운드는 못 막는다', () {
    expect(killRate(data, board20, 25, config: config), lessThan(0.8));
  });

  test('보스: 목표 보드가 다음 라운드가 끝나기 전(40초)에 잡는다', () {
    expect(killRate(data, board10, 10, config: config, seconds: 40), 1.0);
    expect(killRate(data, board20, 20, config: config, seconds: 40), 1.0);
  });

  test('10라운드 보스는 자기 라운드(20초) 안에는 잡기 어렵다 (패배 카운트 압박)', () {
    expect(killRate(data, board10, 10, config: config), 0.0);
  });
}
