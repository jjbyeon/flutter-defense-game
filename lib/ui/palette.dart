import 'package:material_ui/material_ui.dart';

import '../logic/roll_mode.dart';
import '../logic/tier.dart';

/// 등급 색 (기획서 표 기준).
Color tierColor(Tier tier) => switch (tier) {
      Tier.common => const Color(0xFF9E9E9E),
      Tier.uncommon => const Color(0xFF4CAF50),
      Tier.special => const Color(0xFF2F80ED),
      Tier.rare => const Color(0xFF9B51E0),
      Tier.legend => const Color(0xFFF2994A),
      Tier.hidden => const Color(0xFF111111),
      Tier.hero => const Color(0xFFEB3B3B),
    };

/// 품질 등급 테두리 색.
Color qualityColor(QualityGrade g) => switch (g) {
      QualityGrade.c => const Color(0xFF5A5A5A),
      QualityGrade.b => const Color(0xFFE0E0E0),
      QualityGrade.a => const Color(0xFF56CCF2),
      QualityGrade.s => const Color(0xFFFFD54F),
    };
