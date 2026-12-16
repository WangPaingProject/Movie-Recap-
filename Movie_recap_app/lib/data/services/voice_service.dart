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

  static const _geminiVoices = [
    'Puck',     // Male
    'Aoede',    // Female
    'Charon',   // Cinematic
    'Fenrir',   // Energetic
  ];

  // Models to try in order (latest first)
  static const _ttsModels = [
    'gemini-3.1-flash-tts-preview',
    'gemini-2.5-flash-preview-tts',
    'gemini-2.5-pro-preview-tts',
  ];

  static Future<String> synthesizeCached(
    String text,
    int speakerId, {
    double speed = 1.0,
    String? geminiKey,
  }) async {
    if (geminiKey == null || geminiKey.isEmpty) return '';

    final cacheDir = await getTemporaryDirectory();
    final voiceDir = Directory('${cacheDir.path}/voice_cache');
    if (!await voiceDir.exists()) await voiceDir.create(recursive: true);

    final key = '${text.hashCode}_$speakerId';
    final wavFile = File('${voiceDir.path}/$key.wav');
    if (await wavFile.exists() && await wavFile.length() > 44) {
      return wavFile.path;
    }

    final voiceName = _geminiVoices[speakerId.clamp(0, 3)];

    for (final model in _ttsModels) {
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$geminiKey',
        );

        final body = {
          'contents': [
            {
              'parts': [
                {'text': text}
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
        };

        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );

        if (response.statusCode != 200) continue;

        final data = jsonDecode(response.body);
        final parts = data['candidates']?[0]?['content']?['parts'] as List?;
        if (parts == null || parts.isEmpty) continue;

        final inlineData = parts[0]['inlineData'];
        if (inlineData == null) continue;

        final base64Audio = inlineData['data'] as String?;
        if (base64Audio == null || base64Audio.isEmpty) continue;

        // Read mime type to get sample rate (e.g. audio/L16;rate=24000)
        final mime = inlineData['mimeType'] as String? ?? 'audio/L16;rate=24000';
        int sampleRate = 24000;
        final rateMatch = RegExp(r'rate=(\d+)').firstMatch(mime);
        if (rateMatch != null) {
          sampleRate = int.tryParse(rateMatch.group(1)!) ?? 24000;
        }

        final bytes = base64Decode(base64Audio);
        final wavBytes = _pcmToWav(bytes, sampleRate, 1, 16);
        await wavFile.writeAsBytes(wavBytes);
        return wavFile.path;
      } catch (_) {
        // Try next model
      }
    }
    return '';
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
