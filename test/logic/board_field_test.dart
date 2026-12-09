import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const layout = BoardLayout();

  group('보드', () {
    test('전체 7x7, 건설 구역 25칸, 길 24칸', () {
      expect(layout.gridSize, 7);
      expect(layout.buildCells.length, 25);
      var path = 0;
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          if (layout.isPath((x: x, y: y))) path++;
        }
      }
      expect(path, 24);
      expect(layout.pathTileCount, 24);
      expect(layout.buildCells.every(layout.isBuildable), isTrue);
    });

    test('입구는 왼쪽 위, 시계 방향으로 네 모서리를 지난다', () {
      expect(layout.positionAt(0), layout.waypoints[0]);
      expect(layout.positionAt(6), layout.waypoints[1]); // 오른쪽 위
      expect(layout.positionAt(12), layout.waypoints[2]); // 오른쪽 아래
      expect(layout.positionAt(18), layout.waypoints[3]); // 왼쪽 아래
      expect(layout.positionAt(3).y, 0.5); // 위쪽 변을 오른쪽으로
      expect(layout.positionAt(3).x, 3.5);
    });

    test('한 바퀴(24칸)를 돌면 입구로 돌아오고 계속 돈다', () {
      expect(layout.loopLength, 24);
      expect(layout.positionAt(24), layout.positionAt(0));
      expect(layout.positionAt(24 * 5 + 7.25), layout.positionAt(7.25));
    });

    test('길을 따라 1칸씩 가면 24개의 서로 다른 길 타일을 모두 지난다', () {
      final cells = {for (var d = 0; d < 24; d++) layout.cellAt(d.toDouble())};
      expect(cells.length, 24);
      expect(cells.every(layout.isPath), isTrue);
    });

    test('위치는 항상 길 위에 있다', () {
      for (var d = 0.0; d < 48; d += 0.37) {
        expect(layout.isPath(layout.cellAt(d)), isTrue, reason: 'd=$d');
      }
    });
  });

  group('몬스터 이동', () {
    test('속도 1이면 24초에 한 바퀴, 빠른 몹은 1.5배', () {
      final field = Field();
      final normal = field.spawn();
      final fast = field.spawn(kind: MonsterKind.fast);
      for (var i = 0; i < 240; i++) {
        field.update(0.1);
      }
      expect(normal.distance, closeTo(24, 1e-6));
      expect(fast.distance, closeTo(36, 1e-6));
    });

    test('둔화 30% 면 속도 70%', () {
      final m = Field().spawn()..slow = 0.3;
      m.advance(10);
      expect(m.distance, closeTo(7, 1e-9));
    });

    test('죽은 몬스터는 필드에서 빠지고 카운트도 줄어든다', () {
      final field = Field();
      final a = field.spawn();
      field.spawn();
      expect(field.fieldCount, 2);
      expect(a.takeDamage(1000), isTrue);
      field.update(0.1);
      expect(field.monsters.length, 1);
      expect(field.fieldCount, 1);
    });

    test('보스는 필드 몬스터 10마리분으로 센다', () {
      final field = Field()..spawn(kind: MonsterKind.boss)..spawn();
      expect(field.fieldCount, 11);
    });
  });

  group('스폰 타이머', () {
    test('0.5초 간격 20마리: 첫 마리 즉시, 9.5초에 마지막', () {
      final timer = SpawnTimer(count: 20, interval: 0.5);
      expect(timer.tick(0), 1);
      var total = 1;
      for (var t = 0; t < 94; t++) {
        total += timer.tick(0.1);
      }
      expect(total, 19); // 9.4초 시점
      total += timer.tick(0.2);
      expect(total, 20);
      expect(timer.isDone, isTrue);
      expect(timer.tick(10), 0);
    });

    test('프레임이 크게 밀려도 빠짐없이 내보낸다', () {
      final timer = SpawnTimer(count: 5, interval: 1);
      expect(timer.tick(10), 5);
    });
  });
}
