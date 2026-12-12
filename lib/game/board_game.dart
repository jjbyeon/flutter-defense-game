import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/battle.dart';
import '../logic/board.dart';
import '../logic/game_state.dart';
import '../logic/merge.dart';
import '../logic/round_runner.dart';
import '../logic/monster.dart';
import '../logic/tier.dart';
import '../logic/tower.dart';
import '../logic/upgrades.dart';
import '../logic/roll_mode.dart';
import '../ui/palette.dart';

/// 전투 화면 Flame 게임.
///
/// 규칙과 상태는 logic 계층의 [GameState] 가 갖고, 여기서는 매 프레임 [GameState.update] 를
/// 부르고 그 상태를 그리기만 한다 (Controller → Service 호출과 같은 관계).
class BoardGame extends FlameGame {
  BoardGame(this.state);

  final GameState state;

  // ---- Flutter 오버레이가 구독하는 값 ----
  final ValueNotifier<int> fieldCount = ValueNotifier(0);
  final ValueNotifier<int> wave = ValueNotifier(0);
  final ValueNotifier<int> gold = ValueNotifier(0);
  final ValueNotifier<int> nextWaveSeconds = ValueNotifier(0);

  /// 패배 카운트다운 남은 초 (없으면 null).
  final ValueNotifier<double?> countdown = ValueNotifier(null);

  /// 판 결과. playing 이 아니면 화면이 결과 화면으로 넘어간다.
  final ValueNotifier<GameOutcome> outcome = ValueNotifier(GameOutcome.playing);

  /// 탭으로 선택한 타워 칸 (정보 팝업).
  final ValueNotifier<Cell?> selected = ValueNotifier(null);

  /// 드래그 중 안내 문구 ("합성: 궁수 또는 마법사 (특별함)" 등).
  final ValueNotifier<String?> dragHint = ValueNotifier(null);

  /// 보드가 바뀔 때마다 증가. 팝업이 내용을 다시 그릴 때 쓴다.
  final ValueNotifier<int> revision = ValueNotifier(0);

  BoardLayout get layout => state.layout;

  /// 화면 크기에 맞춘 타일 한 칸 크기(픽셀)와 보드 왼쪽 위 위치, 판매 구역.
  double tileSize = 0;
  Vector2 boardOrigin = Vector2.zero();
  Rect sellZone = Rect.zero;

  /// 드래그 중인 타워의 원래 칸과 지금 손가락 아래 칸.
  Cell? dragFrom;
  Cell? dragOver;
  bool dragOverSell = false;
  Set<Cell> mergeHighlights = {};

  final Map<int, TowerComponent> _towerViews = {};
  final Set<int> _monsterViews = {};

  @override
  Color backgroundColor() => const Color(0xFF1B1F24);

  @override
  Future<void> onLoad() async {
    for (var y = 0; y < layout.gridSize; y++) {
      for (var x = 0; x < layout.gridSize; x++) {
        add(TileComponent((x: x, y: y)));
      }
    }
    add(SellZoneComponent());
    add(ZoneLayer());
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    const sellRows = 1.1; // 보드 아래 판매 구역 높이 (타일 배수)
    tileSize = min(size.x / layout.gridSize, size.y / (layout.gridSize + sellRows + 0.3));
    final boardPx = tileSize * layout.gridSize;
    boardOrigin = Vector2((size.x - boardPx) / 2, 0);
    sellZone = Rect.fromLTWH(
      boardOrigin.x,
      boardPx + tileSize * 0.3,
      boardPx,
      tileSize * sellRows,
    );
  }

  /// 타일 단위 좌표 → 화면 픽셀 좌표.
  Vector2 toScreen(Point<double> tilePos) =>
      boardOrigin + Vector2(tilePos.x * tileSize, tilePos.y * tileSize);

  Vector2 cellCenter(Cell c) => toScreen(Battle.cellCenter(c));

