import 'package:flutter/services.dart';

class FfmpegService {
  static const _ch = MethodChannel('recap/native');

  static Future<bool> execute(String cmd) async {
    final r = await _ch.invokeMethod<bool>('ffmpeg', {'cmd': cmd});
    return r ?? false;
  }

  static Future<bool> cutScene(String src, double start, double dur, String out) =>
      execute('-y -ss $start -i "$src" -t $dur -c copy "$out"');

  static Future<bool> concatVideo(String listFile, String out) =>
      execute('-y -f concat -safe 0 -i "$listFile" -c copy "$out"');

  static Future<bool> concatAudio(String listFile, String out) =>
      execute('-y -f concat -safe 0 -i "$listFile" -c:a aac -b:a 128k "$out"');

  static Future<bool> muxAudioVideo(String v, String a, String out) =>
      execute('-y -i "$v" -i "$a" -c:v copy -c:a aac -shortest "$out"');

  static Future<bool> overlayWatermark(
    String video, String logo, String out, {double x = 0.85, double y = 0.08}
  ) =>
      execute(
        '-y -i "$video" -i "$logo" '
        '-filter_complex "[0:v][1:v]overlay=W*$x:H*$y" '
        '-c:a copy "$out"'
      );

  static Future<bool> drawSubtitles(String video, String srt, String out) =>
      execute('-y -i "$video" -vf "subtitles=\'$srt\'" -c:a copy "$out"');

  static Future<List<Map<String, double>>> detectSilence(
    String path, {int noiseDb = -50, double minDur = 2.0}
  ) async {
    final json = await _ch.invokeMethod<String>('detectSilence', {
      'path': path,
      'noise': noiseDb,
      'duration': minDur,
    });
    return _parseJsonRanges(json ?? '[]');
  }

  static List<Map<String, double>> _parseJsonRanges(String raw) {
    final result = <Map<String, double>>[];
    final regex = RegExp(r'\{[^}]+\}');
    for (final m in regex.allMatches(raw)) {
      final block = m.group(0)!;
      final map = <String, double>{};
      for (final key in ['start', 'end', 'duration']) {
        final kv = RegExp('"$key":\\s*([0-9.]+)').firstMatch(block);
        if (kv != null) map[key] = double.parse(kv.group(1)!);
      }
      if (map.containsKey('start')) result.add(map);
    }
    return result;
  }
}