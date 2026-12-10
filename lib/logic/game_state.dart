import 'dart:math';

import '../data/game_data.dart';
import '../data/recipe.dart';
import 'battle.dart';
import 'board.dart';
import 'economy.dart';
import 'field.dart';
import 'merge.dart';
import 'monster.dart';
import 'recipe_rules.dart';
import 'roll_mode.dart';
import 'round_rules.dart';
import 'tower.dart';
import 'tower_factory.dart';

enum SummonResult { ok, notEnoughGold, boardFull }

/// 타워를 끌어다 놓았을 때 일어나는 일.
enum DropAction {
  /// 빈 칸으로 이동
  move,

  /// 같은 등급(흔함~특별함) 위에 놓아 합성
  merge,

  /// 다른 등급, 또는 희귀함 이상끼리 자리 바꿈
  swap,

  /// 제자리이거나 놓을 수 없는 곳
  none,
}

/// 한 판의 게임 상태. Spring 으로 치면 상태를 가진 도메인 서비스.
///
/// 화면(Flame·Flutter)은 이 클래스의 메서드를 호출하고 결과 상태를 그리기만 한다.
class GameState {
  GameState({
    required this.data,
    required this.mode,
    Random? rng,
    BoardLayout layout = const BoardLayout(),
  })  : rng = rng ?? Random(),
        field = Field(layout: layout) {
    factory = TowerFactory(data: data, mode: mode, rng: this.rng);
    battle = Battle(field: field, rng: this.rng);
  }

  final GameData data;
  final RollMode mode;
  final Random rng;
  final Field field;
  late final TowerFactory factory;
  late final Battle battle;

  int gold = Economy.startingGold;
  int summonLevel = 1;

  /// 건설 구역 위 타워. 키는 칸 좌표.
  final Map<Cell, Tower> board = {};

  BoardLayout get layout => field.layout;

  // ---- 소환 ----

  List<Cell> get emptyCells =>
      [for (final c in layout.buildCells) if (!board.containsKey(c)) c];

  /// 20골드로 소환해 빈 칸 중 하나에 랜덤 배치한다.
  SummonResult summon() {
    if (gold < Economy.summonCost) return SummonResult.notEnoughGold;
    final empty = emptyCells;
    if (empty.isEmpty) return SummonResult.boardFull;
    gold -= Economy.summonCost;
    board[empty[rng.nextInt(empty.length)]] = factory.summon(summonLevel);
    return SummonResult.ok;
  }

  int? get summonLevelUpgradeCost => Economy.upgradeCost(summonLevel);

  bool upgradeSummonLevel() {
    final cost = summonLevelUpgradeCost;
    if (cost == null || gold < cost) return false;
    gold -= cost;
    summonLevel++;
    return true;
  }

  // ---- 드래그: 이동 / 합성 / 자리 바꿈 ----

  /// 손가락을 떼기 전 미리보기.
  DropAction previewDrop(Cell from, Cell to) {
    final moving = board[from];
    if (moving == null || from == to || !layout.isBuildable(to)) {
      return DropAction.none;
    }
    final target = board[to];
    if (target == null) return DropAction.move;
    if (MergeRules.canMerge(moving, target)) return DropAction.merge;
    return DropAction.swap;
  }

  /// 놓기 실행. 합성 결과는 놓은 칸([to])에 생긴다.
  DropAction drop(Cell from, Cell to) {
    final action = previewDrop(from, to);
    final moving = board[from];
    final target = board[to];
    switch (action) {
      case DropAction.move:
        board
          ..remove(from)
          ..[to] = moving!;
      case DropAction.merge:
        board
          ..remove(from)
          ..[to] = MergeRules.merge(moving!, target!, factory);
      case DropAction.swap:
        board
          ..[from] = target!
          ..[to] = moving!;
      case DropAction.none:
        break;
    }
    battle.prune(board.values);
    return action;
  }

  /// 드래그 중 빛낼 합성 가능 칸.
  List<Cell> mergeableWith(Cell from) {
    final moving = board[from];
    if (moving == null) return const [];
    return [
      for (final e in board.entries)
        if (MergeRules.canMerge(moving, e.value)) e.key,
    ];
  }

  // ---- 판매 ----

  /// 판매하고 환급액을 돌려준다. 빈 칸이면 0.
  int sell(Cell cell) {
    final t = board.remove(cell);
    if (t == null) return 0;
    final refund = Economy.sellRefund(t.purchaseCost);
    gold += refund;
    battle.prune(board.values);
    return refund;
  }

  // ---- 조합 (버튼 탭) ----

  /// 이 칸의 타워가 재료로 들어가는, 지금 만들 수 있는 조합식.
  List<Recipe> recipesFor(Cell cell) {
    final t = board[cell];
    if (t == null) return const [];
    return RecipeRules.recipesUsing(t, data.recipes, board.values);
  }

  /// 조합 버튼 탭. 결과 타워는 버튼을 누른 칸에 생기고 나머지 재료 칸은 비워진다.
  Tower? combine(Recipe recipe, Cell cell) {
    final pressed = board[cell];
    if (pressed == null) return null;
    final res = RecipeRules.combine(recipe, board.values, factory, preferred: pressed);
    board.removeWhere((_, t) => res.consumed.contains(t));
    board[cell] = res.result;
    battle.prune(board.values);
    return res.result;
  }

  // ---- 진행 ----

  /// 임시 데모 웨이브 (5단계에서 라운드·보스·카운트다운 규칙으로 교체).
  static const double demoWaveSeconds = 20;
  static const int demoWaveCount = 20;

  int round = 0;
  SpawnTimer? _spawner;
  double _waveElapsed = demoWaveSeconds;

  /// [dt] 초 진행: 스폰, 이동, 타워 공격, 처치 골드.
  List<AttackEvent> update(double dt) {
    _waveElapsed += dt;
    if (_waveElapsed >= demoWaveSeconds) {
      _waveElapsed = 0;
      round++;
      _spawner = SpawnTimer(count: demoWaveCount, interval: 0.5);
    }
    final n = _spawner?.tick(dt) ?? 0;
    for (var i = 0; i < n; i++) {
      final fast = _spawner!.spawned % 5 == 0;
      field.spawn(
        kind: fast ? MonsterKind.fast : MonsterKind.normal,
        maxHp: RoundRules.monsterHp(round) * (fast ? 0.7 : 1.0),
        armorType: ArmorTypeCycle.forRound(round),
      );
    }
    final result = battle.update(dt, board, round: max(round, 1));
    gold += result.gold;
    field.update(dt);
    return result.events;
  }

  double get secondsToNextWave => demoWaveSeconds - _waveElapsed;
}
