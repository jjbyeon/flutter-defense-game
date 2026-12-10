import 'package:material_ui/material_ui.dart';

import '../logic/game_record.dart';
import '../logic/roll_mode.dart';
import '../storage/record_store.dart';

/// 결과 화면: 도달 라운드, 클리어 시간, 최고 기록 갱신 여부, 다시 하기.
///
/// 다시 하기를 누르면 true 를 돌려주며 닫힌다.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.mode, required this.record});

  final RollMode mode;
  final GameRecord record;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final Future<bool> _isBest = RecordStore.submit(widget.mode, widget.record);

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(r.victory ? '클리어!' : '패배', style: text.headlineLarge),
              const SizedBox(height: 16),
              Text('굴림 모드: ${widget.mode.label}'),
              Text('도달 라운드: ${r.round}'),
              Text('${r.victory ? '클리어 시간' : '플레이 시간'}: ${formatSeconds(r.seconds)}'),
              const SizedBox(height: 8),
              FutureBuilder<bool>(
                future: _isBest,
                builder: (_, snap) => snap.data == true
                    ? Text('최고 기록 갱신!', style: text.titleMedium?.copyWith(color: Colors.amber))
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('다시 하기'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('타이틀로'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String formatSeconds(double s) {
  final m = s ~/ 60;
  final sec = (s % 60).floor();
  return '$m분 ${sec.toString().padLeft(2, '0')}초';
}
