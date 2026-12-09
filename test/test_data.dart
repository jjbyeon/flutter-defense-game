import 'dart:io';

import 'package:flutter_defense_game/data/game_data.dart';

/// 실제 밸런스 JSON 을 그대로 읽어 테스트에 쓴다.
GameData loadTestData() =>
    GameData.fromJsonString(File('assets/data/towers.json').readAsStringSync());
