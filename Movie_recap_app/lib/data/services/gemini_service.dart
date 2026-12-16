import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/subtitle.dart';
import 'srt_isolate.dart';

class GeminiService {
  final String? key;
  GeminiService({this.key});

  static const _sysPrompt = '''
You are a movie recap narrator. Output ONLY valid SRT format.
Rules:
- Never write sound tags like [music], [applause], [laughter].
- Keep each cue 8-14 words.
- Numbered cues with timestamps HH:MM:SS,mmm --> HH:MM:SS,mmm
''';

  Future<bool> ping() async {
    if (key == null || key!.isEmpty) return false;
    final m = GenerativeModel(
      model: 'gemini-3.5-flash-lite',
      apiKey: key!,
    );
    final r = await m.generateContent([
      Content.text('$_sysPrompt\n\nReply OK')
    ]);
    return r.text?.trim().toUpperCase().contains('OK') ?? false;
  }

  Future<List<Subtitle>> generateRecap({
    required String title,
    List<String> avoid = const ['[music]', '[applause]'],
  }) async {
    final m = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: key!,
    );
    final r = await m.generateContent([
      Content.text('$_sysPrompt\n\nWrite a recap of "$title". Avoid: ${avoid.join(", ")}')
    ]);
    final srt = r.text ?? '';
    return SrtIsolate.parse(srt);
  }
}
