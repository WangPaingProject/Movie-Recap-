import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/subtitle.dart';
import 'srt_isolate.dart';

class GeminiService {
  final String? key;
  GeminiService({this.key});

  static const _sysPrompt = '''
You are a professional movie recap narrator.
CRITICAL RULES:
1. Output ONLY valid SRT subtitle format. NO explanations, NO markdown, NO code fences.
2. Never include sound tags like [music], [applause], [laughter].
3. Each cue must be 8-14 words.
4. Timestamps: HH:MM:SS,mmm --> HH:MM:SS,mmm
5. Generate at least 5 cues, spaced 3 seconds apart.
6. Start from 00:00:00,000.

Example format:
1
00:00:00,000 --> 00:00:03,000
The story begins in a quiet city.

2
00:00:03,000 --> 00:00:06,000
A young woman receives a mysterious call.
''';

  String _cleanTitle(String title) {
    // Remove #hashtags, episodes, brackets, file extensions
    var t = title
        .replaceAll(RegExp(r'#\S+'), '')
        .replaceAll(RegExp(r'\.(mp4|mov|mkv|avi)', caseSensitive: false), '')
        .replaceAll(RegExp(r'第\d+集'), '')
        .replaceAll(RegExp(r'[《》\[\]()]'), ' ')
        .replaceAll(RegExp(r'[_]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (t.length > 80) t = t.substring(0, 80);
    return t.isEmpty ? 'a short drama' : t;
  }

  Future<bool> ping() async {
    if (key == null || key!.isEmpty) return false;
    final m = GenerativeModel(
      model: 'gemini-3.5-flash-lite',
      apiKey: key!,
    );
    final r = await m.generateContent([
      Content.text('Reply with exactly: OK')
    ]);
    return r.text?.trim().toUpperCase().contains('OK') ?? false;
  }

  Future<List<Subtitle>> generateRecap({
    required String title,
    List<String> avoid = const ['[music]', '[applause]'],
  }) async {
    final clean = _cleanTitle(title);
    final m = GenerativeModel(
      model: 'gemini-3.5-flash-lite',
      apiKey: key!,
    );
    final r = await m.generateContent([
      Content.text(
        '$_sysPrompt\n\n'
        'Write a movie recap SRT for this story title: "$clean"\n'
        'Avoid: ${avoid.join(", ")}\n'
        'Output ONLY the SRT content. Start directly with "1".'
      )
    ]);
    var srt = r.text ?? '';

    // Strip markdown code fences if present
    srt = srt.replaceAll(RegExp(r'```[a-z]*'), '').replaceAll('```', '').trim();

    // Find first numeric cue and trim leading text
    final firstCue = RegExp(r'^\s*1\s*$', multiLine: true).firstMatch(srt);
    if (firstCue != null) {
      srt = srt.substring(firstCue.start).trim();
    }

    final subs = await SrtIsolate.parse(srt);

    // Fallback: if parsing failed, return a default cue
    if (subs.isEmpty) {
      return [
        Subtitle(
          index: 1,
          start: Duration.zero,
          end: const Duration(seconds: 4),
          text: 'Recap of $clean',
        ),
        Subtitle(
          index: 2,
          start: const Duration(seconds: 4),
          end: const Duration(seconds: 8),
          text: 'The story unfolds with unexpected twists.',
        ),
        Subtitle(
          index: 3,
          start: const Duration(seconds: 8),
          end: const Duration(seconds: 12),
          text: 'Watch the full recap to find out.',
        ),
      ];
    }
    return subs;
  }
}
