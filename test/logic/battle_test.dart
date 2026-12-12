import 'dart:math';

import 'package:flutter_defense_game/logic/logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_data.dart';

void main() {
  final data = loadTestData();
  late Field field;
  late Battle battle;
  late TowerFactory factory;

  setUp(() {
    field = Field();
    battle = Battle(field: field, rng: Random(1));
    factory = TowerFactory(data: data, mode: RollMode.stable, rng: Random(1));
  });

  Tower fixed(String id, Tier tier) => Tower(
        id: Random().nextInt(1 << 30),
        def: data.tower(id),
        tier: tier,
        roll: StatRoll.fixed,
        purchaseCost: 0,
        skill: tier.hasOptions ? data.skill(data.tower(id).skillIds.first) : null,
      );

  const corner = (x: 1, y: 1); // 입구 옆 칸

  test('사거리 안 몬스터를 공격, 타입 배율 반영 (관통 vs 경갑 120%)', () {
    final m = field.spawn(maxHp: 1000, armorType: ArmorType.light);
    final archer = fixed('archer', Tier.common);
    final r = battle.update(0.01, {corner: archer});
    expect(r.events, hasLength(1));
    expect(m.hp, closeTo(1000 - 10 * 1.2, 1e-9));
  });

  test('사거리 밖이면 공격하지 않음', () {
    final m = field.spawn(maxHp: 1000)..distance = 12; // 오른쪽 아래 모서리
    final r = battle.update(0.01, {corner: fixed('archer', Tier.common)});
    expect(r.events, isEmpty);
    expect(m.hp, 1000);
  });

  test('공격 간격대로 쏜다: 궁수 0.8초 → 8초에 10번', () {
    field.spawn(maxHp: 1e9, armorType: ArmorType.spirit, kind: MonsterKind.normal);
    field.monsters.first.slow = 0.95; // 거의 멈춰 있게
    final archer = fixed('archer', Tier.common);
    var shots = 0;
    for (var i = 0; i < 800; i++) {
      shots += battle.update(0.01, {corner: archer}).events.length;
    }
    expect(shots, inInclusiveRange(10, 11));
  });

  test('흔함은 스킬·유틸 없음: 얼음술사 흔함은 둔화를 걸지 않는다', () {
    final m = field.spawn(maxHp: 1e9);
    battle.update(0.01, {corner: fixed('ice', Tier.common)});
    expect(m.slow, 0);
  });

  test('안흔함 얼음술사는 둔화 20% (비율 1.0), 보스는 절반', () {
    final m = field.spawn(maxHp: 1e9);
    final boss = field.spawn(maxHp: 1e9, kind: MonsterKind.boss)..distance = 0.1;
    final ice = fixed('ice', Tier.uncommon);
    battle.update(0.01, {corner: ice});
    // 타겟은 하나: 더 멀리 간 보스
    expect(boss.slow, closeTo(0.10, 1e-9));
    expect(m.slow, 0);
  });

  test('범위 공격은 주변 적 모두에게', () {
    final a = field.spawn(maxHp: 1000)..distance = 1.0;
    final b = field.spawn(maxHp: 1000)..distance = 1.5;
    final far = field.spawn(maxHp: 1000)..distance = 4.0;
    battle.update(0.01, {corner: fixed('mage', Tier.common)});
    expect(a.hp, lessThan(1000));
    expect(b.hp, lessThan(1000));
    expect(far.hp, 1000);
  });

  test('마나가 차면 스킬: 궁수 3발 연사(250%) 피해', () {
    final m = field.spawn(maxHp: 1e9, armorType: ArmorType.spirit);
    m.slow = 0.95;
    final archer = fixed('archer', Tier.uncommon);
    var skillHits = 0;
    double before = m.hp;
    for (var i = 0; i < 1000 && skillHits == 0; i++) {
      final ev = battle.update(0.01, {corner: archer}).events;
      if (ev.any((e) => e.isSkill)) {
        skillHits++;
        expect(before - m.hp, closeTo(20 * 2.5 * 3, 1e-6)); // 250% × 3발
      }
      before = m.hp;
    }
    expect(skillHits, 1);
  });

  test('방깎이 걸리면 방어력이 줄어 피해가 늘어난다', () {
    final m = field.spawn(maxHp: 1e9, armor: 100, armorType: ArmorType.spirit);
    m.effects.apply(UtilityKind.armorBreak, 0.5);
    expect(m.currentArmor, 50);
  });

  test('처치하면 라운드별 처치 골드', () {
    field.spawn(maxHp: 1, round: 35);
    field.spawn(maxHp: 1, round: 35).distance = 0.5;
    final r = battle.update(0.01, {corner: fixed('mage', Tier.special)});
    expect(r.gold, 2 * Economy.killGold(35));
  });

  test('보스 처치는 보스 골드 (나온 라운드 기준)', () {
    field.spawn(maxHp: 1, kind: MonsterKind.boss, round: 20);
    final r = battle.update(0.01, {corner: fixed('cannon', Tier.special)});
    expect(r.gold, Economy.bossGold(20));
  });

  test('기절은 몬스터를 멈추고, 시간이 지나면 풀린다', () {
    final m = field.spawn();
    m.effects.apply(UtilityKind.stun, 1);
    m.advance(0.3);
    expect(m.distance, 0);
    m.advance(0.3); // 0.6초 > 0.5초
    m.advance(1);
    expect(m.distance, greaterThan(0));
  });

  test('팩토리로 만든 타워도 스킬 정의를 갖는다', () {
    final t = factory.create(data.tower('mage'), Tier.rare, purchaseCost: 0);
    expect(t.skill, isNotNull);
    expect(t.def.skillIds, contains(t.skillId));
  });
}
