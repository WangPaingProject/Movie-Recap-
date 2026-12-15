import 'package:flutter/services.dart';

class VoiceService {
  static const _ch = MethodChannel('recap/native');

  static const speakerNames = [
    'Narrator Male',
    'Narrator Female',
    'Cinematic',
    'Energetic',
  ];

  static Future<String> synthesizeCached(
    String text, int speakerId, {double speed = 1.0}
  ) async {
    final path = await _ch.invokeMethod<String>('voice', {
      'text': text,
      'speaker': speakerId,
      'speed': speed,
    });
    return path ?? '';
  }
}