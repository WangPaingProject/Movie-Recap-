import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class VoiceService {
  static const _nativeCh = MethodChannel('recap/native');

  static const speakerNames = [
    'Narrator Male (မြန်မာ)',
    'Narrator Female (မြန်မာ)',
    'Cinematic (မြန်မာ)',
    'Energetic (မြန်မာ)',
  ];

  static const _geminiVoices = [
    'Puck',    // Male
    'Aoede',   // Female
    'Charon',  // Cinematic
    'Fenrir',  // Energetic
  ];

  static const _ttsModels = [
    'gemini-2.5-flash-preview-tts',
    'gemini-3.1-flash-tts-preview',
    'gemini-2.5-pro-preview-tts',
  ];

  static String lastError = '';

  /// Duration of a PCM WAV file in ms (0 if unreadable).
  static Future<int> wavDurationMs(String path) async {
    try {
      final f = File(path);
      final b = await f.openRead(0, 44).fold<List<int>>([], (a, c) => a..addAll(c));
      if (b.length < 44) return 0;
      final d = ByteData.sublistView(Uint8List.fromList(b));
      final ch = d.getUint16(22, Endian.little);
      final sr = d.getUint32(24, Endian.little);
      final bits = d.getUint16(34, Endian.little);
      final bytesPerSec = sr * ch * bits ~/ 8;
      if (bytesPerSec == 0) return 0;
      return ((await f.length()) - 44) * 1000 ~/ bytesPerSec;
    } catch (_) {
      return 0;
    }
  }

  static Future<String> synthesizeCached(
    String text,
    int speakerId, {
    double speed = 1.0,
    String? geminiKey,
  }) async {
    lastError = '';
    if (text.trim().isEmpty) {
      lastError = 'Empty subtitle text';
      return '';
    }

    final cacheDir = await getTemporaryDirectory();
    final voiceDir = Directory('${cacheDir.path}/voice_cache');
    if (!await voiceDir.exists()) await voiceDir.create(recursive: true);

    final key = '${text.hashCode}_${speakerId}_${speed.toStringAsFixed(2)}';
    final wavFile = File('${voiceDir.path}/$key.wav');
    if (await wavFile.exists() && await wavFile.length() > 44) {
      return wavFile.path;
    }

    // 1) Try Gemini TTS
    if (geminiKey != null && geminiKey.isNotEmpty) {
      final geminiPath = await _geminiTts(
        text: text,
        speakerId: speakerId,
        geminiKey: geminiKey,
        wavFile: wavFile,
      );
      if (geminiPath.isNotEmpty) return geminiPath;
    } else {
      lastError = 'Missing Gemini API key';
    }

    // 2) Android TTS fallback
    final nativePath = await _androidTts(
      text: text,
      speakerId: speakerId,
      speed: speed,
    );
    if (nativePath.isNotEmpty) return nativePath;

    if (lastError.isEmpty) lastError = 'TTS failed';
    return '';
  }

  static Future<String> _geminiTts({
    required String text,
    required int speakerId,
    required String geminiKey,
    required File wavFile,
  }) async {
    final voiceName = _geminiVoices[speakerId.clamp(0, 3)];
    final prompt =
        'Speak the following Burmese sentence naturally in Burmese language. '
        'Do not translate. Read exactly as written:\n$text';

    for (final model in _ttsModels) {
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$geminiKey',
        );

        final body = {
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'voiceConfig': {
                'prebuiltVoiceConfig': {'voiceName': voiceName}
              }
            }
          },
        };

        http.Response response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );
        // Free-tier TTS has a very low per-minute quota: wait and retry on 429
        for (var attempt = 0;
            response.statusCode == 429 && attempt < 3;
            attempt++) {
          await Future.delayed(Duration(seconds: 20 * (attempt + 1)));
          response = await http.post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          );
        }

        if (response.statusCode != 200) {
          final snippet = response.body.length > 160
              ? response.body.substring(0, 160)
              : response.body;
          lastError = 'Gemini $model HTTP ${response.statusCode}: $snippet';
          continue;
        }

        final data = jsonDecode(response.body);
        final parts = data['candidates']?[0]?['content']?['parts'] as List?;
        if (parts == null || parts.isEmpty) {
          lastError = 'Gemini $model: no parts';
          continue;
        }

        final inlineData = parts[0]['inlineData'];
        if (inlineData == null) {
          lastError = 'Gemini $model: no inlineData';
          continue;
        }

        final base64Audio = inlineData['data'] as String?;
        if (base64Audio == null || base64Audio.isEmpty) {
          lastError = 'Gemini $model: empty audio';
          continue;
        }

        final mime =
            inlineData['mimeType'] as String? ?? 'audio/L16;rate=24000';
        int sampleRate = 24000;
        final rateMatch = RegExp(r'rate=(\d+)').firstMatch(mime);
        if (rateMatch != null) {
          sampleRate = int.tryParse(rateMatch.group(1)!) ?? 24000;
        }

        final bytes = base64Decode(base64Audio);
        final wavBytes = _pcmToWav(bytes, sampleRate, 1, 16);
        await wavFile.writeAsBytes(wavBytes);
        return wavFile.path;
      } catch (e) {
        lastError = 'Gemini $model: $e';
      }
    }
    return '';
  }

  static Future<String> _androidTts({
    required String text,
    required int speakerId,
    required double speed,
  }) async {
    try {
      final path = await _nativeCh.invokeMethod<String>('voice', {
        'text': text,
        'speaker': speakerId,
        'speed': speed,
      });
      if (path != null && path.isNotEmpty) return path;
      lastError = 'Android TTS returned empty';
      return '';
    } catch (e) {
      lastError = 'Android TTS error: $e';
      return '';
    }
  }

  static Uint8List _pcmToWav(
      Uint8List pcm, int sampleRate, int channels, int bitsPerSample) {
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final dataSize = pcm.length;
    final header = ByteData(44);

    header.setUint8(0, 0x52);
    header.setUint8(1, 0x49);
    header.setUint8(2, 0x46);
    header.setUint8(3, 0x46);
    header.setUint32(4, 36 + dataSize, Endian.little);
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x41);
    header.setUint8(10, 0x56);
    header.setUint8(11, 0x45);
    header.setUint8(12, 0x66);
    header.setUint8(13, 0x6d);
    header.setUint8(14, 0x74);
    header.setUint8(15, 0x20);
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    header.setUint8(36, 0x64);
    header.setUint8(37, 0x61);
    header.setUint8(38, 0x74);
    header.setUint8(39, 0x61);
    header.setUint32(40, dataSize, Endian.little);

    final result = BytesBuilder();
    result.add(header.buffer.asUint8List());
    result.add(pcm);
    return result.toBytes();
  }
}
