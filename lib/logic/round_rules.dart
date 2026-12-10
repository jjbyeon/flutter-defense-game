import 'dart:math';

import 'combat.dart';

/// 라운드별 몬스터 수치 (초안).
///
/// 기획서: HP 는 표가 아니라 공식(라운드 → 배율)으로 만들고, 목표 보드 시뮬레이션 테스트로
/// 배율을 맞춘다. 그 시뮬레이션은 5단계에서 붙이고, 지금은 플레이 확인용 초안 공식이다.
class RoundRules {
  const RoundRules._();

  static const double baseHp = 30;
  static const double hpGrowth = 1.15;

  /// 일반 몬스터 HP = 30 × 1.15^(라운드-1) (초안).
  static double monsterHp(int round) {
    var hp = baseHp;
    for (var r = 1; r < round; r++) {
      hp *= hpGrowth;
    }
    return hp;
  }
}

/// 라운드별 아머 타입 (초안: 경갑 → 영체 → 중갑 순환).
class ArmorTypeCycle {
  const ArmorTypeCycle._();

  static ArmorType forRound(int round) =>
      ArmorType.values[(max(round, 1) - 1) % ArmorType.values.length];
}
