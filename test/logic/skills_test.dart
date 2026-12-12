import 'dart:math';

import 'package:flutter_defense_game/data/tower_def.dart';
import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_data.dart';

void main() {
  final data = loadTestData();
  late Field field;
  late Battle battle;
  var nextId = 1;

  setUp(() {
    field = Field();
    battle = Battle(field: field, rng: Random(1));
  });

  /// 굴림 100%, 지정한 스킬을 단 타워.
  Tower tower(String id, Tier tier, [String? skillId]) => Tower(
        id: nextId++,
        def: data.tower(id),
        tier: tier,
        roll: StatRoll.fixed,
        purchaseCost: 0,
        skill: skillId == null ? null : data.skill(skillId),
      );

  /// 마나를 채워서 다음 공격이 스킬이 되게 한다.
  void charge(Tower t) {
    final mana = battle.stateOf(t).mana;
    while (!mana.isFull) {
      mana.onAttackTurn();
    }
  }

  /// 몬스터를 길 위 [d] 위치에 내보낸다. 방어력 0, 영체(관통 100%).
  Monster mob(double d, {double hp = 1e9, MonsterKind kind = MonsterKind.normal}) =>
      field.spawn(maxHp: hp, armorType: ArmorType.spirit, kind: kind)..distance = d;

  const corner = (x: 1, y: 1); // 입구 옆
  const center = (x: 3, y: 3);

  group('데이터: 캐릭터 설계 초안', () {
    test('전설 3, 히든 2, 히어로 3', () {
      List<String> ids(Tier t) =>
          [for (final d in data.towers.values) if (d.tiers.contains(t) && d.tiers.length == 1) d.id];
      expect(ids(Tier.legend), unorderedEquals(['marksman', 'archmage', 'siege_cannon']));
      expect(ids(Tier.hidden), unorderedEquals(['ice_dragon', 'chronomancer']));
      expect(ids(Tier.hero), unorderedEquals(['sword_saint', 'great_sage', 'frost_flame_lord']));
    });

    test('전설·히든은 스킬 후보 3개, 히어로는 고정 스킬 1개', () {
      for (final d in data.towers.values.where((d) => d.tiers.length == 1)) {
        expect(d.skillIds.length, d.tiers.single == Tier.hero ? 1 : 3, reason: d.id);
      }
    });

    test('카오스는 시간술사와 검성에만', () {
      final chaos = [for (final d in data.towers.values) if (d.attackType == AttackType.chaos) d.id];
      expect(chaos, unorderedEquals(['chronomancer', 'sword_saint']));
    });

    test('조합식 규칙: 전설 = 희귀함 3, 히든 = 희귀함 2 + 특별함 1, 히어로 = 전설/히든 1 + 하위 2', () {
      for (final r in data.recipes) {
        final tier = data.tower(r.resultTowerId).tiers.single;
        final tiers = r.ingredients.map((i) => i.tier).toList();
        switch (tier) {
          case Tier.legend:
            expect(tiers, [Tier.rare, Tier.rare, Tier.rare], reason: r.id);
          case Tier.hidden:
            expect(tiers.where((t) => t == Tier.rare), hasLength(2), reason: r.id);
            expect(tiers.where((t) => t == Tier.special), hasLength(1), reason: r.id);
          case Tier.hero:
            expect(tiers.where((t) => t == Tier.legend || t == Tier.hidden), hasLength(1),
                reason: r.id);
            expect(tiers, hasLength(3), reason: r.id);
          default:
            fail('조합 결과 등급이 이상함: ${r.id}');
        }
      }
      expect(data.recipes, hasLength(8));
    });

    test('기본 6종 공격력 계수·사거리가 기획서 표와 같다', () {
      final t = {for (final d in data.baseTowers) d.id: (d.attackMultiplier, d.range)};
      expect(t, {
        'archer': (1.0, 3.0),
        'mage': (0.7, 3.0),
        'ice': (0.6, 3.0),
        'breaker': (0.7, 2.0),
        'lightning': (0.6, 3.0),
        'cannon': (2.2, 4.0),
      });
    });
  });

  group('평타', () {
    test('사거리는 타워마다: 파괴자 2칸, 대포 4칸', () {
      final m = mob(12); // 오른쪽 아래 모서리 (6.5, 6.5)
      const near = (x: 4, y: 4); // 중심 (4.5,4.5) → 거리 약 2.83
      expect(battle.update(0.01, {near: tower('breaker', Tier.common)}).events, isEmpty);
      expect(battle.update(0.01, {near: tower('cannon', Tier.common)}).events, hasLength(1));
      expect(m.hp, lessThan(1e9));
    });

    test('번개술사 평타는 가까운 3마리 연쇄', () {
      final ms = [for (var i = 0; i < 5; i++) mob(0.5 + i * 0.5)];
      battle.update(0.01, {corner: tower('lightning', Tier.common)});
      expect(ms.where((m) => m.hp < 1e9), hasLength(3));
    });

    test('빙룡 평타는 범위 둔화, 상한 +10%', () {
      final a = mob(1.0), b = mob(1.6);
      final dragon = Tower(
        id: nextId++,
        def: data.tower('ice_dragon'),
        tier: Tier.hidden,
        roll: const StatRoll(attack: 10, speed: 1), // 아주 강하게 굴려 상한 확인
        purchaseCost: 0,
      );
      battle.update(0.01, {corner: dragon});
      expect(a.slow, closeTo(0.70, 1e-9)); // 60% + 10%
      expect(b.slow, closeTo(0.70, 1e-9));
    });
  });

  group('스킬', () {
    test('3발 연사: 같은 대상에게 250% × 3', () {
      final m = mob(1);
      final t = tower('archer', Tier.uncommon, 'archer_triple_shot');
      charge(t);
      battle.update(0.01, {corner: t});
      expect(1e9 - m.hp, closeTo(20 * 2.5 * 3, 1e-6));
    });

    test('관통 화살: 대상이 있는 길 한 변 전체', () {
      final same = [mob(1), mob(3), mob(5)]; // 위쪽 변
      final other = mob(7); // 오른쪽 변
      final t = tower('archer', Tier.uncommon, 'archer_pierce_arrow');
      charge(t);
      battle.update(0.01, {corner: t});
      expect(same.every((m) => m.hp < 1e9), isTrue);
      expect(other.hp, 1e9);
    });

    test('유성: 반경 1.5칸', () {
      final inside = mob(2.4), outside = mob(4.5);
      final t = tower('mage', Tier.uncommon, 'mage_meteor');
      charge(t);
      mob(1.0); // 타겟 (가장 멀리 간 몹이 타겟이므로 inside 가 타겟)
      battle.update(0.01, {corner: t});
      expect(inside.hp, lessThan(1e9));
      expect(outside.hp, 1e9);
    });

    test('화염 장판: 3초 동안 초당 120%', () {
      final m = mob(1)..slow = 0.95;
      final t = tower('mage', Tier.uncommon, 'mage_fire_field');
      charge(t);
      battle.update(0.01, {corner: t}); // 시전 (피해 계수 0)
      final afterCast = m.hp;
      expect(afterCast, 1e9);
      for (var i = 0; i < 400; i++) {
        battle.update(0.01, const {}); // 타워 없이 장판만
      }
      expect(1e9 - m.hp, closeTo(14 * 1.2 * 3 * 1.2, 0.5)); // 마법 vs 영체 120%
      expect(battle.zones, isEmpty);
    });

    test('빙결은 몹을 멈추고 보스는 면역', () {
      final boss = mob(1.2, kind: MonsterKind.boss);
      final normal = mob(1.0);
      final t = tower('ice', Tier.uncommon, 'ice_freeze');
      charge(t);
      battle.update(0.01, {corner: t}); // 타겟은 보스 (더 멀리 감)
      expect(boss.isStunned, isFalse);
      final t2 = tower('ice', Tier.uncommon, 'ice_freeze');
      boss.distance = 0.2;
      charge(t2);
      battle.update(0.01, {corner: t2});
      expect(normal.isStunned, isTrue);
    });

    test('받는 피해 증가: 이후 피해가 늘어난다', () {
      final m = mob(1);
      final t = tower('breaker', Tier.uncommon, 'breaker_vulnerable');
      charge(t);
      battle.update(0.01, {corner: t});
      expect(m.effects.strength(UtilityKind.vulnerable), closeTo(0.15, 1e-9));
    });

    test('체력 비례 피해: 최대 체력 5% 추가', () {
      final m = mob(1, hp: 10000);
      final t = tower('cannon', Tier.uncommon, 'cannon_percent_hp');
      charge(t);
      battle.update(0.01, {corner: t});
      expect(10000 - m.hp, closeTo((20 * 2.2 + 10000 * 0.05) * 0.8, 1e-6)); // 공성 vs 영체 80%
    });

    test('보스 추가 피해: 보스에게 3배', () {
      final boss = mob(1, kind: MonsterKind.boss);
      final t = tower('cannon', Tier.uncommon, 'cannon_boss_bonus');
      charge(t);
      battle.update(0.01, {corner: t});
      expect(1e9 - boss.hp, closeTo(44 * 3.0 * 3 * 0.8, 1e-4));
    });

    test('철갑탄: 방어력 무시', () {
      final m = field.spawn(maxHp: 1e9, armor: 100, armorType: ArmorType.heavy)..distance = 1;
      final t = tower('siege_cannon', Tier.legend, 'siege_ap_shell');
      charge(t);
      battle.update(0.01, {center: t});
      // 공성 vs 중갑 120%, 방어력 무시
      expect(1e9 - m.hp, closeTo(800 * 8 * 1.2, 1e-3));
    });

    test('연쇄 번개: 5마리', () {
      final ms = [for (var i = 0; i < 8; i++) mob(0.5 + i * 0.4)];
      final t = tower('lightning', Tier.uncommon, 'lightning_chain');
      charge(t);
      battle.update(0.01, {corner: t});
      expect(ms.where((m) => m.hp < 1e9), hasLength(5));
    });

    test('되감기: 몹을 길 뒤로 3칸 민다', () {
      final m = mob(5);
      final t = tower('chronomancer', Tier.hidden, 'chrono_rewind');
      charge(t);
      battle.update(0.01, {(x: 4, y: 1): t});
      expect(m.distance, closeTo(2, 1e-9));
    });

    test('가속: 주변 타워 공속 +30%', () {
      mob(1, hp: 1e12).slow = 0.95;
      final chrono = tower('chronomancer', Tier.hidden, 'chrono_haste');
      final archer = tower('archer', Tier.common);
      charge(chrono);
      final board = {(x: 2, y: 2): chrono, (x: 2, y: 1): archer};
      battle.update(0.01, board);
      expect(battle.stateOf(archer).haste, 0.3);
      var shots = 0;
      for (var i = 0; i < 400; i++) {
        shots += battle
            .update(0.01, {(x: 2, y: 1): archer})
            .events
            .length;
      }
      // 4초 동안 0.8초 간격이면 5발, 가속 1.3배면 6~7발
      expect(shots, inInclusiveRange(6, 7));
    });

    test('대격변: 필드 전체 400% + 둔화', () {
      final ms = [mob(1), mob(9), mob(15), mob(21)];
      final t = tower('great_sage', Tier.hero, 'hero_great_sage');
      charge(t);
      battle.update(0.01, {center: t});
      for (final m in ms) {
        expect(1e9 - m.hp, closeTo(480 * 4 * 1.2, 1e-3)); // 마법 vs 영체
        expect(m.slow, greaterThan(0));
      }
    });

    test('절대영도: 필드 전체 빙결 + 방깎, 피해 없음', () {
      final ms = [mob(3), mob(15)]; // 사거리 3.5 안: (3.5,0.5), (3.5,6.5)
      final t = tower('frost_flame_lord', Tier.hero, 'hero_frost_flame');
      charge(t);
      battle.update(0.01, {center: t});
      for (final m in ms) {
        expect(m.isStunned, isTrue);
        expect(m.effects.strength(UtilityKind.armorBreak), greaterThan(0));
        expect(m.hp, 1e9);
      }
    });

    test('일섬: 길 한 변 전체 800%', () {
      final same = [mob(2.5), mob(4.0)]; // 위쪽 변, 사거리 안
      final t = tower('sword_saint', Tier.hero, 'hero_sword_saint');
      charge(t);
      battle.update(0.01, {center: t});
      for (final m in same) {
        expect(1e9 - m.hp, closeTo(600 * 8, 1e-3)); // 카오스 100%
      }
    });

    test('모든 스킬이 오류 없이 발동된다', () {
      for (final d in data.towers.values) {
        for (final sid in d.skillIds) {
          field.monsters.clear();
          for (var i = 0; i < 6; i++) {
            mob(0.2 + i * 0.5, hp: 1e6);
          }
          mob(0.1, hp: 1e6, kind: MonsterKind.boss);
          final t = tower(d.id, d.tiers.last, sid);
          charge(t);
          final ev = battle.update(0.01, {corner: t}).events;
          expect(ev.single.isSkill, isTrue, reason: sid);
          expect(ev.single.skillName, data.skill(sid).name);
        }
      }
    });
  });

  test('SkillTarget 기본값과 파싱', () {
    final s = SkillDef.fromJson({'id': 'x', 'name': 'x'});
    expect(s.target, SkillTarget.single);
    expect(s.coefficient, 1.0);
    expect(s.hits, 1);
  });
}
