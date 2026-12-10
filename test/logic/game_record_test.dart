import 'package:flutter_defense_game/logic/game_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const lost20 = GameRecord(round: 20, victory: false, seconds: 400);
  const lost30 = GameRecord(round: 30, victory: false, seconds: 600);
  const win = GameRecord(round: 50, victory: true, seconds: 1000);
  const fastWin = GameRecord(round: 50, victory: true, seconds: 990);

  test('클리어 > 높은 라운드 > 짧은 클리어 시간', () {
    expect(lost20.isBetterThan(null), isTrue);
    expect(lost30.isBetterThan(lost20), isTrue);
    expect(lost20.isBetterThan(lost30), isFalse);
    expect(win.isBetterThan(lost30), isTrue);
    expect(fastWin.isBetterThan(win), isTrue);
    expect(win.isBetterThan(win), isFalse);
  });

  test('JSON 저장·복원', () {
    final back = GameRecord.fromJson(Map<String, dynamic>.from(win.toJson()));
    expect(back.round, 50);
    expect(back.victory, isTrue);
    expect(back.seconds, 1000);
  });
}
