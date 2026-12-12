import 'dart:math';

/// 유틸 효과 종류. 효과 크기는 타워의 "공격력 비율"에 비례하고 상한이 있다.
/// 타입 상성 배율은 유틸에는 적용하지 않는다.
enum UtilityKind {
  /// 둔화(얼음술사): 이동속도 -20%, 상한 -60%, 2초, 보스 절반
  slow(label: '둔화', base: 0.20, cap: 0.60, duration: 2.0, bossFactor: 0.5),

  /// 방깎(파괴자): 방어력 -15%, 상한 -50%, 3초, 보스 그대로
  armorBreak(label: '방깎', base: 0.15, cap: 0.50, duration: 3.0, bossFactor: 1.0),

  /// 기절(번개술사): 확률 5%, 상한 15%, 0.5초, 보스 무효
  stun(label: '기절', base: 0.05, cap: 0.15, duration: 0.5, bossFactor: 0.0),

  /// 받는 피해 증가(파괴자 스킬): +15%, 상한 +50%, 3초, 보스 그대로
  vulnerable(label: '받는 피해 증가', base: 0.15, cap: 0.50, duration: 3.0, bossFactor: 1.0);

  const UtilityKind({
    required this.label,
    required this.base,
    required this.cap,
    required this.duration,
    required this.bossFactor,
  });

  final String label;
  final double base;
  final double cap;
  final double duration;
  final double bossFactor;
}

/// 상한까지 어떻게 다가가는지. 밸런스 테스트 후 정한다.
enum UtilityCurve {
  /// 효과 = min(기본 × 비율, 상한)
  linearCapped,

  /// 효과 = 상한 × x / (x + 상한), x = 기본 × 비율
  asymptotic,
}

/// 유틸 효과 크기를 계산한다.
///
/// [capBonus] 는 타워별 상한 추가 (빙룡 둔화 +10%).
/// [attackRatio] 는 타워의 공격력 비율 (최종 공격력 / 등급 기준 공격력).
/// 예) 굴림 130%, 강화 0 이면 1.3 → 둔화 26%.
double utilityEffect(
  UtilityKind kind, {
  required double attackRatio,
  bool isBoss = false,
  UtilityCurve curve = UtilityCurve.linearCapped,
  double capBonus = 0,
}) {
  final x = kind.base * max(0.0, attackRatio);
  final cap = kind.cap + capBonus;
  final effect = switch (curve) {
    UtilityCurve.linearCapped => min(x, cap),
    UtilityCurve.asymptotic => cap * x / (x + cap),
  };
  return isBoss ? effect * kind.bossFactor : effect;
}

/// 같은 유틸이 여러 번 걸리면 합산하지 않고 가장 강한 값 하나만 적용한다.
double strongestEffect(Iterable<double> effects) =>
    effects.fold(0.0, (best, e) => e > best ? e : best);
