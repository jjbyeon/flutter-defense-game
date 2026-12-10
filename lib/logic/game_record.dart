/// 한 판의 기록. 최고 기록은 굴림 모드별로 따로 저장한다.
class GameRecord {
  const GameRecord({required this.round, required this.victory, required this.seconds});

  /// 도달 라운드.
  final int round;
  final bool victory;

  /// 플레이 시간(초). 클리어면 클리어 시간.
  final double seconds;

  /// 더 좋은 기록인가: 클리어 > 높은 라운드 > (클리어끼리) 짧은 시간.
  bool isBetterThan(GameRecord? other) {
    if (other == null) return true;
    if (victory != other.victory) return victory;
    if (round != other.round) return round > other.round;
    return victory && seconds < other.seconds;
  }

  Map<String, Object> toJson() => {'round': round, 'victory': victory, 'seconds': seconds};

  factory GameRecord.fromJson(Map<String, dynamic> j) => GameRecord(
        round: j['round'] as int,
        victory: j['victory'] as bool,
        seconds: (j['seconds'] as num).toDouble(),
      );
}
