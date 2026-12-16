import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class VoiceService {
  static const speakerNames = [
    'Narrator Male',
    'Narrator Female',
    'Cinematic',
    'Energetic',
  ];

  /// Gemini TTS voice names
  static const _geminiVoices = [
    'Puck',     // Male
    'Aoede',    // Female
    'Charon',   // Cinematic
    'Fenrir',   // Energetic
  ];

  static Future<String> synthesizeCached(
    String text,
    int speakerId, {
    double speed = 1.0,
    String? geminiKey,
  }) async {
    if (geminiKey == null || geminiKey.isEmpty) return '';

    // Cache key: hash of text + speaker
    final cacheDir = await getTemporaryDirectory();
    final voiceDir = Directory('${cacheDir.path}/voice_cache');
    if (!await voiceDir.exists()) await voiceDir.create(recursive: true);

    final key = '${text.hashCode}_$speakerId';
    final wavFile = File('${voiceDir.path}/$key.wav');
    if (await wavFile.exists() && await wavFile.length() > 44) {
      return wavFile.path;
    }

    try {
      final voiceName = _geminiVoices[speakerId.clamp(0, 3)];
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-preview-tts:generateContent?key=$geminiKey',
      );

      final body = {
        'contents': [
          {
            'parts': [
              {
                'text': text,
              }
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
            }
          }
        },
        'model': 'gemini-2.5-flash-preview-tts',
      };

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      if (response.statusCode != 200) return '';

      final data = jsonDecode(response.body);
      final parts = data['candidates']?[0]?['content']?['parts'] as List?;
      if (parts == null || parts.isEmpty) return '';

      final inlineData = parts[0]['inlineData'];
      if (inlineData == null) return '';

      final base64Audio = inlineData['data'] as String?;
      if (base64Audio == null || base64Audio.isEmpty) return '';

      final bytes = base64Decode(base64Audio);
      // Gemini returns PCM 16-bit 24kHz — wrap in WAV header
      final wavBytes = _pcmToWav(bytes, 24000, 1, 16);
      await wavFile.writeAsBytes(wavBytes);
      return wavFile.path;
    } catch (_) {
      return '';
    }
  }

  /// Wrap raw PCM bytes in WAV header
  static Uint8List _pcmToWav(
      Uint8List pcm, int sampleRate, int channels, int bitsPerSample) {
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final dataSize = pcm.length;
    final header = ByteData(44);

    // RIFF
    header.setUint8(0, 0x52); // R
    header.setUint8(1, 0x49); // I
    header.setUint8(2, 0x46); // F
    header.setUint8(3, 0x46); // F
    header.setUint32(4, 36 + dataSize, Endian.little);
    // WAVE
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x41);
    header.setUint8(10, 0x56);
    header.setUint8(11, 0x45);
    // fmt
    header.setUint8(12, 0x66);
    header.setUint8(13, 0x6d);
    header.setUint8(14, 0x74);
    header.setUint8(15, 0x20);
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    // data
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