  /// 화면 좌표 → 칸. 보드 밖이면 null.
  Cell? cellAt(Vector2 p) {
    final local = (p - boardOrigin) / tileSize;
    final c = (x: local.x.floor(), y: local.y.floor());
    return layout.isInside(c) ? c : null;
  }

  // ---- 조작 (Flutter 버튼에서 호출) ----

  SummonResult summon() {
    final r = state.summon();
    _changed();
    return r;
  }

  bool buyUpgrade(UpgradeGroup g) {
    final ok = state.buyUpgrade(g);
    _changed();
    return ok;
  }

  bool upgradeSummonLevel() {
    final ok = state.upgradeSummonLevel();
    _changed();
    return ok;
  }

  void sellSelected() {
    final c = selected.value;
    if (c == null) return;
    state.sell(c);
    selected.value = null;
    _changed();
  }

  void combineAt(Cell cell, int recipeIndex) {
    final recipes = state.recipesFor(cell);
    if (recipeIndex >= recipes.length) return;
    state.combine(recipes[recipeIndex], cell);
    _changed();
  }

  void _changed() {
    gold.value = state.gold;
    revision.value++;
  }

  // ---- 드래그 (TowerComponent 에서 호출) ----

  void onTowerDragStart(Cell from) {
    dragFrom = from;
    selected.value = null;
    mergeHighlights = state.mergeableWith(from).toSet();
  }

  void onTowerDragMove(Vector2 canvasPos) {
    final from = dragFrom;
    if (from == null) return;
    dragOverSell = sellZone.contains(canvasPos.toOffset());
    dragOver = dragOverSell ? null : cellAt(canvasPos);
    dragHint.value = _hintFor(from);
  }

  void onTowerDragEnd() {
    final from = dragFrom;
    if (from != null) {
      if (dragOverSell) {
        state.sell(from);
      } else if (dragOver != null) {
        state.drop(from, dragOver!);
      }
    }
    dragFrom = null;
    dragOver = null;
    dragOverSell = false;
    mergeHighlights = {};
    dragHint.value = null;
    _changed();
  }

  String? _hintFor(Cell from) {
    final moving = state.board[from];
    if (moving == null) return null;
    if (dragOverSell) {
      return '판매 +${(moving.purchaseCost * 0.8).floor()}G';
    }
    final to = dragOver;
    if (to == null) return '보드 밖: 취소';
    return switch (state.previewDrop(from, to)) {
      DropAction.move => '이동',
      DropAction.swap => '자리 바꿈',
      DropAction.none => null,
      DropAction.merge => () {
          final target = state.board[to]!;
          final names = MergeRules.possibleResults(moving, target)
              .map((id) => state.data.tower(id).name)
              .join(' 또는 ');
          return '합성: $names (${moving.tier.mergeResult!.label})';
        }(),
    };
  }

  // ---- 프레임 ----

  @override
  void update(double dt) {
    final events = state.update(dt);
    for (final e in events) {
      add(AttackEffect(e));
    }
    _syncMonsters();
    _syncTowers();

    fieldCount.value = state.field.fieldCount;
    wave.value = state.round;
    gold.value = state.gold;
    nextWaveSeconds.value = state.rounds.secondsLeftInRound.ceil();
    countdown.value = state.rounds.countdown;
    if (state.outcome != GameOutcome.playing && outcome.value == GameOutcome.playing) {
      outcome.value = state.outcome;
      pauseEngine();
    }
    super.update(dt);
  }

  void _syncMonsters() {
    for (final m in state.field.monsters) {
      if (_monsterViews.add(m.id)) add(MonsterComponent(m));
    }
    _monsterViews.retainWhere((id) => state.field.monsters.any((m) => m.id == id));
  }

