import 'dart:math';

import 'package:flutter_defense_game/logic/roll_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RollMode', () {
    for (final mode in RollMode.values) {
      test('${mode.label}: 모든 굴림이 범위 안', () {
        final rng = Random(1);
        for (var i = 0; i < 10000; i++) {
          final r = mode.roll(rng);
          expect(r, greaterThanOrEqualTo(mode.min));
          expect(r, lessThanOrEqualTo(mode.max));
        }
      });

      test('${mode.label}: 평균이 100% 근처 (97~101%)', () {
        final rng = Random(42);
        const n = 200000;
        var sum = 0.0;
        for (var i = 0; i < n; i++) {
          sum += mode.roll(rng);
        }
        final mean = sum / n;
        expect(mean, closeTo(mode.expectedMean, 0.01));
        expect(mean, inInclusiveRange(0.97, 1.01));
      });
    }

    test('기획서 표의 100% 미만 확률과 상위 구간 확률', () {
      // (모드, 100% 미만 기대, 상위 기준, 상위 기대)
      final cases = [
        (RollMode.chaos, 0.57, 1.50, 0.18),
        (RollMode.standard, 0.56, 1.30, 0.16),
        (RollMode.stable, 0.55, 1.15, 0.11),
      ];
      final rng = Random(7);
      const n = 100000;
      for (final (mode, below100, topCut, topRate) in cases) {
        var below = 0, top = 0;
        for (var i = 0; i < n; i++) {
          final r = mode.roll(rng);
          if (r < 1.0) below++;
          if (r >= topCut) top++;
        }
        expect(below / n, closeTo(below100, 0.01), reason: mode.label);
        expect(top / n, closeTo(topRate, 0.01), reason: mode.label);
      }
    });

    test('percentile 은 양 끝에서 0과 1', () {
      for (final mode in RollMode.values) {
        expect(mode.percentile(mode.min), 0.0);
        expect(mode.percentile(mode.max), closeTo(1.0, 1e-12));
      }
    });
  });

  group('StatRoll', () {
    test('공격력과 공격속도는 따로 굴린다', () {
      final rng = Random(3);
      var different = 0;
      for (var i = 0; i < 100; i++) {
        final r = StatRoll.roll(RollMode.chaos, rng);
        if ((r.attack - r.speed).abs() > 1e-9) different++;
      }
      expect(different, greaterThan(95));
    });

    test('품질 등급: 양 끝과 중간', () {
      const mode = RollMode.standard;
      expect(const StatRoll(attack: 1.5, speed: 1.5).grade(mode), QualityGrade.s);
      expect(const StatRoll(attack: 0.6, speed: 0.6).grade(mode), QualityGrade.c);
      final mid = mode.min * pow(mode.max / mode.min, 0.5).toDouble();
      expect(StatRoll(attack: mid, speed: mid).grade(mode), QualityGrade.b);
    });

    test('흔함 고정 수치는 100%', () {
      expect(StatRoll.fixed.attack, 1.0);
      expect(StatRoll.fixed.speed, 1.0);
    });
  });
}
