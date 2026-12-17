import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/subtitle.dart';
import 'srt_isolate.dart';

class GeminiService {
  final String? key;
  GeminiService({this.key});

  static const _sysPrompt = '''
You are a professional movie recap narrator for Myanmar audience.
CRITICAL RULES:
1. Output ONLY valid SRT subtitle format. NO explanations, NO markdown, NO code fences.
2. Never include sound tags like [music], [applause], [laughter].
3. Each cue must be 8-14 words.
4. Timestamps: HH:MM:SS,mmm --> HH:MM:SS,mmm
5. Generate at least 5 cues, spaced 3 seconds apart.
6. Start from 00:00:00,000.
7. Write the recap in BURMESE (Myanmar) language.
8. If the story title is Chinese/English, translate the meaning into Burmese.
9. Keep character names as-is.

Example format:
1
00:00:00,000 --> 00:00:03,000
ဒီဇာတ်လမ်းက ချစ်ခြင်းမေတ္တာအကြောင်း ဖြစ်ပါတယ်။

2
00:00:03,000 --> 00:00:06,000
မိန်းကလေးတစ်ယောက် ဖုန်းဝင်လာတဲ့အခါ...
''';

  String _cleanTitle(String title) {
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

  /// Listens to a real audio clip, transcribes it and translates it to Burmese.
  /// Returned timestamps are shifted by [offset] so clips can be merged.
  Future<List<Subtitle>> translateAudioToBurmese({
    required String audioPath,
    required Duration offset,
    String sourceLang = 'English',
  }) async {
    final bytes = await File(audioPath).readAsBytes();
    final m = GenerativeModel(model: 'gemini-3.5-flash-lite', apiKey: key!);
    final prompt =
        'Listen to this audio. The spoken language is $sourceLang (auto-detect if wrong).\n'
        'Transcribe what is said and TRANSLATE it into natural spoken BURMESE (Myanmar).\n'
        'Output ONLY valid SRT. No explanations, no markdown, no code fences.\n'
        'Rules:\n'
        '- Timestamps (HH:MM:SS,mmm) are relative to the start of THIS clip and must match when the words are really spoken.\n'
        '- Each cue 2-10 seconds, one or two short Burmese sentences.\n'
        '- Ignore music, noise and sound tags like [music]. Keep character names as-is.\n'
        '- If there is no speech at all, output nothing.';
    final r = await m.generateContent([
      Content.multi([DataPart('audio/mpeg', bytes), TextPart(prompt)])
    ]);
    var srt = (r.text ?? '').replaceAll(RegExp(r'```[a-z]*'), '').trim();
    final subs = await SrtIsolate.parse(srt);
    for (final s in subs) {
      s.start += offset;
      s.end += offset;
    }
    return subs;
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

    // Fallback: if parsing failed, return default Burmese cues
    if (subs.isEmpty) {
      return [
        Subtitle(
          index: 1,
          start: Duration.zero,
          end: const Duration(seconds: 4),
          text: 'ဒီဇာတ်လမ်းရဲ့ အကျဉ်းချုပ်ကို စတင်လိုက်ရအောင်။',
        ),
        Subtitle(
          index: 2,
          start: const Duration(seconds: 4),
          end: const Duration(seconds: 8),
          text: 'ဇာတ်ကောင်တွေရဲ့ ခံစားချက်တွေက ရှုပ်ထွေးလှပါတယ်။',
        ),
        Subtitle(
          index: 3,
          start: const Duration(seconds: 8),
          end: const Duration(seconds: 12),
          text: 'နောက်ဆုံးမှာတော့ အမှန်တရားကို သိလာရပါတယ်။',
        ),
      ];
    }
    return subs;
  }
}