  void _syncTowers() {
    final alive = <int>{};
    state.board.forEach((cell, tower) {
      alive.add(tower.id);
      final view = _towerViews[tower.id];
      if (view == null) {
        final v = TowerComponent(tower, cell);
        _towerViews[tower.id] = v;
        add(v);
        if (tower.tier.hasOptions) add(QualityPopup(tower, cell));
      } else {
        view.cell = cell;
      }
    });
    _towerViews.removeWhere((id, view) {
      if (alive.contains(id)) return false;
      view.removeFromParent();
      return true;
    });
    if (selected.value != null && !state.board.containsKey(selected.value)) {
      selected.value = null;
    }
  }
}

/// 보드 타일 하나. 길은 갈색, 건설 구역은 초록. 드래그 중에는 합성 가능 칸을 빛낸다.
class TileComponent extends PositionComponent with HasGameReference<BoardGame> {
  TileComponent(this.cell);

  final Cell cell;
  static final _pathPaint = Paint()..color = const Color(0xFF6D5A3F);
  static final _buildPaint = Paint()..color = const Color(0xFF2F4A3A);
  static final _mergeGlow = Paint()..color = const Color(0x88FFE082);
  static final _hover = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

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
    if (game.mergeHighlights.contains(cell)) canvas.drawRect(rect, _mergeGlow);
    if (game.dragOver == cell && game.layout.isBuildable(cell)) {
      canvas.drawRect(rect.deflate(2), _hover);
    }
  }
}

/// 보드 아래 판매 구역. 타워를 여기로 끌어다 놓으면 판매.
class SellZoneComponent extends PositionComponent with HasGameReference<BoardGame> {
  SellZoneComponent() : super(priority: 1);

  static final _idle = Paint()..color = const Color(0xFF3A2A2A);
  static final _active = Paint()..color = const Color(0xFF8E3B3B);
  static final _text = TextPaint(
    style: const TextStyle(color: Color(0xFFE0C0C0), fontSize: 16),
  );

  @override
  void render(Canvas canvas) {
    final z = game.sellZone;
    if (game.dragFrom == null) return; // 드래그할 때만 보인다
    final paint = game.dragOverSell ? _active : _idle;
    canvas.drawRRect(RRect.fromRectAndRadius(z, const Radius.circular(10)), paint);
    _text.render(canvas, '여기에 놓으면 판매 (80% 환급)', Vector2(z.center.dx, z.center.dy),
        anchor: Anchor.center);
  }
}

