import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

/// 전투 화면 자리잡기용 Flame 게임: 7x7 보드(가운데 5x5 건설 구역 + 바깥 길 24칸)만 그린다.
/// 몬스터 이동·타워 배치는 다음 단계(3~4단계)에서 붙인다.
class BoardGame extends FlameGame {
  static const int gridSize = 7;

  @override
  Color backgroundColor() => const Color(0xFF1B1F24);

  @override
  Future<void> onLoad() async {
    final tile = size.x < size.y ? size.x / gridSize : size.y / gridSize;
    final origin = Vector2(
      (size.x - tile * gridSize) / 2,
      (size.y - tile * gridSize) / 2,
    );
    for (var row = 0; row < gridSize; row++) {
      for (var col = 0; col < gridSize; col++) {
        final isPath =
            row == 0 || col == 0 || row == gridSize - 1 || col == gridSize - 1;
        add(RectangleComponent(
          position: origin + Vector2(col * tile, row * tile),
          size: Vector2.all(tile - 2),
          paint: Paint()
            ..color = isPath ? const Color(0xFF6D5A3F) : const Color(0xFF2F4A3A),
        ));
      }
    }
  }
}
