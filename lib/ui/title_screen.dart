import 'package:material_ui/material_ui.dart';

import '../logic/game_record.dart';
import '../logic/roll_mode.dart';
import '../storage/record_store.dart';
import 'battle_screen.dart';
import 'result_screen.dart';

/// 타이틀: 굴림 모드 선택, 모드별 최고 기록.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  late Future<List<GameRecord?>> _bests = _load();

  Future<List<GameRecord?>> _load() =>
      Future.wait([for (final m in RollMode.values) RecordStore.best(m)]);

  String _bestText(GameRecord? r) {
    if (r == null) return '기록 없음';
    return r.victory ? '클리어 ${formatSeconds(r.seconds)}' : '최고 ${r.round}라운드';
  }

  /// 전투 → 결과 → (다시 하기면) 전투 ... 를 이어서 돌린다.
  Future<void> _start(RollMode mode) async {
    final nav = Navigator.of(context);
    while (mounted) {
      final record = await nav.push<GameRecord>(
        MaterialPageRoute(builder: (_) => BattleScreen(mode: mode)),
      );
      if (record == null) break; // 뒤로 가기로 나옴
      final retry = await nav.push<bool>(
        MaterialPageRoute(builder: (_) => ResultScreen(mode: mode, record: record)),
      );
      if (retry != true) break;
    }
    if (mounted) setState(() => _bests = _load()); // 최고 기록 새로고침
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: FutureBuilder<List<GameRecord?>>(
            future: _bests,
            builder: (context, snap) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('랜덤 디펜스', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 32),
                for (final mode in RollMode.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(children: [
                      FilledButton(
                        onPressed: () => _start(mode),
                        child: Text(
                          '${mode.label}  ${(mode.min * 100).round()}~${(mode.max * 100).round()}%',
                        ),
                      ),
                      Text(
                        snap.hasData ? _bestText(snap.data![mode.index]) : '',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
