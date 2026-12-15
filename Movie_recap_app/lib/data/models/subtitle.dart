class Subtitle {
  int index;
  Duration start;
  Duration end;
  String text;
  String? audioPath;

  Subtitle({
    required this.index,
    required this.start,
    required this.end,
    required this.text,
    this.audioPath,
  });

  String toSrt() => '$index\n${_fmt(start)} --> ${_fmt(end)}\n$text\n';

  static String _fmt(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    final ms = (d.inMilliseconds % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$ms';
  }
}