import '../logic/combat.dart';
import '../logic/tier.dart';
import '../logic/utility.dart';

/// 타워 역할.
enum TowerRole { singleDps, areaDps, slow, armorBreak, areaStun, bossDps, special }

/// 기본 공격 방식.
enum AttackStyle { single, area }

/// 스킬 종류. damage: 스킬 계수만큼 피해, utility: 평타 피해 + 유틸 효과를 계수배로.
enum SkillKind { damage, utility }

/// 스킬 정의. 피해·유틸은 모두 최종 공격력에 비례한다.
///
/// 지금은 모든 스킬을 이 두 가지 일반 규칙으로 처리한다. 3발 연사, 연쇄 번개처럼
/// 스킬마다 다른 동작은 이후 단계에서 스킬 id 별로 붙인다.
class SkillDef {
  const SkillDef({
    required this.id,
    required this.name,
    required this.coefficient,
    this.description = '',
    this.kind = SkillKind.damage,
    this.area = false,
  });

  final SkillKind kind;

  /// 범위 스킬이면 대상 주변 적 모두에게.
  final bool area;

  final String id;
  final String name;

  /// 스킬 계수 (예: 2.5 = 최종 공격력의 250%). 유틸 위주 스킬은 유틸 배율로 쓴다.
  final double coefficient;
  final String description;

  factory SkillDef.fromJson(Map<String, dynamic> json) => SkillDef(
        id: json['id'] as String,
        name: json['name'] as String,
        coefficient: (json['coefficient'] as num).toDouble(),
        description: json['description'] as String? ?? '',
        kind: SkillKind.values.byName(json['kind'] as String? ?? 'damage'),
        area: json['area'] as bool? ?? false,
      );
}

/// 타워 종류 정의 (궁수, 마법사 ...). 등급별 인스턴스는 [Tower] 로 만든다.
class TowerDef {
  const TowerDef({
    required this.id,
    required this.name,
    required this.role,
    required this.attackType,
    required this.attackStyle,
    required this.baseAttackSpeed,
    required this.maxMana,
    required this.skillIds,
    this.tiers = const [Tier.common, Tier.uncommon, Tier.special, Tier.rare],
    this.baseAttackOverride,
  });

  final String id;
  final String name;
  final TowerRole role;
  final AttackType attackType;
  final AttackStyle attackStyle;

  /// 초당 공격 횟수 (굴림 100% 기준).
  final double baseAttackSpeed;
  final int maxMana;

  /// 스킬 후보. 안흔함~히든은 이 중 랜덤 1개, 히어로는 1개 고정.
  final List<String> skillIds;

  /// 이 종류가 존재하는 등급. 기본 6종은 흔함~희귀함, 고유 타워는 한 등급.
  final List<Tier> tiers;

  /// 고유 타워의 기준 공격력이 등급 기본값과 다를 때.
  final double? baseAttackOverride;

  double baseAttackFor(Tier tier) => baseAttackOverride ?? tier.baseAttack;

  /// 이 타워가 평타·스킬로 거는 유틸. 없으면 null.
  UtilityKind? get utility => switch (role) {
        TowerRole.slow => UtilityKind.slow,
        TowerRole.armorBreak => UtilityKind.armorBreak,
        TowerRole.areaStun => UtilityKind.stun,
        _ => null,
      };

  factory TowerDef.fromJson(Map<String, dynamic> json) => TowerDef(
        id: json['id'] as String,
        name: json['name'] as String,
        role: TowerRole.values.byName(json['role'] as String),
        attackType: AttackType.values.byName(json['attackType'] as String),
        attackStyle: AttackStyle.values.byName(json['attackStyle'] as String),
        baseAttackSpeed: (json['baseAttackSpeed'] as num).toDouble(),
        maxMana: json['maxMana'] as int,
        skillIds: List<String>.from(json['skills'] as List),
        tiers: json['tiers'] == null
            ? const [Tier.common, Tier.uncommon, Tier.special, Tier.rare]
            : [for (final t in json['tiers'] as List) Tier.values.byName(t as String)],
        baseAttackOverride: (json['baseAttack'] as num?)?.toDouble(),
      );
}
