import 'dart:convert';

/// 라운드·패배 규칙 설정 (assets/data/rounds.json).
///
/// 기획서: 라운드별 몬스터 수·HP 는 공식으로 만들고, 최대 라운드만 설정값으로 둔다.
/// 그래서 60, 70라운드로 늘릴 때 코드 수정 없이 maxRound 만 바꾼다.
class RoundConfig {
  const RoundConfig({
    this.maxRound = 50,
    this.roundSeconds = 20,
    this.spawnInterval = 0.5,
    this.fieldLimit = 80,
    this.countdownSeconds = 10,
    this.countdownResetEvery = 10,
    this.bossEvery = 10,
    this.bossFieldWeight = 10,
    this.baseHp = 40,
    this.hpGrowth = 1.12,
    this.hpGrowthLate = 1.05,
    this.lateFromRound = 20,
    this.baseArmor = 5,
    this.armorGrowth = 1.05,
    this.bossHpMultiplier = 10,
    this.bossHpGrowth = 1.3,
    this.fastHpMultiplier = 0.7,
    this.armoredHpMultiplier = 1.2,
    this.armoredArmorMultiplier = 4,
  });

  final int maxRound;
  final double roundSeconds;
  final double spawnInterval;

  /// 필드 몬스터가 이 수 이상이면 카운트다운 시작.
  final int fieldLimit;
  final double countdownSeconds;

  /// 이 라운드 수마다(라운드 끝) 카운트다운 자동 초기화.
  final int countdownResetEvery;
  final int bossEvery;
  final int bossFieldWeight;
  final double baseHp;
  final double hpGrowth;

  /// [lateFromRound] 이후 라운드의 HP 증가율 (후반은 타워 성장이 느려서 따로 둔다).
  final double hpGrowthLate;
  final int lateFromRound;
  final double baseArmor;
  final double armorGrowth;
  final double bossHpMultiplier;

  /// 보스가 나올 때마다 보스 HP 배율에 곱한다 (10R 10배, 20R 13배, 30R 16.9배 ...).
  final double bossHpGrowth;
  final double fastHpMultiplier;
  final double armoredHpMultiplier;
  final double armoredArmorMultiplier;

  factory RoundConfig.fromJsonString(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    const d = RoundConfig();
    double n(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    int i(String k, int def) => (j[k] as num?)?.toInt() ?? def;
    return RoundConfig(
      maxRound: i('maxRound', d.maxRound),
      roundSeconds: n('roundSeconds', d.roundSeconds),
      spawnInterval: n('spawnInterval', d.spawnInterval),
      fieldLimit: i('fieldLimit', d.fieldLimit),
      countdownSeconds: n('countdownSeconds', d.countdownSeconds),
      countdownResetEvery: i('countdownResetEvery', d.countdownResetEvery),
      bossEvery: i('bossEvery', d.bossEvery),
      bossFieldWeight: i('bossFieldWeight', d.bossFieldWeight),
      baseHp: n('baseHp', d.baseHp),
      hpGrowth: n('hpGrowth', d.hpGrowth),
      hpGrowthLate: n('hpGrowthLate', d.hpGrowthLate),
      lateFromRound: i('lateFromRound', d.lateFromRound),
      baseArmor: n('baseArmor', d.baseArmor),
      armorGrowth: n('armorGrowth', d.armorGrowth),
      bossHpMultiplier: n('bossHpMultiplier', d.bossHpMultiplier),
      bossHpGrowth: n('bossHpGrowth', d.bossHpGrowth),
      fastHpMultiplier: n('fastHpMultiplier', d.fastHpMultiplier),
      armoredHpMultiplier: n('armoredHpMultiplier', d.armoredHpMultiplier),
      armoredArmorMultiplier: n('armoredArmorMultiplier', d.armoredArmorMultiplier),
    );
  }
}
