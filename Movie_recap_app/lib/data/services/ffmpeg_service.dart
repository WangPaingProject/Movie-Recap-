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

  /// Mono 16 kHz low-bitrate mp3 slice, small enough to send to Gemini inline.
  static Future<bool> extractAudio(
          String src, double start, double dur, String out) =>
      execute('-y -ss $start -t $dur -i "$src" -vn -ac 1 -ar 16000 -b:a 32k "$out"');

  /// Places each Burmese voice clip at its subtitle start time and mixes it
  /// over the video (original sound lowered to [origVolume]).
  static Future<bool> mixVoiceover(
    String video,
    List<MapEntry<String, int>> clips, // path -> start in ms
    String out, {
    bool keepOriginal = true,
    double origVolume = 0.15,
  }) {
    final cmd = StringBuffer('-y -i "$video" ');
    final f = StringBuffer();
    final labels = StringBuffer();
    if (keepOriginal) {
      f.write('[0:a]volume=$origVolume,aformat=sample_rates=44100:channel_layouts=stereo[o];');
      labels.write('[o]');
    }
    for (var i = 0; i < clips.length; i++) {
      cmd.write('-i "${clips[i].key}" ');
      final d = clips[i].value;
      f.write('[${i + 1}:a]aformat=sample_rates=44100:channel_layouts=stereo,'
          'adelay=$d:all=1[v$i];');
      labels.write('[v$i]');
    }
    final n = clips.length + (keepOriginal ? 1 : 0);
    f.write('${labels}amix=inputs=$n:normalize=0:dropout_transition=0[aout]');
    cmd.write('-filter_complex "$f" -map 0:v -map "[aout]" '
        '-c:v copy -c:a aac -b:a 160k "$out"');
    return execute(cmd.toString());
  }

  static Future<bool> drawSubtitles(String video, String srt, String out,
          {String fontsDir = '/system/fonts'}) =>
      execute('-y -i "$video" -vf "subtitles=\'$srt\':fontsdir=$fontsDir:'
          'force_style=\'FontName=Noto Sans Myanmar,FontSize=18,Outline=1\'" '
          '-c:a copy "$out"');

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
