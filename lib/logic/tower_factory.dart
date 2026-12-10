import 'dart:math';

import '../data/game_data.dart';
import '../data/tower_def.dart';
import 'economy.dart';
import 'roll_mode.dart';
import 'tier.dart';
import 'tower.dart';

/// 타워 생성 담당: 소환, 합성, 조합 결과를 만든다.
///
/// 결과는 항상 수치·스킬을 새로 뽑는다(재료 수치를 물려받지 않음).
/// 난수는 주입받아 테스트에서 고정 시드로 검증할 수 있다.
class TowerFactory {
  TowerFactory({required this.data, required this.mode, Random? rng})
      : rng = rng ?? Random();

  final GameData data;
  final RollMode mode;
  final Random rng;
  int _nextId = 1;

  /// 굴림 + 스킬 추첨까지 해서 타워 하나를 만든다.
  Tower create(TowerDef def, Tier tier, {required int purchaseCost}) {
    if (!def.tiers.contains(tier)) {
      throw ArgumentError('${def.id} 에는 ${tier.name} 등급이 없음');
    }
    final hasOptions = tier.hasOptions;
    final String? skillId;
    if (!hasOptions || def.skillIds.isEmpty) {
      skillId = null;
    } else if (tier == Tier.hero) {
      skillId = def.skillIds.first; // 히어로는 고정 스킬
    } else {
      skillId = def.skillIds[rng.nextInt(def.skillIds.length)];
    }
    return Tower(
      id: _nextId++,
      def: def,
      tier: tier,
      roll: hasOptions ? StatRoll.roll(mode, rng) : StatRoll.fixed,
      skill: skillId == null ? null : data.skill(skillId),
      purchaseCost: purchaseCost,
    );
  }

  /// 소환: 등급 → 종류 → 수치 순으로 굴린다.
  Tower summon(int summonLevel) {
    final tier = Economy.rollSummonTier(summonLevel, rng);
    final pool = data.baseTowers;
    final def = pool[rng.nextInt(pool.length)];
    return create(def, tier, purchaseCost: Economy.summonCost);
  }
}
