import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/board.dart';
import '../logic/field.dart';
import '../logic/monster.dart';

/// 전투 화면 Flame 게임.
///
/// 규칙과 상태는 logic 계층의 [Field] 가 갖고, 여기서는 매 프레임 [Field.update] 를
/// 부르고 그 상태를 그리기만 한다 (Controller → Service 호출과 같은 관계).
class BoardGame extends FlameGame {
  BoardGame({Field? field}) : field = field ?? Field();

  final Field field;

  /// 오버레이(Flutter 위젯)가 구독하는 값.
  final ValueNotifier<int> fieldCount = ValueNotifier(0);
  final ValueNotifier<int> wave = ValueNotifier(0);

  /// 임시 데모 웨이브: 20초마다 20마리를 0.5초 간격으로. 5단계에서 라운드 규칙으로 교체.
  static const double demoWaveSeconds = 20;
  static const int demoWaveCount = 20;

  BoardLayout get layout => field.layout;

  /// 화면 크기에 맞춘 타일 한 칸 크기(픽셀)와 보드 왼쪽 위 위치.
  double tileSize = 0;
  Vector2 boardOrigin = Vector2.zero();

  SpawnTimer? _spawner;
  double _waveElapsed = demoWaveSeconds; // 시작하자마자 첫 웨이브

  @override
  Color backgroundColor() => const Color(0xFF1B1F24);

  @override
  Future<void> onLoad() async {
    for (var y = 0; y < layout.gridSize; y++) {
      for (var x = 0; x < layout.gridSize; x++) {
        add(TileComponent((x: x, y: y)));
      }
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    tileSize = min(size.x, size.y) / layout.gridSize;
    boardOrigin = Vector2(
      (size.x - tileSize * layout.gridSize) / 2,
      (size.y - tileSize * layout.gridSize) / 2,
    );
  }

  /// 타일 단위 좌표 → 화면 픽셀 좌표.
  Vector2 toScreen(Point<double> tilePos) =>
      boardOrigin + Vector2(tilePos.x * tileSize, tilePos.y * tileSize);

  @override
  void update(double dt) {
    _waveElapsed += dt;
    if (_waveElapsed >= demoWaveSeconds) {
      _waveElapsed = 0;
      wave.value++;
      _spawner = SpawnTimer(count: demoWaveCount, interval: 0.5);
    }
    final toSpawn = _spawner?.tick(dt) ?? 0;
    for (var i = 0; i < toSpawn; i++) {
      // 데모: 5마리마다 빠른 몹을 섞어 속도 차이를 보여준다.
      final kind = _spawner!.spawned % 5 == 0 ? MonsterKind.fast : MonsterKind.normal;
      add(MonsterComponent(field.spawn(kind: kind)));
    }

    field.update(dt);
    fieldCount.value = field.fieldCount;
    super.update(dt);
  }
}

/// 보드 타일 하나. 길은 갈색, 건설 구역은 초록.
class TileComponent extends PositionComponent with HasGameReference<BoardGame> {
  TileComponent(this.cell);

  final Cell cell;
  static final _pathPaint = Paint()..color = const Color(0xFF6D5A3F);
  static final _buildPaint = Paint()..color = const Color(0xFF2F4A3A);

  @override
  void update(double dt) {
    final t = game.tileSize;
    position = game.boardOrigin + Vector2(cell.x * t, cell.y * t);
    size = Vector2.all(t);
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromLTWH(1, 1, size.x - 2, size.y - 2);
    canvas.drawRect(rect, game.layout.isPath(cell) ? _pathPaint : _buildPaint);
  }
}

/// 몬스터 표시. 위치는 logic 의 [Monster.distance] 를 [BoardLayout.positionAt] 으로 변환.
class MonsterComponent extends PositionComponent with HasGameReference<BoardGame> {
  MonsterComponent(this.monster) : super(anchor: Anchor.center, priority: 10);

  final Monster monster;
  static final _normal = Paint()..color = const Color(0xFFE05555);
  static final _fast = Paint()..color = const Color(0xFFF2B33D);

  @override
  void update(double dt) {
    if (!monster.isAlive) {
      removeFromParent();
      return;
    }
    position = game.toScreen(game.layout.positionAt(monster.distance));
    size = Vector2.all(game.tileSize * 0.45);
  }

  @override
  void render(Canvas canvas) {
    canvas.drawCircle(
      Offset(size.x / 2, size.y / 2),
      size.x / 2,
      monster.kind == MonsterKind.fast ? _fast : _normal,
    );
  }
}
