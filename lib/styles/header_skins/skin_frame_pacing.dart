/// Repaint caps need not match hardware display modes: a 60 Hz screen can
/// present 24 fps even if it advertises just one mode.
List<int> skinFrameRates(double hz) {
  final limit = hz.isFinite && hz >= 1 ? hz.round() : 60;
  return [
    for (final rate in const [15, 24, 30, 60, 90])
      if (rate < limit) rate,
    limit,
  ];
}

/// [rates] is a nonempty ascending list from [skinFrameRates].
int resolveSkinFps(int preferredFps, List<int> rates) =>
    rates.lastWhere((rate) => rate <= preferredFps, orElse: () => rates.first);

/// Gates animation-driven repaints, without owning the clock or the painter.
class FramePacer {
  int? _lastFps;
  int? _lastSlot;

  bool shouldPaint(Duration elapsed, {required int fps}) {
    assert(fps > 0);
    // Quantize against the clock, not the last paint. At 24 fps on a 60 Hz
    // panel the gap alternates between two and three refresh intervals.
    final slot =
        (elapsed.inMicroseconds * fps + 500) ~/ Duration.microsecondsPerSecond;
    if (_lastFps == fps && _lastSlot == slot) return false;
    _lastFps = fps;
    _lastSlot = slot;
    return true;
  }
}
