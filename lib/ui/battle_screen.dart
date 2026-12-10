import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/game_data.dart';
import '../game/board_game.dart';
import '../logic/board.dart';
import '../logic/economy.dart';
import '../logic/game_state.dart';
import '../logic/roll_mode.dart';
import '../logic/tier.dart';
import '../logic/utility.dart';
import 'palette.dart';

/// 밸런스 JSON 은 한 번만 읽는다.
final Future<GameData> _gameData = rootBundle
    .loadString('assets/data/towers.json')
    .then(GameData.fromJsonString);

/// 전투 화면: Flame 보드 위에 Flutter 오버레이(상단 정보, 하단 버튼, 타워 정보 팝업)를 얹는다.
class BattleScreen extends StatelessWidget {
  const BattleScreen({super.key, required this.mode});

  final RollMode mode;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GameData>(
      future: _gameData,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return _Battle(game: BoardGame(GameState(data: snap.data!, mode: mode)));
      },
    );
  }
}

class _Battle extends StatelessWidget {
  const _Battle({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('굴림 모드: ${game.state.mode.label}')),
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(game: game),
            Expanded(
              child: Stack(
                children: [
                  GameWidget(game: game),
                  _DragHint(game: game),
                  _TowerPopup(game: game),
                ],
              ),
            ),
            _BottomBar(game: game),
          ],
        ),
      ),
    );
  }
}

/// 여러 ValueNotifier 를 한 번에 구독하는 도우미.
class _Listen extends StatelessWidget {
  const _Listen(this.listenables, this.builder);

  final List<Listenable> listenables;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(listenables),
        builder: (context, _) => builder(context),
      );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: _Listen(
        [game.wave, game.nextWaveSeconds, game.fieldCount],
        (_) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('웨이브 ${game.wave.value}'),
            Text('다음 웨이브 ${game.nextWaveSeconds.value}초'),
            Text('필드 몬스터 ${game.fieldCount.value}'),
          ],
        ),
      ),
    );
  }
}

class _DragHint extends StatelessWidget {
  const _DragHint({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.dragHint,
      builder: (context, hint, _) => hint == null
          ? const SizedBox.shrink()
          : Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(hint, style: const TextStyle(color: Colors.white)),
              ),
            ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: _Listen(
        [game.gold, game.revision],
        (context) {
          final s = game.state;
          final upCost = s.summonLevelUpgradeCost;
          return Row(
            children: [
              Text('💰 ${s.gold}', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              OutlinedButton(
                onPressed: upCost != null && s.gold >= upCost
                    ? game.upgradeSummonLevel
                    : null,
                child: Text(upCost == null
                    ? '소환 Lv${s.summonLevel} (최대)'
                    : '소환 Lv${s.summonLevel}→${s.summonLevel + 1} ${upCost}G'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: s.gold >= Economy.summonCost && s.emptyCells.isNotEmpty
                    ? () => game.summon()
                    : null,
                child: Text('소환 ${Economy.summonCost}G'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 타워를 탭하면 뜨는 정보 팝업: 굴림 %, 스킬, 유틸, 판매, 조합 버튼.
class _TowerPopup extends StatelessWidget {
  const _TowerPopup({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    return _Listen([game.selected, game.revision], (context) {
      final Cell? cell = game.selected.value;
      final tower = cell == null ? null : game.state.board[cell];
      if (cell == null || tower == null) return const SizedBox.shrink();

      final mode = game.state.mode;
      String pct(double v) => '${(v * 100).round()}%';
      final util = tower.def.utility;
      final recipes = game.state.recipesFor(cell);
      final refund = Economy.sellRefund(tower.purchaseCost);

      return Align(
        alignment: Alignment.bottomCenter,
        child: Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: tierColor(tower.tier),
                      border: Border.all(color: qualityColor(tower.roll.grade(mode)), width: 2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${tower.tier.label} ${tower.def.name}',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(width: 8),
                  Text('품질 ${tower.roll.grade(mode).name.toUpperCase()} · ${tower.def.attackType.label}'),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => game.selected.value = null,
                  ),
                ]),
                Text('공격력 ${tower.finalAttack().toStringAsFixed(1)} (굴림 ${pct(tower.roll.attack)})'),
                Text('공격 간격 ${tower.attackInterval.toStringAsFixed(2)}초 (굴림 ${pct(tower.roll.speed)})'),
                if (tower.skill != null)
                  Text('스킬: ${tower.skill!.name} · ${tower.skill!.description} (마나 ${tower.def.maxMana})'),
                if (util != null && tower.tier.hasOptions)
                  Text('${util.label}: ${pct(utilityEffect(util, attackRatio: tower.attackRatio()))}'
                      ' (${util.duration}초)'),
                if (tower.tier == Tier.common) const Text('흔함은 옵션 없음 (평타만)'),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton(
                    onPressed: game.sellSelected,
                    child: Text('판매 +${refund}G'),
                  ),
                  for (var i = 0; i < recipes.length; i++)
                    FilledButton(
                      onPressed: () => game.combineAt(cell, i),
                      child: Text('${game.state.data.tower(recipes[i].resultTowerId).name} 조합'),
                    ),
                ]),
              ],
            ),
          ),
        ),
      );
    });
  }
}