/// 타워 표시와 조작: 탭하면 정보 팝업, 끌면 이동/합성/자리 바꿈/판매.
class TowerComponent extends PositionComponent
    with HasGameReference<BoardGame>, TapCallbacks, DragCallbacks {
  TowerComponent(this.tower, this.cell) : super(anchor: Anchor.center, priority: 20);

  final Tower tower;
  Cell cell;
  bool _dragging = false;

  late final _fill = Paint()..color = tierColor(tower.tier);
  late final _border = Paint()
    ..color = qualityColor(tower.roll.grade(game.state.mode))
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _manaBg = Paint()..color = const Color(0x66000000);
  static final _mana = Paint()..color = const Color(0xFF64B5F6);
  static final _badge = Paint()..color = const Color(0xFFFFC107);
  static final _selected = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  TextPaint _label(double fontSize) => TextPaint(
        style: TextStyle(
          color: tower.tier == Tier.common ? Colors.black : Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      );

  @override
  void update(double dt) {
    _time += dt;
    size = Vector2.all(game.tileSize * 0.78);
    if (!_dragging) position = game.cellCenter(cell);
  }

  double _time = 0;
  late final QualityGrade _grade = tower.roll.grade(game.state.mode);
  static final _glow = Paint()
    ..color = const Color(0xFFFFD54F)
    ..style = PaintingStyle.stroke
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

  @override
  void render(Canvas canvas) {
    final r = RRect.fromRectAndRadius(size.toRect(), Radius.circular(size.x * 0.18));
    // S 등급은 금색으로 은은하게 빛난다 (옵션 있는 타워만)
    if (tower.tier.hasOptions && _grade == QualityGrade.s) {
      _glow.strokeWidth = 4 + 3 * sin(_time * 4).abs();
      canvas.drawRRect(r.inflate(3), _glow);
    }
    canvas.drawRRect(r, _fill);
    canvas.drawRRect(r, _border);
    final label = tower.tier.isRecipeOnly
        ? tower.def.name.characters.take(2).toString()
        : tower.def.name.characters.first;
    _label(size.x * (label.length > 1 ? 0.3 : 0.42)).render(canvas, label,
        Vector2(size.x / 2, size.y * 0.45), anchor: Anchor.center);

    // 마나 바
    if (tower.skill != null) {
      final st = game.state.battle.stateOf(tower);
      final ratio = st.mana.current / st.mana.maxMana;
      final bar = Rect.fromLTWH(size.x * 0.12, size.y * 0.8, size.x * 0.76, size.y * 0.08);
      canvas.drawRect(bar, _manaBg);
      canvas.drawRect(
          Rect.fromLTWH(bar.left, bar.top, bar.width * ratio, bar.height), _mana);
    }
    // 조합 가능 표시: 탭하면 팝업에 조합 버튼이 뜬다
    if (!_dragging && game.state.recipesFor(cell).isNotEmpty) {
      canvas.drawCircle(Offset(size.x * 0.9, size.y * 0.1), size.x * 0.14, _badge);
    }
    if (game.selected.value == cell) {
      canvas.drawRRect(r.inflate(4), _selected);
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    game.selected.value = game.selected.value == cell ? null : cell;
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _dragging = true;
    priority = 100;
    game.onTowerDragStart(cell);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    position = event.canvasEndPosition;
    game.onTowerDragMove(event.canvasEndPosition);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _dragging = false;
    priority = 20;
    game.onTowerDragEnd();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _dragging = false;
    priority = 20;
    game.onTowerDragEnd();
  }
}

/// 몬스터 표시. 위치는 logic 의 [Monster.distance] 를 [BoardLayout.positionAt] 으로 변환.
class MonsterComponent extends PositionComponent with HasGameReference<BoardGame> {
  MonsterComponent(this.monster) : super(anchor: Anchor.center, priority: 10);

  final Monster monster;
  static final _normal = Paint()..color = const Color(0xFFE05555);
  static final _fast = Paint()..color = const Color(0xFFF2B33D);
  static final _armored = Paint()..color = const Color(0xFF78909C);
  static final _boss = Paint()..color = const Color(0xFFAB47BC);
  static final _slowRing = Paint()
    ..color = const Color(0xFF81D4FA)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final _frozen = Paint()..color = const Color(0x8890CAF9);
  static final _hpBg = Paint()..color = const Color(0xAA000000);
  static final _hp = Paint()..color = const Color(0xFF66BB6A);

  @override
  void update(double dt) {
    if (!monster.isAlive) {
      removeFromParent();
      return;
    }
    position = game.toScreen(game.layout.positionAt(monster.distance));
    size = Vector2.all(game.tileSize * (monster.isBoss ? 0.7 : 0.4));
  }

  Paint get _body => switch (monster.kind) {
        MonsterKind.normal => _normal,
        MonsterKind.fast => _fast,
        MonsterKind.armored => _armored,
        MonsterKind.boss => _boss,
      };

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, size.x / 2, _body);
    if (monster.slow > 0) canvas.drawCircle(c, size.x / 2 + 2, _slowRing);
    if (monster.isStunned) canvas.drawCircle(c, size.x / 2, _frozen);
    final w = size.x * 1.1;
    final bar = Rect.fromLTWH((size.x - w) / 2, -6, w, 4);
    canvas.drawRect(bar, _hpBg);
    canvas.drawRect(
      Rect.fromLTWH(bar.left, bar.top, w * (monster.hp / monster.maxHp).clamp(0, 1), 4),
      _hp,
    );
  }
}

