import 'dart:math';

import '../data/round_config.dart';
import 'combat.dart';
import 'economy.dart';
import 'field.dart';
import 'monster.dart';
import 'round_rules.dart';

enum GameOutcome { playing, victory, defeat }

/// 라운드 진행과 패배 판정.
///
/// - 라운드마다 [RoundConfig.roundSeconds] 초. 몬스터가 남아 있어도 시간이 되면 다음 라운드
/// - 라운드가 끝날 때 클리어 보너스 지급
/// - 필드 몬스터가 한도 이상이면 카운트다운, 한도 아래로 줄이면 해제, 다 세면 패배
/// - [RoundConfig.countdownResetEvery] 라운드가 끝날 때마다 카운트다운 초기화
///   (진행 중이던 카운트다운은 꺼지고, 그때도 한도 이상이면 처음부터 다시 센다)
/// - 마지막 라운드 시간이 끝날 때까지 버티면 클리어
class RoundRunner {
  RoundRunner({required this.field, required this.config, required Random rng})
      : rules = RoundRules(config),
        armorTypes = RoundRules.rollArmorTypes(config.maxRound, rng);

  final Field field;
  final RoundConfig config;
  final RoundRules rules;

  /// 라운드별 아머 타입 (인덱스 = 라운드-1).
  final List<ArmorType> armorTypes;

  /// 현재 라운드 (시작 전 0).
  int round = 0;
  double roundElapsed = 0;
  double totalElapsed = 0;

  /// 카운트다운 남은 초. 진행 중이 아니면 null.
  double? countdown;
  GameOutcome outcome = GameOutcome.playing;

  final List<SpawnSpec> _queue = [];
  double _spawnClock = 0;

  ArmorType armorTypeOf(int r) => armorTypes[(r - 1).clamp(0, armorTypes.length - 1)];

  /// 다음 라운드 아머 타입. 마지막 라운드면 null.
  ArmorType? get nextArmorType => round < config.maxRound ? armorTypeOf(round + 1) : null;

  double get secondsLeftInRound => max(0, config.roundSeconds - roundElapsed);

  /// 다음 카운트다운 자동 초기화까지 남은 라운드 (현재 라운드 포함).
  int get roundsUntilReset {
    final e = config.countdownResetEvery;
    return e - ((max(round, 1) - 1) % e);
  }

  bool get isOver => outcome != GameOutcome.playing;

  /// [dt] 초 진행. 이번에 생긴 골드(라운드 보너스)를 돌려준다.
  /// 처치 골드와 보스 골드는 전투에서 따로 계산한다.
  int update(double dt) {
    if (isOver) return 0;
    var gold = 0;
    if (round == 0) _startRound(1);

    totalElapsed += dt;
    roundElapsed += dt;

    // 스폰
    _spawnClock -= dt;
    while (_queue.isNotEmpty && _spawnClock <= 0) {
      field.spawnSpec(_queue.removeAt(0));
      _spawnClock += config.spawnInterval;
    }

    // 라운드 종료
    if (roundElapsed >= config.roundSeconds) {
      gold += Economy.clearBonus(round);
      if (round % config.countdownResetEvery == 0) countdown = null;
      if (round >= config.maxRound) {
        outcome = GameOutcome.victory;
        return gold;
      }
      _startRound(round + 1);
    }

    _updateCountdown(dt);
    return gold;
  }

  void _startRound(int r) {
    round = r;
    roundElapsed = 0;
    _queue
      ..clear()
      ..addAll(rules.spawnsFor(r, armorTypeOf(r)));
    _spawnClock = 0;
  }

  void _updateCountdown(double dt) {
    final over = field.fieldCount >= config.fieldLimit;
    if (!over) {
      countdown = null;
      return;
    }
    if (countdown == null) {
      countdown = config.countdownSeconds;
      return;
    }
    countdown = countdown! - dt;
    if (countdown! <= 0) {
      countdown = 0;
      outcome = GameOutcome.defeat;
    }
  }

  /// 보스 처치 골드: 전투에서 보스가 죽었을 때 호출.
  int bossKillGold() => Economy.bossGold(round);

  static bool isBoss(Monster m) => m.kind == MonsterKind.boss;
}
