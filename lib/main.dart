import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'ui/title_screen.dart';

void main() {
  runApp(const ProviderScope(child: RandomDefenseApp()));
}

class RandomDefenseApp extends StatelessWidget {
  const RandomDefenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '랜덤 디펜스',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: const TitleScreen(),
    );
  }
}
