import 'dart:math';

/// 타일 좌표 (열 x, 행 y). 왼쪽 위가 (0,0), 오른쪽·아래로 증가.
typedef Cell = ({int x, int y});

/// 보드 배치: 가운데 5x5 건설 구역 + 바깥 한 칸 두께 사각형 길. 전체 7x7, 길 24칸.
///
/// 몬스터는 왼쪽 위 모서리(입구)에서 나와 시계 방향으로 길을 무한히 돈다.
/// 길찾기 없이 네 모서리 웨이포인트만으로 위치를 계산한다.
class BoardLayout {
  const BoardLayout({this.buildSize = 5});

  /// 건설 구역 한 변 칸 수.
  final int buildSize;

  /// 전체 한 변 칸 수 (건설 구역 + 양쪽 길).
  int get gridSize => buildSize + 2;

  /// 길 한 바퀴의 길이(타일 단위). 길 타일 중심을 잇는 정사각형 둘레 = 4 × (gridSize - 1).
  double get loopLength => 4.0 * (gridSize - 1);

  /// 길 타일 수 (= 한 바퀴 길이, 7x7 이면 24).
  int get pathTileCount => 4 * (gridSize - 1);

  bool isPath(Cell c) =>
      isInside(c) &&
      (c.x == 0 || c.y == 0 || c.x == gridSize - 1 || c.y == gridSize - 1);

  bool isBuildable(Cell c) => isInside(c) && !isPath(c);

  bool isInside(Cell c) =>
      c.x >= 0 && c.y >= 0 && c.x < gridSize && c.y < gridSize;

  /// 건설 가능한 칸 전체 (행 우선).
  List<Cell> get buildCells => [
        for (var y = 1; y <= buildSize; y++)
          for (var x = 1; x <= buildSize; x++) (x: x, y: y),
      ];

  /// 시계 방향 웨이포인트 (타일 중심 좌표, 타일 단위). 입구 = 첫 번째.
  List<Point<double>> get waypoints {
    final m = (gridSize - 1).toDouble() + 0.5;
    return [
      const Point(0.5, 0.5), // 왼쪽 위 (입구)
      Point(m, 0.5), // 오른쪽 위
      Point(m, m), // 오른쪽 아래
      Point(0.5, m), // 왼쪽 아래
    ];
  }

  /// 입구에서 [distance] 만큼 시계 방향으로 간 지점 (타일 단위 좌표).
  /// 한 바퀴를 넘으면 다시 처음부터 돈다.
  Point<double> positionAt(double distance) {
    final side = (gridSize - 1).toDouble();
    var d = distance % loopLength;
    if (d < 0) d += loopLength;
    final wp = waypoints;
    final segment = min((d / side).floor(), 3);
    final t = d - segment * side;
    final from = wp[segment];
    final to = wp[(segment + 1) % 4];
    final dx = (to.x - from.x).sign;
    final dy = (to.y - from.y).sign;
    return Point(from.x + dx * t, from.y + dy * t);
  }

  /// [distance] 위치가 속한 길 타일.
  Cell cellAt(double distance) {
    final p = positionAt(distance);
    return (
      x: p.x.floor().clamp(0, gridSize - 1),
      y: p.y.floor().clamp(0, gridSize - 1),
    );
  }
}
