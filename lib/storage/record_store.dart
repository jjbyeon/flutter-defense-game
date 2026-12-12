import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/game_record.dart';
import '../logic/roll_mode.dart';

/// 굴림 모드별 최고 기록 저장 (shared_preferences, iOS·Android 공통).
class RecordStore {
  static String _key(RollMode mode) => 'best_record_${mode.name}';

  static Future<GameRecord?> best(RollMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(mode));
    if (raw == null) return null;
    return GameRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// 최고 기록보다 좋으면 저장하고 true.
  static Future<bool> submit(RollMode mode, GameRecord record) async {
    final current = await best(mode);
    if (!record.isBetterThan(current)) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(mode), jsonEncode(record.toJson()));
    return true;
  }
}
