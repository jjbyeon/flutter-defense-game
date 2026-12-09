/// 마나 기반 스킬 발동.
///
/// 공격할 때마다 마나 +1. 마나가 최대치에 도달한 상태에서 다음 공격 차례가 오면
/// 평타 대신 스킬을 쓰고 마나는 0으로 돌아간다.
class ManaGauge {
  ManaGauge(this.maxMana) : assert(maxMana > 0);

  final int maxMana;
  int _current = 0;

  int get current => _current;
  bool get isFull => _current >= maxMana;

  /// 공격 차례 한 번을 처리한다. 스킬을 써야 하면 true.
  ///
  /// 마나가 가득이면 스킬 발동 후 0, 아니면 평타 후 +1.
  bool onAttackTurn() {
    if (isFull) {
      _current = 0;
      return true;
    }
    _current++;
    return false;
  }

  void reset() => _current = 0;
}

/// 스킬 주기(초): 최대 마나만큼 평타 + 스킬 1번 = (최대 마나 + 1) 번의 공격 차례.
/// 기획서 예시(최대 마나 10, 간격 0.8초 → 8초마다)는 평타 10번 뒤 스킬이 나가는
/// 시점 기준이며, 그 다음 스킬까지는 스킬 차례 1번이 더해진다.
double skillCycleSeconds({required int maxMana, required double attackInterval}) =>
    (maxMana + 1) * attackInterval;
