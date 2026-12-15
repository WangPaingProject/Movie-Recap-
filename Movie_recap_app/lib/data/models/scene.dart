class Scene {
  String src;
  double start;
  double duration;
  bool enabled;

  Scene({
    required this.src,
    required this.start,
    required this.duration,
    this.enabled = true,
  });

  /// Returns list of sub-scenes after cutting out silence ranges.
  /// Silence ranges: [{start: sec, end: sec, duration: sec}]
  List<Scene> cutSilences(List<Map<String, double>> silences, {double minDur = 2.0}) {
    final result = <Scene>[];
    double cursor = start;
    final end = start + duration;

    for (final s in silences) {
      final sStart = s['start'] ?? 0;
      final sEnd = s['end'] ?? 0;
      final sDur = s['duration'] ?? 0;
      if (sDur < minDur) continue;
      if (sEnd <= cursor || sStart >= end) continue;

      final cutStart = sStart.clamp(cursor, end);
      final cutEnd = sEnd.clamp(cursor, end);
      if (cutStart > cursor) {
        result.add(Scene(src: src, start: cursor, duration: cutStart - cursor));
      }
      cursor = cutEnd;
    }
    if (cursor < end) {
      result.add(Scene(src: src, start: cursor, duration: end - cursor));
    }
    return result;
  }
}