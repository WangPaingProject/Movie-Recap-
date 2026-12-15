import 'package:flutter/services.dart';

class Media3Service {
  static const _ch = MethodChannel('recap/native');

  static Future<bool> renderComposition({
    required List<String> scenes,
    required String output,
  }) async {
    final r = await _ch.invokeMethod<bool>('renderComposition', {
      'scenes': scenes,
      'output': output,
    });
    return r ?? false;
  }
}