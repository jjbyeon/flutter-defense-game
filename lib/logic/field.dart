import 'board.dart';
import 'combat.dart';
import 'monster.dart';
import 'round_rules.dart';

/// 필드 상태: 몬스터 스폰과 이동, 필드 몬스터 수 집계.
///
/// 라운드 진행·보스·카운트다운 패배는 5단계에서 이 위에 얹는다.
/// 지금은 "일정 간격으로 몬스터를 내보내고 길을 돌게 하는" 최소 규칙만 담당한다.
class Field {
  Field({this.layout = const BoardLayout()});

  final BoardLayout layout;
  final List<Monster> monsters = [];
  int _nextId = 1;

  /// 패배 판정용 필드 몬스터 수 (보스는 가중치만큼).
  int get fieldCount => monsters
      .where((m) => m.isAlive)
      .fold(0, (sum, m) => sum + m.fieldCountWeight);

  /// 입구에 몬스터 하나를 내보낸다.
  Monster spawn({
    MonsterKind kind = MonsterKind.normal,
    double maxHp = 100,
    double armor = 0,
    ArmorType armorType = ArmorType.light,
    int? fieldWeight,
    int round = 1,
  }) {
    final m = Monster(
      id: _nextId++,
      kind: kind,
      maxHp: maxHp,
      armor: armor,
      armorType: armorType,
      spawnRound: round,
      fieldCountWeight:
          fieldWeight ?? (kind == MonsterKind.boss ? Monster.bossFieldWeight : 1),
    );
    monsters.add(m);
    return m;
  }

  /// 스폰 정보대로 내보낸다.
  Monster spawnSpec(SpawnSpec s) => spawn(
        kind: s.kind,
        maxHp: s.maxHp,
        armor: s.armor,
        armorType: s.armorType,
        fieldWeight: s.fieldWeight,
        round: s.round,
      );

  /// 모든 몬스터를 [dt] 초만큼 움직이고 죽은 몬스터를 치운다.
  void update(double dt) {
    for (final m in monsters) {
      m.advance(dt);
    }
    monsters.removeWhere((m) => !m.isAlive);
  }
}

/// 일정 간격으로 정해진 수만큼 내보내는 스폰 타이머.
class SpawnTimer {
  SpawnTimer({required this.count, required this.interval})
      : assert(interval > 0);

  final int count;
  final double interval;
  double _elapsed = 0;
  int _spawned = 0;

  int get spawned => _spawned;
  bool get isDone => _spawned >= count;

  /// [dt] 초 경과. 이번에 내보내야 할 마리 수를 돌려준다. 첫 마리는 0초에 나온다.
  int tick(double dt) {
    if (isDone) return 0;
    _elapsed += dt;
    var n = 0;
    while (!isDone && _elapsed >= _spawned * interval) {
      _spawned++;
      n++;
    }
    return n;
  }
}
