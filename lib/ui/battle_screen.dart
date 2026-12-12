import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/game_data.dart';
import '../data/round_config.dart';
import '../game/board_game.dart';
import '../logic/board.dart';
import '../logic/economy.dart';
import '../logic/game_record.dart';
import '../logic/game_state.dart';
import '../logic/roll_mode.dart';
import '../logic/round_runner.dart';
import '../logic/tier.dart';
import '../logic/upgrades.dart';
import '../logic/utility.dart';
import 'codex_screen.dart';
import 'palette.dart';

/// 밸런스 JSON 은 한 번만 읽는다.
final Future<GameData> _gameData = rootBundle
    .loadString('assets/data/towers.json')
    .then(GameData.fromJsonString);
final Future<RoundConfig> _roundConfig = rootBundle
    .loadString('assets/data/rounds.json')
    .then(RoundConfig.fromJsonString);

/// 전투 화면: Flame 보드 위에 Flutter 오버레이(상단 정보, 하단 버튼, 타워 정보 팝업)를 얹는다.
class BattleScreen extends StatelessWidget {
  const BattleScreen({super.key, required this.mode});

  final RollMode mode;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(GameData, RoundConfig)>(
      future: Future.wait([_gameData, _roundConfig])
          .then((r) => (r[0] as GameData, r[1] as RoundConfig)),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final (data, config) = snap.data!;
        return _Battle(
          game: BoardGame(GameState(data: data, mode: mode, config: config)),
        );
      },
    );
  }
}

class _Battle extends StatefulWidget {
  const _Battle({required this.game});

  final BoardGame game;

  @override
  State<_Battle> createState() => _BattleState();
}

class _BattleState extends State<_Battle> {
  BoardGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    game.outcome.addListener(_onOutcome);
  }

  @override
  void dispose() {
    game.outcome.removeListener(_onOutcome);
    super.dispose();
  }

  /// 판이 끝나면 결과 화면으로.
  void _onOutcome() {
    final r = game.state.rounds;
    if (!r.isOver) return;
    final record = GameRecord(
      round: r.round,
      victory: r.outcome == GameOutcome.victory,
      seconds: r.totalElapsed,
    );
    Navigator.of(context).pop(record); // 타이틀이 결과 화면을 띄운다
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('굴림 모드: ${game.state.mode.label}'),
        actions: [
          IconButton(
            tooltip: '도감',
            icon: const Icon(Icons.menu_book),
            onPressed: () async {
              game.pauseEngine();
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => CodexScreen(data: game.state.data),
              ));
              if (!game.state.rounds.isOver) game.resumeEngine();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(game: game),
            _CountdownBanner(game: game),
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
    final r = game.state.rounds;
    final limit = game.state.config.fieldLimit;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: _Listen(
        [game.wave, game.nextWaveSeconds, game.fieldCount],
        (context) {
          final next = r.nextArmorType;
          final over = game.fieldCount.value >= limit;
          return Column(children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('라운드 ${r.round}/${game.state.config.maxRound}'
                    '${r.rules.isBossRound(r.round) ? ' 보스' : ''}'),
                Text('남은 ${game.nextWaveSeconds.value}초'),
                Text(
                  '몬스터 ${game.fieldCount.value}/$limit',
                  style: TextStyle(color: over ? Colors.redAccent : null),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('아머 ${r.armorTypeOf(r.round).label}'
                    '${next == null ? '' : ' · 다음 ${next.label}'}',
                    style: Theme.of(context).textTheme.bodySmall),
                Text('카운트 초기화까지 ${r.roundsUntilReset}라운드',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ]);
        },
      ),
    );
  }
}

/// 몬스터가 한도를 넘으면 뜨는 패배 카운트다운 경고.
class _CountdownBanner extends StatelessWidget {
  const _CountdownBanner({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.countdown,
      builder: (context, left, _) => left == null
          ? const SizedBox.shrink()
          : Container(
              width: double.infinity,
              color: Colors.red.shade800,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                '패배까지 ${left.ceil()}초! 몬스터를 ${game.state.config.fieldLimit} 아래로 줄이세요',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
          final compact = OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12));
          return Row(
            children: [
              Expanded(
                child: Text('💰 ${s.gold}',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                style: compact,
                onPressed: () => _showUpgrades(context, game),
                child: const Text('강화'),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                style: compact,
                onPressed: upCost != null && s.gold >= upCost
                    ? game.upgradeSummonLevel
                    : null,
                child: Text(upCost == null
                    ? '소환 Lv${s.summonLevel}'
                    : '소환 Lv${s.summonLevel + 1} ${upCost}G'),
              ),
              const SizedBox(width: 6),
              FilledButton(
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14)),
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

/// 등급 공통 강화 창. 게임은 계속 흐른다.
void _showUpgrades(BuildContext context, BoardGame game) {
  showModalBottomSheet<void>(
    context: context,
    builder: (context) => _Listen(
      [game.gold, game.revision],
      (context) {
        final s = game.state;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('등급 공통 강화  ·  💰 ${s.gold}',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('레벨마다 해당 등급 타워의 공격력(과 유틸) +${(Upgrades.bonusPerLevel * 100).round()}%',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                for (final g in UpgradeGroup.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          '${g.label} (${g.tiers.map((t) => t.label).join('·')})\n'
                          'Lv${s.upgrades.level(g)}  +${(s.upgrades.level(g) * Upgrades.bonusPerLevel * 100).round()}%',
                        ),
                      ),
                      FilledButton(
                        onPressed: s.upgrades.cost(g) != null && s.gold >= s.upgrades.cost(g)!
                            ? () => game.buyUpgrade(g)
                            : null,
                        child: Text(s.upgrades.cost(g) == null ? '최대' : '${s.upgrades.cost(g)}G'),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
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
      final bonus = game.state.upgradeBonusOf(tower);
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
                Text('공격력 ${tower.finalAttack(upgradeBonus: bonus).toStringAsFixed(1)}'
                    ' (굴림 ${pct(tower.roll.attack)}${bonus > 0 ? ', 강화 +${pct(bonus)}' : ''})'),
                Text('공격 간격 ${tower.attackInterval.toStringAsFixed(2)}초 (굴림 ${pct(tower.roll.speed)})'),
                if (tower.skill != null)
                  Text('스킬: ${tower.skill!.name} · ${tower.skill!.description} (마나 ${tower.def.maxMana})'),
                if (util != null && tower.tier.hasOptions)
                  Text('${util.label}: ${pct(utilityEffect(util, attackRatio: tower.attackRatio(upgradeBonus: bonus), capBonus: tower.def.utilityCapBonus))}'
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
