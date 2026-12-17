import 'dart:isolate';
import '../models/subtitle.dart';

class SrtIsolate {
  static const _threshold = 30000;

  static Future<List<Subtitle>> parse(String content) async {
    if (content.length > _threshold) {
      return Isolate.run(() => _parseSync(content));
    }
    return _parseSync(content);
  }

  static List<Subtitle> _parseSync(String content) {
    final blocks = content.replaceAll('\r\n', '\n').trim().split(RegExp(r'\n\s*\n'));
    final result = <Subtitle>[];

    for (final block in blocks) {
      final lines = block.trim().split('\n');
      if (lines.length < 3) continue;

      final index = int.tryParse(lines[0].trim());
      if (index == null) continue;

      final timeMatch = RegExp(
        r'(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})'
      ).firstMatch(lines[1]);
      if (timeMatch == null) continue;

      final start = Duration(
        hours: int.parse(timeMatch.group(1)!),
        minutes: int.parse(timeMatch.group(2)!),
        seconds: int.parse(timeMatch.group(3)!),
        milliseconds: int.parse(timeMatch.group(4)!.padRight(3, '0')),
      );
      final end = Duration(
        hours: int.parse(timeMatch.group(5)!),
        minutes: int.parse(timeMatch.group(6)!),
        seconds: int.parse(timeMatch.group(7)!),
        milliseconds: int.parse(timeMatch.group(8)!.padRight(3, '0')),
      );

      final text = lines.sublist(2).join(' ').trim();
      result.add(Subtitle(index: index, start: start, end: end, text: text));
    }
    return result;
  }
}
