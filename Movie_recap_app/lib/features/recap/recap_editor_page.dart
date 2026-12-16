import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../data/models/recap_project.dart';
import '../../data/models/scene.dart';
import '../../data/models/subtitle.dart';
import '../../data/services/app_state.dart';
import '../../data/services/ffmpeg_service.dart';
import '../../data/services/gemini_service.dart';
import '../../data/services/voice_service.dart';
import 'widgets/font_picker.dart';
import 'widgets/live_preview.dart';
import 'widgets/scene_trim_bar.dart';
import 'widgets/subtitle_editor.dart';
import 'widgets/timeline_editor.dart';
import 'widgets/transition_picker.dart';

class RecapEditorPage extends StatefulWidget {
  final RecapProject project;
  const RecapEditorPage({super.key, required this.project});

  @override
  State<RecapEditorPage> createState() => _RecapEditorPageState();
}

class _RecapEditorPageState extends State<RecapEditorPage> {
  static const _progressCh = EventChannel('recap/progress');
  StreamSubscription? _progressSub;
  double _renderProgress = 0;
  bool _rendering = false;
  bool _detecting = false;
  bool _aiBusy = false;

  late RecapProject p;
  int _selectedScene = 0;
  double _playhead = 0;

  @override
  void initState() {
    super.initState();
    p = widget.project;
    _progressSub = _progressCh.receiveBroadcastStream().listen((event) {
      if (!mounted) return;
      if (event is int) {
        setState(() => _renderProgress = event / 100.0);
      } else if (event is Map && event['done'] == true) {
        final ok = event['success'] == true;
        setState(() {
          _rendering = false;
          _renderProgress = ok ? 1.0 : 0.0;
        });
      }
    });

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted && p.subtitles.isEmpty) {
        _generateAI();
      }
    });
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E12),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  _TopAction(
                    icon: Icons.save_rounded,
                    label: 'Save',
                    onTap: _save,
                  ),
                  const SizedBox(width: 8),
                  _TopAction(
                    icon: Icons.movie_creation_rounded,
                    label: 'Render',
                    gradient: true,
                    onTap: _render,
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: LivePreview(
                project: p,
                playhead: _playhead,
                onTap: _onPreviewTap,
              ),
            ),
            if (p.scenes.isNotEmpty)
              SceneTrimBar(
                scene: p.scenes[_selectedScene.clamp(0, p.scenes.length - 1)],
                detecting: _detecting,
                onDetectSilence: _detectSilence,
                onAutoDelete2: () => _applyAutoDelete(2),
                onAutoDelete3: () => _applyAutoDelete(3),
                onAutoDelete5: () => _applyAutoDelete(5),
              ),
            Container(
              height: 90,
              color: const Color(0xFF14141A),
              child: TimelineEditor(
                project: p,
                playhead: _playhead,
                onSeek: (t) => setState(() => _playhead = t),
                onSceneSelect: (i) => setState(() => _selectedScene = i),
              ),
            ),
            if (p.editingSubtitle && p.subtitles.isNotEmpty)
              SizedBox(
                height: 140,
                child: SubtitleEditor(
                  subtitle: p.subtitles.first,
                  onChanged: (s) => setState(() => p.updateSubtitle(s)),
                ),
              ),
            Container(
              color: const Color(0xFF14141A),
              child: Column(
                children: [
                  FontPicker(
                    initialIndex: p.fontStyle,
                    onChanged: (i) => setState(() => p.fontStyle = i),
                  ),
                  TransitionPicker(
                    initialIndex: p.transition,
                    onChanged: (i) => setState(() => p.transition = i),
                  ),
                ],
              ),
            ),
            if (_rendering)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _renderProgress,
                        minHeight: 6,
                        backgroundColor: Colors.white10,
                        color: cs.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Rendering ${(_renderProgress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            _Toolbar(
              aiBusy: _aiBusy,
              onGenerateAI: _generateAI,
              onAddSubtitle: _addSubtitle,
              onPickLogo: _pickLogo,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _detectSilence() async {
    if (p.scenes.isEmpty) return;
    setState(() => _detecting = true);
    try {
      final silences = await FfmpegService.detectSilence(
        p.scenes[_selectedScene].src,
        noiseDb: -50,
        minDur: 2.0,
      );
      final newScenes = <Scene>[];
      for (final s in p.scenes) {
        newScenes.addAll(s.cutSilences(silences, minDur: 2.0));
      }
      setState(() {
        p.scenes = newScenes;
        if (_selectedScene >= p.scenes.length) _selectedScene = 0;
      });
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.silenceDetected)),
      );
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  void _applyAutoDelete(int seconds) {
    if (p.scenes.isEmpty) return;
    final scene = p.scenes[_selectedScene];
    setState(() {
      scene.duration =
          (scene.duration - seconds).clamp(0.5, scene.duration).toDouble();
    });
  }

  Future<void> _generateAI() async {
    if (_aiBusy) return;
    final state = context.read<AppState>();
    if (state.geminiKey == null || state.geminiKey!.isEmpty) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.apiKeyRequired)),
      );
      return;
    }
    setState(() => _aiBusy = true);
    try {
      final svc = GeminiService(key: state.geminiKey);
      final subs = await svc.generateRecap(title: p.movieTitle);
      if (!mounted) return;
      setState(() => p.subtitles = subs);

      int voiceCount = 0;
      for (final sub in subs) {
        final path = await VoiceService.synthesizeCached(
          sub.text,
          p.speakerId,
          geminiKey: state.geminiKey,
        );
        sub.audioPath = path;
        if (path.isNotEmpty) voiceCount++;
      }
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ ${subs.length} subtitles · $voiceCount voices ready',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ AI error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _render() async {
    if (p.scenes.isEmpty) return;
    setState(() {
      _rendering = true;
      _renderProgress = 0;
    });

    final state = context.read<AppState>();
    final chunkSeconds = state.chunkMinutes * 60;
    final tmp = await getTemporaryDirectory();
    final chunkOutputs = <String>[];

    try {
      double totalDur = p.scenes.fold(0.0, (a, s) => a + s.duration);
      int totalChunks = (totalDur / chunkSeconds).ceil();
      if (totalChunks < 1) totalChunks = 1;

      for (int c = 0; c < totalChunks; c++) {
        final startSec = c * chunkSeconds;
        final endSec = ((c + 1) * chunkSeconds).clamp(0.0, totalDur);
        if (startSec >= totalDur) break;

        final chunkDir = Directory('${tmp.path}/chunk_$c');
        if (!await chunkDir.exists()) await chunkDir.create(recursive: true);

        double cursor = 0;
        final chunkScenes = <Scene>[];
        for (final s in p.scenes) {
          final sStart = cursor;
          final sEnd = cursor + s.duration;
          if (sEnd > startSec && sStart < endSec) {
            final cropStart = (startSec - sStart).clamp(0.0, s.duration);
            final cropEnd = (endSec - sStart).clamp(0.0, s.duration);
            chunkScenes.add(Scene(
              src: s.src,
              start: s.start + cropStart,
              duration: cropEnd - cropStart,
            ));
          }
          cursor = sEnd;
        }
        if (chunkScenes.isEmpty) continue;

        final cuts = <String>[];
        for (int i = 0; i < chunkScenes.length; i++) {
          final s = chunkScenes[i];
          final out = '${chunkDir.path}/cut_$i.mp4';
          await FfmpegService.cutScene(s.src, s.start, s.duration, out);
          cuts.add(out);
        }

        final listFile = '${chunkDir.path}/concat.txt';
        await File(listFile).writeAsString(
          cuts.map((c) => "file '$c'").join('\n'),
        );
        final chunkVideo = '${chunkDir.path}/chunk.mp4';
        await FfmpegService.concatVideo(listFile, chunkVideo);

        final chunkSubs = p.subtitles
            .where((s) => s.audioPath != null && s.audioPath!.isNotEmpty)
            .toList();
        String mixed = chunkVideo;
        if (chunkSubs.isNotEmpty) {
          final audioList = '${chunkDir.path}/audio.txt';
          await File(audioList).writeAsString(
            chunkSubs.map((a) => "file '${a.audioPath}'").join('\n'),
          );
          final audioConcat = '${chunkDir.path}/audio.mp3';
          await FfmpegService.concatAudio(audioList, audioConcat);
          mixed = '${chunkDir.path}/mixed.mp4';
          await FfmpegService.muxAudioVideo(chunkVideo, audioConcat, mixed);
        }

        String watermarked = mixed;
        if (p.logoPath != null && await File(p.logoPath!).exists()) {
          watermarked = '${chunkDir.path}/watermarked.mp4';
          await FfmpegService.overlayWatermark(mixed, p.logoPath!, watermarked);
        }

        String withSubs = watermarked;
        if (chunkSubs.isNotEmpty) {
          final srt = '${chunkDir.path}/subs.srt';
          await File(srt).writeAsString(
            chunkSubs.map((s) => s.toSrt()).join('\n'),
          );
          withSubs = '${chunkDir.path}/with_subs.mp4';
          await FfmpegService.drawSubtitles(watermarked, srt, withSubs);
        }

        chunkOutputs.add(withSubs);
        setState(() => _renderProgress = (c + 1) / totalChunks * 0.9);
      }

      if (chunkOutputs.isEmpty) {
        if (mounted) setState(() => _rendering = false);
        return;
      }

      final finalListFile = '${tmp.path}/final_concat.txt';
      await File(finalListFile).writeAsString(
        chunkOutputs.map((c) => "file '$c'").join('\n'),
      );
      final output =
          '${tmp.path}/recap_${DateTime.now().millisecondsSinceEpoch}.mp4';

      if (chunkOutputs.length == 1) {
        await File(chunkOutputs.first).copy(output);
      } else {
        await FfmpegService.concatVideo(finalListFile, output);
      }

      setState(() => _renderProgress = 1.0);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() => _rendering = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n.renderDone}: $output')),
      );
    } catch (e) {
      if (mounted) setState(() => _rendering = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Render failed: $e')),
        );
      }
    }
  }

  void _onPreviewTap(TapDownDetails d) {
    setState(() => p.editingSubtitle = !p.editingSubtitle);
  }

  void _addSubtitle() {
    final last = p.subtitles.isEmpty ? Duration.zero : p.subtitles.last.end;
    setState(() {
      p.subtitles.add(Subtitle(
        index: p.subtitles.length + 1,
        start: last,
        end: last + const Duration(seconds: 3),
        text: 'New subtitle',
      ));
    });
  }

  Future<void> _pickLogo() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;
    setState(() => p.logoPath = path);
  }

  void _save() {
    context.read<AppState>().addProject(p);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.projectSaved)),
    );
  }
}

class _TopAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool gradient;
  final VoidCallback onTap;

  const _TopAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.gradient = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final bg = gradient ? primary : Colors.white.withOpacity(0.08);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  final bool aiBusy;
  final VoidCallback onGenerateAI;
  final VoidCallback onAddSubtitle;
  final VoidCallback onPickLogo;

  const _Toolbar({
    required this.aiBusy,
    required this.onGenerateAI,
    required this.onAddSubtitle,
    required this.onPickLogo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF14141A),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ToolBtn(
            icon: aiBusy
                ? Icons.hourglass_top_rounded
                : Icons.auto_awesome_rounded,
            label: aiBusy ? 'Generating...' : 'AI Script',
            onTap: aiBusy ? () {} : onGenerateAI,
            primary: true,
          ),
          _ToolBtn(
            icon: Icons.subtitles_rounded,
            label: 'Subtitle',
            onTap: onAddSubtitle,
          ),
          _ToolBtn(
            icon: Icons.image_rounded,
            label: 'Logo',
            onTap: onPickLogo,
          ),
        ],
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  const _ToolBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = primary
        ? Theme.of(context).colorScheme.primary
        : Colors.white.withOpacity(0.85);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c, size: 26),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: c, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
