import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// logic·data 계층은 Flutter·Flame 을 몰라야 한다 (엔진 없이 테스트 가능하도록).
void main() {
  test('lib/logic, lib/data 는 flutter·flame 을 import 하지 않는다', () {
    final files = [
      ...Directory('lib/logic').listSync(recursive: true),
      ...Directory('lib/data').listSync(recursive: true),
    ].whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final f in files) {
      final src = f.readAsStringSync();
      expect(src, isNot(contains("package:flutter")), reason: f.path);
      expect(src, isNot(contains("package:flame")), reason: f.path);
      expect(src, isNot(contains("package:material_ui")), reason: f.path);
    }
  });
}
