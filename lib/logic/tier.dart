/// 타워 등급. 흔함~희귀함은 같은 등급 2개 합성, 전설·히든·히어로는 조합식으로만 만든다.
enum Tier {
  common(label: '흔함', baseAttack: 10, commonEquivalent: 1),
  uncommon(label: '안흔함', baseAttack: 20, commonEquivalent: 2),
  special(label: '특별함', baseAttack: 40, commonEquivalent: 4),
  rare(label: '희귀함', baseAttack: 80, commonEquivalent: 8),
  legend(label: '전설', baseAttack: 200, commonEquivalent: 24),
  hidden(label: '히든', baseAttack: 180, commonEquivalent: 20),
  hero(label: '히어로', baseAttack: 600, commonEquivalent: 40);

  const Tier({
    required this.label,
    required this.baseAttack,
    required this.commonEquivalent,
  });

  final String label;

  /// 등급 기준 공격력 (초안). 흔함~희귀함은 한 등급마다 2배.
  final double baseAttack;

  /// 흔함 몇 개 분량인지. 진행 목표 역산에 쓴다. 히어로는 레시피마다 30~50이라 대표값.
  final int commonEquivalent;

  /// 같은 등급 2개 합성이 가능한 등급인가 (흔함~특별함).
  /// 희귀함 2개는 합성하지 않는다(희귀함 위에 올리면 자리 바꿈).
  bool get canMerge => this == common || this == uncommon || this == special;

  /// 합성 결과 등급. 합성 불가 등급이면 null.
  Tier? get mergeResult => canMerge ? Tier.values[index + 1] : null;

  /// 수치 굴림과 스킬이 붙는가. 흔함은 옵션 없음(100% 고정, 스킬 없음).
  bool get hasOptions => this != common;

  /// 소환으로 나올 수 있는 등급 (흔함~희귀함).
  bool get isSummonable => index <= rare.index;

  /// 조합식으로만 만드는 등급 (전설·히든·히어로).
  bool get isRecipeOnly => !isSummonable;
}
