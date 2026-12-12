import '../logic/combat.dart';
import '../logic/tier.dart';
import '../logic/utility.dart';

/// 타워 역할.
enum TowerRole { singleDps, areaDps, slow, armorBreak, areaStun, bossDps, control, special }

/// 기본 공격 방식.
enum AttackStyle {
  /// 단일 대상
  single,

  /// 대상 주변 반경 [TowerDef.splashRadius] 칸
  area,

  /// 대상에서 가까운 순으로 [TowerDef.chainCount] 마리
  chain,
}

/// 스킬이 맞히는 대상.
enum SkillTarget {
  /// 평타 대상 하나
  single,

  /// 대상 주변 반경 [SkillDef.radius] 칸
  splash,

  /// 대상이 있는 길 한 변 전체 (일직선 관통)
  side,

  /// 대상에서 가까운 순으로 [SkillDef.chainCount] 마리
  chain,

  /// 필드 전체
  global,

  /// 적이 아니라 주변 타워 (가속 같은 버프)
  allies,
}

/// 스킬 정의. 피해·유틸은 모두 최종 공격력에 비례한다.
///
/// 스킬 하나를 몇 개의 부품(대상, 피해 계수, 타수, 유틸, 빙결, 장판, 넉백, 가속)의 조합으로
/// 나타낸다. 새 스킬은 대부분 JSON 만 추가하면 된다.
class SkillDef {
  const SkillDef({
    required this.id,
    required this.name,
    this.coefficient = 1.0,
    this.description = '',
    this.target = SkillTarget.single,
    this.radius = 1.0,
    this.chainCount = 3,
    this.hits = 1,
    this.bossMultiplier = 1.0,
    this.ignoreArmor = false,
    this.percentMaxHp = 0,
    this.utility,
    this.utilityScale = 1.0,
    this.freezeSeconds = 0,
    this.zoneSeconds = 0,
    this.zoneDps = 0,
    this.knockback = 0,
    this.haste = 0,
    this.hasteSeconds = 0,
  });

  final String id;
  final String name;
  final String description;
  final SkillTarget target;

  /// 피해 계수 (2.5 = 최종 공격력의 250%). 0 이면 피해 없음.
  final double coefficient;

  /// splash / allies 반경 (칸).
  final double radius;

  /// chain 대상 수.
  final int chainCount;

  /// 같은 대상에게 몇 번 때리는지 (3발 연사 = 3).
  final int hits;

  /// 보스에게 곱하는 배율 (보스 추가 피해).
  final double bossMultiplier;

  /// 방어력 무시 (철갑탄).
  final bool ignoreArmor;

  /// 추가 피해 = 대상 최대 체력 × 이 값 × 공격력 비율 (체력 비례 피해).
  final double percentMaxHp;

  /// 거는 유틸과 배율 (공격력 비율 × 배율로 효과 계산).
  final UtilityKind? utility;
  final double utilityScale;

  /// 확정 정지 시간(초). 보스는 기절처럼 면역.
  final double freezeSeconds;

  /// 장판: 대상 위치에 [zoneSeconds] 초 동안 반경 [radius] 칸, 초당 최종 공격력 × [zoneDps].
  final double zoneSeconds;
  final double zoneDps;

  /// 몹을 길 뒤쪽으로 미는 거리(칸).
  final double knockback;

  /// 주변 타워 공속 증가율과 지속 시간.
  final double haste;
  final double hasteSeconds;

  factory SkillDef.fromJson(Map<String, dynamic> j) {
    double n(String k, double d) => (j[k] as num?)?.toDouble() ?? d;
    return SkillDef(
      id: j['id'] as String,
      name: j['name'] as String,
      description: j['description'] as String? ?? '',
      target: SkillTarget.values.byName(j['target'] as String? ?? 'single'),
      coefficient: n('coefficient', 1.0),
      radius: n('radius', 1.0),
      chainCount: (j['chainCount'] as num?)?.toInt() ?? 3,
      hits: (j['hits'] as num?)?.toInt() ?? 1,
      bossMultiplier: n('bossMultiplier', 1.0),
      ignoreArmor: j['ignoreArmor'] as bool? ?? false,
      percentMaxHp: n('percentMaxHp', 0),
      utility: j['utility'] == null ? null : UtilityKind.values.byName(j['utility'] as String),
      utilityScale: n('utilityScale', 1.0),
      freezeSeconds: n('freezeSeconds', 0),
      zoneSeconds: n('zoneSeconds', 0),
      zoneDps: n('zoneDps', 0),
      knockback: n('knockback', 0),
      haste: n('haste', 0),
      hasteSeconds: n('hasteSeconds', 0),
    );
  }
}

/// 타워 종류 정의 (궁수, 마법사 ...). 등급별 인스턴스는 [Tower] 로 만든다.
///
/// 기획서 "캐릭터 한 명을 정의하는 항목"이 그대로 필드가 된다.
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
    this.attackMultiplier = 1.0,
    this.range = 3.0,
    this.splashRadius = 1.0,
    this.chainCount = 3,
    this.utility,
    this.utilityCapBonus = 0,
    this.look = '',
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

  /// 공격력 계수: 등급 기준 공격력에 곱한다 (마법사 70%, 대포 220% ...).
  final double attackMultiplier;

  /// 사거리 (칸).
  final double range;

  /// area 공격 반경 (칸).
  final double splashRadius;

  /// chain 공격 대상 수.
  final int chainCount;

  /// 평타로 거는 유틸 (흔함은 없음).
  final UtilityKind? utility;

  /// 유틸 상한 추가 (빙룡 둔화 상한 +10% = 0.1).
  final double utilityCapBonus;

  /// 외형 한 줄 설명.
  final String look;

  double baseAttackFor(Tier tier) => tier.baseAttack * attackMultiplier;

  factory TowerDef.fromJson(Map<String, dynamic> j) {
    double n(String k, double d) => (j[k] as num?)?.toDouble() ?? d;
    return TowerDef(
      id: j['id'] as String,
      name: j['name'] as String,
      role: TowerRole.values.byName(j['role'] as String),
      attackType: AttackType.values.byName(j['attackType'] as String),
      attackStyle: AttackStyle.values.byName(j['attackStyle'] as String),
      baseAttackSpeed: n('baseAttackSpeed', 1.0),
      maxMana: (j['maxMana'] as num).toInt(),
      skillIds: List<String>.from(j['skills'] as List),
      tiers: j['tiers'] == null
          ? const [Tier.common, Tier.uncommon, Tier.special, Tier.rare]
          : [for (final t in j['tiers'] as List) Tier.values.byName(t as String)],
      attackMultiplier: n('attackMultiplier', 1.0),
      range: n('range', 3.0),
      splashRadius: n('splashRadius', 1.0),
      chainCount: (j['chainCount'] as num?)?.toInt() ?? 3,
      utility: j['utility'] == null ? null : UtilityKind.values.byName(j['utility'] as String),
      utilityCapBonus: n('utilityCapBonus', 0),
      look: j['look'] as String? ?? '',
    );
  }
}
