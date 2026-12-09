import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../game/board_game.dart';
import '../logic/roll_mode.dart';

/// 타이틀: 굴림 모드 선택 후 시작. (임시 화면, 최고 기록·설정은 이후 단계)
class TitleScreen extends StatelessWidget {
  const TitleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('랜덤 디펜스', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 32),
              for (final mode in RollMode.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => BattleScreen(mode: mode)),
                    ),
                    child: Text(
                      '${mode.label}  ${(mode.min * 100).round()}~${(mode.max * 100).round()}%',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 전투 화면 자리. Flame 보드 위에 Flutter 오버레이를 얹는 구조.
class BattleScreen extends StatelessWidget {
  const BattleScreen({super.key, required this.mode});

  final RollMode mode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('굴림 모드: ${mode.label}')),
      body: GameWidget(game: BoardGame()),
    );
  }
}