/// 공격 연출: 타워에서 대상까지 짧게 선을 긋는다. 스킬은 굵고 노랗게, 범위는 원,
/// 연쇄는 튄 경로, 스킬 이름은 위로 떠오른다.
class AttackEffect extends Component with HasGameReference<BoardGame> {
  AttackEffect(this.event) : super(priority: 30) {
    _life = event.isSkill ? 0.6 : 0.08;
    _total = _life;
  }

  final AttackEvent event;
  late double _life;
  late double _total;

  late final _paint = Paint()
    ..color = event.isSkill ? const Color(0xFFFFEB3B) : const Color(0xCCFFFFFF)
    ..strokeWidth = event.isSkill ? 4 : 1.5;
  static final _splash = Paint()..color = const Color(0x55FFAB40);
  static final _chain = Paint()
    ..color = const Color(0xFFFFF59D)
    ..strokeWidth = 2;
  static final _name = TextPaint(
    style: const TextStyle(
      color: Color(0xFFFFEB3B),
      fontSize: 14,
      fontWeight: FontWeight.bold,
      shadows: [Shadow(blurRadius: 3)],
    ),
  );

  @override
  void update(double dt) {
    _life -= dt;
    if (_life <= 0) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final from = game.cellCenter(event.from).toOffset();
    final to = game.toScreen(event.to).toOffset();
    final t = 1 - _life / _total; // 0 → 1
    if (!event.isSkill || t < 0.3) {
      if (event.chain.length > 1) {
        canvas.drawLine(from, game.toScreen(event.chain.first).toOffset(), _paint);
        for (var i = 1; i < event.chain.length; i++) {
          canvas.drawLine(game.toScreen(event.chain[i - 1]).toOffset(),
              game.toScreen(event.chain[i]).toOffset(), _chain);
        }
      } else {
        canvas.drawLine(from, to, _paint);
      }
      if (event.radius > 0) {
        canvas.drawCircle(to, game.tileSize * event.radius, _splash);
      }
    }
    if (event.skillName != null) {
      _name.render(
        canvas,
        event.skillName!,
        Vector2(from.dx, from.dy - game.tileSize * (0.5 + t * 0.5)),
        anchor: Anchor.center,
      );
    }
  }
}

/// 소환·합성·조합으로 새 타워가 생기면 품질 등급을 띄운다. S 는 크고 금색.
class QualityPopup extends Component with HasGameReference<BoardGame> {
  QualityPopup(this.tower, this.cell) : super(priority: 40);

  final Tower tower;
  final Cell cell;
  double _t = 0;
  static const _life = 0.9;

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final g = tower.roll.grade(game.state.mode);
    final big = g == QualityGrade.s;
    final p = TextPaint(
      style: TextStyle(
        color: qualityColor(g).withValues(alpha: 1 - _t / _life),
        fontSize: big ? 26 : 16,
        fontWeight: FontWeight.w900,
        shadows: const [Shadow(blurRadius: 4)],
      ),
    );
    final c = game.cellCenter(cell);
    p.render(canvas, big ? 'S!' : g.name.toUpperCase(),
        Vector2(c.x, c.y - game.tileSize * (0.45 + _t * 0.4)),
        anchor: Anchor.center);
  }
}

/// 장판 표시 (화염 장판, 눈보라).
class ZoneLayer extends Component with HasGameReference<BoardGame> {
  ZoneLayer() : super(priority: 5);

  static final _fire = Paint()..color = const Color(0x44FF7043);
  static final _ice = Paint()..color = const Color(0x4481D4FA);

  @override
  void render(Canvas canvas) {
    for (final z in game.state.battle.zones) {
      canvas.drawCircle(
        game.toScreen(z.center).toOffset(),
        game.tileSize * z.radius,
        z.utility == null ? _fire : _ice,
      );
    }
  }
}
