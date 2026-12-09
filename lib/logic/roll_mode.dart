import 'dart:math';

/// 게임 시작 시 고르는 수치 굴림 모드.
///
/// 범위는 그대로 두고 로그 균등 분포로 굴려서 세 모드의 평균을 모두 100% 근처로 맞춘다.
enum RollMode {
  /// 혼돈: 40~200%
  chaos(min: 0.40, max: 2.00, label: '혼돈'),

  /// 표준: 60~150%
  standard(min: 0.60, max: 1.50, label: '표준'),

  /// 안정: 80~120%
  stable(min: 0.80, max: 1.20, label: '안정');

  const RollMode({required this.min, required this.max, required this.label});

  final double min;
  final double max;
  final String label;

  /// 로그 균등 분포로 배율 하나를 뽑는다. `min * (max/min)^u`, u ~ U[0,1).
  double roll(Random rng) => min * pow(max / min, rng.nextDouble()).toDouble();

  /// 배율이 범위 안 어디쯤인지 로그 공간에서 0.0~1.0 으로 나타낸다.
  /// 모드마다 범위가 달라도 품질 등급을 같은 기준으로 매기기 위해 쓴다.
  double percentile(double multiplier) {
    final p = log(multiplier / min) / log(max / min);
    return p.clamp(0.0, 1.0).toDouble();
  }

  /// 로그 균등 분포의 이론 평균: (max - min) / ln(max/min).
  double get expectedMean => (max - min) / log(max / min);
}

/// 공격력·공격속도 두 수치의 품질 등급. 타워 아이콘 테두리 색으로 보여준다.
enum QualityGrade { c, b, a, s }

/// 타워 하나의 굴림 결과. 공격력과 공격속도를 따로 굴린다.
class StatRoll {
  const StatRoll({required this.attack, required this.speed});

  /// 흔함처럼 옵션이 없는 타워: 둘 다 100% 고정.
  static const fixed = StatRoll(attack: 1.0, speed: 1.0);

  final double attack;
  final double speed;

  factory StatRoll.roll(RollMode mode, Random rng) =>
      StatRoll(attack: mode.roll(rng), speed: mode.roll(rng));

  /// 두 수치의 로그 백분위 평균으로 품질 등급을 매긴다 (초안 기준값).
  /// C: 0.4 미만, B: 0.4~0.7, A: 0.7~0.9, S: 0.9 이상
  QualityGrade grade(RollMode mode) {
    final avg = (mode.percentile(attack) + mode.percentile(speed)) / 2;
    if (avg >= 0.9) return QualityGrade.s;
    if (avg >= 0.7) return QualityGrade.a;
    if (avg >= 0.4) return QualityGrade.b;
    return QualityGrade.c;
  }

  @override
  String toString() =>
      'StatRoll(attack: ${(attack * 100).toStringAsFixed(0)}%, '
      'speed: ${(speed * 100).toStringAsFixed(0)}%)';
}
