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

  // Gemini TTS prebuilt voices
  // Puck = Male, Aoede = Female, Charon = Deep Male, Fenrir = Energetic
  static const _geminiVoices = [
    'Puck',     // Narrator Male
    'Aoede',    // Narrator Female
    'Charon',   // Cinematic
    'Fenrir',   // Energetic
  ];

  static const _ttsModels = [
    'gemini-3.1-flash-tts-preview',
    'gemini-2.5-flash-preview-tts',
    'gemini-2.5-pro-preview-tts',
  ];

  /// Synthesize one subtitle line.
  /// Returns WAV path (Gemini or Android fallback), or empty string on fail.
  /// Error message can be read via [lastError].
  static String lastError = '';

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

    // ---- 1) Try Gemini TTS ----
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

    // ---- 2) Fallback: Android native TTS ----
    final nativePath = await _androidTts(
      text: text,
      speakerId: speakerId,
      speed: speed,
    );
    if (nativePath.isNotEmpty) return nativePath;

    // Both failed — compose error
    if (lastError.isEmpty) lastError = 'TTS failed (Gemini + Android)';
    return '';
  }

  // ================= GEMINI TTS =================
  static Future<String> _geminiTts({
    required String text,
    required int speakerId,
    required String geminiKey,
    required File wavFile,
  }) async {
    final voiceName = _geminiVoices[speakerId.clamp(0, 3)];

    // Burmese language instruction + pronunciation hint
    final prompt =
        'Read this Burmese text aloud naturally in a clear Burmese voice. '
        'Do not translate. Do not add anything.\n\n$text';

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
                'prebuiltVoiceConfig': {
                  'voiceName': voiceName,
                }
              },
              'languageCode': 'my-MM',
            },
          },
        };

        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );

        if (response.statusCode != 200) {
          lastError = 'Gemini $model HTTP ${response.statusCode}';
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

  // ================= ANDROID NATIVE TTS =================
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

  // ================= WAV helper =================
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
