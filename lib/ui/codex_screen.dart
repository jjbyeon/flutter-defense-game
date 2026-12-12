import 'package:material_ui/material_ui.dart';

import '../data/game_data.dart';
import '../data/recipe.dart';
import '../data/tower_def.dart';
import '../logic/tier.dart';
import 'palette.dart';

/// 도감: 모든 타워와 조합식을 처음부터 공개한다.
class CodexScreen extends StatelessWidget {
  const CodexScreen({super.key, required this.data});

  final GameData data;

  @override
  Widget build(BuildContext context) {
    final sections = [
      ('기본 타워 (흔함~희귀함)', data.baseTowers),
      for (final tier in [Tier.legend, Tier.hidden, Tier.hero])
        (
          '${tier.label} (조합)',
          [for (final d in data.towers.values) if (d.tiers.length == 1 && d.tiers.single == tier) d],
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('도감')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final (title, towers) in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final d in towers) _TowerCard(data: data, def: d),
          ],
        ],
      ),
    );
  }
}

class _TowerCard extends StatelessWidget {
  const _TowerCard({required this.data, required this.def});

  final GameData data;
  final TowerDef def;

  Recipe? get _recipe {
    for (final r in data.recipes) {
      if (r.resultTowerId == def.id) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tier = def.tiers.length == 1 ? def.tiers.single : Tier.common;
    final recipe = _recipe;
    final small = Theme.of(context).textTheme.bodySmall;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(width: 12, height: 12, color: tierColor(tier)),
              const SizedBox(width: 8),
              Text(def.name, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(width: 8),
              Text('${def.attackType.label} · 공격력 ${(def.attackMultiplier * 100).round()}%'
                  ' · 공속 ${def.baseAttackSpeed} · 사거리 ${def.range}', style: small),
            ]),
            if (def.look.isNotEmpty) Text(def.look, style: small),
            if (recipe != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('조합: ${recipe.ingredients.map((i) => '${i.tier.label} ${data.tower(i.towerId).name}').join(' + ')}'),
              ),
            const SizedBox(height: 4),
            Text(tier == Tier.hero ? '고정 스킬' : '스킬 후보 (랜덤 1개)', style: small),
            for (final id in def.skillIds)
              Text('· ${data.skill(id).name}: ${data.skill(id).description}', style: small),
          ],
        ),
      ),
    );
  }
}
