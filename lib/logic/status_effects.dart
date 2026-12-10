import 'utility.dart';

/// 몬스터에게 걸린 유틸 효과들. 같은 유틸은 합산하지 않고 가장 강한 값 하나만 유지한다.
class StatusEffects {
  final Map<UtilityKind, _Effect> _effects = {};

  /// 효과를 건다. 지금 걸린 것보다 약하면, 남은 시간만 비교해 더 긴 쪽을 남기지 않고
  /// 기존 강한 효과를 유지한다. 같거나 강하면 새로 덮어쓴다.
  void apply(UtilityKind kind, double strength, {double? duration}) {
    if (strength <= 0) return;
    final current = _effects[kind];
    final d = duration ?? kind.duration;
    if (current == null || strength >= current.strength) {
      _effects[kind] = _Effect(strength, d);
    }
  }

  /// 현재 효과 크기 (없으면 0).
  double strength(UtilityKind kind) => _effects[kind]?.strength ?? 0;

  bool has(UtilityKind kind) => _effects.containsKey(kind);

  void tick(double dt) {
    _effects.removeWhere((_, e) {
      e.remaining -= dt;
      return e.remaining <= 0;
    });
  }
}

class _Effect {
  _Effect(this.strength, this.remaining);

  final double strength;
  double remaining;
}
