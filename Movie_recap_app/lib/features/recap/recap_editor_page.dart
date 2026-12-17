import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../../data/models/recap_project.dart';
import '../../data/models/scene.dart';
import '../../data/models/subtitle.dart';
import '../../data/services/app_state.dart';
import '../../data/services/ffmpeg_service.dart';
import '../../data/services/gemini_service.dart';
import '../../data/services/voice_service.dart';
import 'widgets/live_preview.dart';

const _bg = Color(0xFF0D0F1B);
const _panel = Color(0xFF171A2A);
const _blue = Color(0xFF2563EB);
const _purple = Color(0xFF8B5CF6);
const _orange = Color(0xFFF59E0B);

class RecapEditorPage extends StatefulWidget {
  final RecapProject project;
  final bool autoAI;
  final String sourceLang;
  const RecapEditorPage({
    super.key,
    required this.project,
    this.autoAI = false,
    this.sourceLang = 'English',
  });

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
  String _aiStatus = '';
  int _subIdx = 0;
  final AudioPlayer _player = AudioPlayer();

  late RecapProject p;
  int _selectedScene = 0;
  int _selectedTool = 0;
  double _playhead = 0;

  final _tools = [
    Icons.near_me,
    Icons.content_cut,
    Icons.delete_outline,
    Icons.text_fields,
    Icons.emoji_emotions_outlined,
    Icons.auto_awesome,
    Icons.swap_horiz_rounded,
    Icons.music_note,
    Icons.speed,
  ];

  final _toolLabels = [
    'Select',
    'Split',
    'Delete',
    'Text',
    'Sticker',
    'AI Script',
    'Transition',
    'Audio',
    'Speed',
  ];

  @override
  void initState() {
    super.initState();
    p = widget.project;
    if (widget.autoAI) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _generateAI());
    }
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
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: Column(
                children: [
                  Expanded(flex: 5, child: _videoPreview()),
                  _subtitlePanel(),
                  _toolbar(),
                  Expanded(flex: 3, child: _timeline()),
                  _bottomBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- TOP BAR ----------
  Widget _topBar() {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          const Expanded(
            child: Text(
              'Recap Project',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white24),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 36),
            ),
            onPressed: _save,
            icon: const Icon(Icons.save_rounded, size: 16),
            label: const Text('Save', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 36),
            ),
            onPressed: _render,
            icon: const Icon(Icons.upload_rounded, size: 16),
            label: const Text('Export', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  // ---------- VIDEO PREVIEW ----------
  Widget _videoPreview() {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: LivePreview(
                project: p,
                playhead: _playhead,
                onTap: (d) {},
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 14),
                Text(
                  '${_fmtTime(_playhead)} / ${_fmtTime(p.totalDuration)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {
                    setState(() => _playhead =
                        (_playhead - 5).clamp(0.0, p.totalDuration));
                  },
                  icon: const Icon(Icons.skip_previous_rounded,
                      color: Colors.white),
                ),
                IconButton(
                  onPressed: _togglePlay,
                  icon: const Icon(Icons.play_arrow_rounded,
                      size: 28, color: Colors.white),
                ),
                IconButton(
                  onPressed: () {
                    setState(() => _playhead =
                        (_playhead + 5).clamp(0.0, p.totalDuration));
                  },
                  icon: const Icon(Icons.skip_next_rounded,
                      color: Colors.white),
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('16:9',
                      style: TextStyle(color: Colors.white70, fontSize: 10)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _togglePlay() {
    setState(() {
      _playhead = (_playhead + 1).clamp(0.0, p.totalDuration);
    });
  }

  // ---------- SUBTITLE PANEL ----------
  Widget _subtitlePanel() {
    if (_subIdx >= p.subtitles.length) _subIdx = 0;
    final sub = p.subtitles.isNotEmpty ? p.subtitles[_subIdx] : null;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.subtitles_rounded, color: _blue, size: 16),
              const SizedBox(width: 6),
              const Text(
                'Subtitle',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (sub != null) ...[
                InkWell(
                  onTap: () => setState(() => _subIdx =
                      (_subIdx - 1).clamp(0, p.subtitles.length - 1)),
                  child: const Icon(Icons.chevron_left,
                      color: Colors.white70, size: 22),
                ),
                Text(
                  '${_subIdx + 1}/${p.subtitles.length}',
                  style: const TextStyle(color: _blue, fontSize: 11),
                ),
                InkWell(
                  onTap: () => setState(() => _subIdx =
                      (_subIdx + 1).clamp(0, p.subtitles.length - 1)),
                  child: const Icon(Icons.chevron_right,
                      color: Colors.white70, size: 22),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _playVoice(sub),
                  child: const Icon(Icons.play_circle_fill_rounded,
                      color: _orange, size: 26),
                ),
              ],
            ],
          ),
          if (_aiStatus.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_aiStatus,
                  style: const TextStyle(color: _orange, fontSize: 11)),
            ),
          const SizedBox(height: 8),
          if (sub == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Tap ✨ AI Script to generate subtitles',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextFormField(
                key: ValueKey('${_subIdx}_${p.subtitles.length}_${sub.audioPath ?? ""}'),
                initialValue: sub.text,
                maxLines: 2,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write subtitle...',
                  hintStyle: TextStyle(color: Colors.white38),
                ),
                onChanged: (v) => setState(() => sub.text = v),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _iconBtn(Icons.format_bold),
              _iconBtn(Icons.format_italic),
              _iconBtn(Icons.format_align_center),
              _iconBtn(Icons.color_lens_rounded),
              _iconBtn(Icons.text_fields_rounded),
            ],
          ),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(Icons.access_time_rounded,
                      size: 14, color: Colors.white54),
                  const SizedBox(width: 6),
                  Text(
                    '${_fmtTime(sub.start.inSeconds.toDouble())} → ${_fmtTime(sub.end.inSeconds.toDouble())}',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 11),
                  ),
                  const Spacer(),
                  if (sub.audioPath != null && sub.audioPath!.isNotEmpty)
                    const Row(
                      children: [
                        Icon(Icons.volume_up_rounded,
                            size: 14, color: _orange),
                        SizedBox(width: 3),
                        Text(
                          'Voice ready',
                          style: TextStyle(color: _orange, fontSize: 10),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Colors.white70, size: 16),
      ),
    );
  }

  // ---------- TOOLBAR ----------
  Widget _toolbar() {
    return Container(
      height: 72,
      color: _panel,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: _tools.length,
        itemBuilder: (c, i) {
          final active = _selectedTool == i;
          return GestureDetector(
            onTap: () => _onToolTap(i),
            child: Container(
              width: 70,
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: active ? _blue : Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_tools[i], size: 20, color: Colors.white),
                  const SizedBox(height: 4),
                  Text(
                    _toolLabels[i],
                    style: const TextStyle(fontSize: 9, color: Colors.white70),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _onToolTap(int i) {
    setState(() => _selectedTool = i);
    switch (i) {
      case 2:
        _applyAutoDelete(2);
        break;
      case 5:
        _generateAI();
        break;
      case 6:
        setState(() => p.transition = (p.transition + 1) % 4);
        break;
      case 7:
        _generateVoices();
        break;
      default:
        break;
    }
  }

  // ---------- TIMELINE ----------
  Widget _timeline() {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(6, (i) {
              final dur = p.totalDuration;
              final t = dur * (i / 5);
              return Text(
                _fmtTime(t),
                style: const TextStyle(color: Colors.white54, fontSize: 10),
              );
            }),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: Row(
              children: p.scenes.asMap().entries.map((e) {
                final idx = e.key;
                final scene = e.value;
                final flex = (scene.duration * 100).round().clamp(1, 100000);
                final active = _selectedScene == idx;
                return Expanded(
                  flex: flex,
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedScene = idx),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_blue, _purple],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: active
                            ? Border.all(color: Colors.white, width: 2)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Scene ${idx + 1}\n${scene.duration.toStringAsFixed(1)}s',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 18,
            child: Row(
              children: List.generate(
                p.subtitles.isEmpty ? 4 : p.subtitles.length,
                (i) => Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: _orange,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              activeTrackColor: const Color(0xFFEF4444),
              inactiveTrackColor: Colors.white12,
              thumbColor: const Color(0xFFEF4444),
              overlayColor: const Color(0xFFEF4444).withOpacity(0.2),
            ),
            child: Slider(
              value: _playhead.clamp(0.0, p.totalDuration),
              min: 0,
              max: p.totalDuration > 0 ? p.totalDuration : 84,
              onChanged: (v) => setState(() => _playhead = v),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- BOTTOM BAR ----------
  Widget _bottomBar() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(
        color: _panel,
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          Text(
            'Duration: ${_fmtTime(p.totalDuration)}',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const Spacer(),
          if (_rendering)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _renderProgress,
                    minHeight: 6,
                    backgroundColor: Colors.white10,
                    color: _blue,
                  ),
                ),
              ),
            )
          else
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: _save,
              icon: const Icon(Icons.save_rounded, size: 14),
              label: const Text('Save Draft', style: TextStyle(fontSize: 11)),
            ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: _render,
            icon: const Icon(Icons.upload_rounded, size: 14),
            label: const Text('Export Video', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  // ---------- ACTIONS ----------
  String _fmtTime(double sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).floor().toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _applyAutoDelete(int seconds) {
    if (p.scenes.isEmpty) return;
    final scene = p.scenes[_selectedScene];
    setState(() {
      scene.duration =
          (scene.duration - seconds).clamp(0.5, scene.duration).toDouble();
    });
  }

  void _snack(String m, {int sec = 5}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), duration: Duration(seconds: sec)),
    );
  }

  Future<void> _playVoice(Subtitle sub) async {
    final path = sub.audioPath;
    if (path == null || path.isEmpty || !File(path).existsSync()) {
      _snack('No voice yet — tap Audio (🎵) to generate voices');
      return;
    }
    await _player.stop();
    await _player.play(DeviceFileSource(path));
  }

  Future<void> _generateAI() async {
    if (_aiBusy) return;
    final state = context.read<AppState>();
    if (state.geminiKey == null || state.geminiKey!.isEmpty) {
      _snack('Set Gemini API key in Settings first');
      return;
    }

    setState(() {
      _aiBusy = true;
      _aiStatus = 'Extracting audio from video…';
    });
    try {
      final svc = GeminiService(key: state.geminiKey);
      final tmp = await getTemporaryDirectory();
      final dir = Directory('${tmp.path}/ai_audio');
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);

      // 1) Listen to the REAL video audio and translate it, 10-minute slices
      const segSec = 600.0;
      final total = p.totalDuration;
      final all = <Subtitle>[];
      for (double off = 0; off < total; off += segSec) {
        final len = math.min(segSec, total - off);
        final out = '${dir.path}/seg_${off.toInt()}.mp3';
        setState(() => _aiStatus =
            'Translating audio ${_fmtTime(off)} – ${_fmtTime(off + len)} …');
        final ok = await FfmpegService.extractAudio(p.sourcePath, off, len, out);
        if (!ok || !File(out).existsSync()) {
          throw 'Could not extract audio (does the video have a sound track?)';
        }
        all.addAll(await svc.translateAudioToBurmese(
          audioPath: out,
          offset: Duration(milliseconds: (off * 1000).round()),
          sourceLang: widget.sourceLang,
        ));
      }

      // 2) Nothing spoken -> fall back to a title-based recap
      List<Subtitle> subs = all;
      if (subs.isEmpty) {
        _snack('No speech found in the video — writing a recap from the title');
        subs = await svc.generateRecap(title: p.movieTitle);
      }
      if (!mounted) return;
      if (subs.isEmpty) {
        _snack('❌ No subtitles generated');
        return;
      }
      for (var i = 0; i < subs.length; i++) {
        subs[i].index = i + 1;
      }
      setState(() {
        p.subtitles = subs;
        _subIdx = 0;
      });

      // 3) Burmese voice for every subtitle
      int voiceCount = 0;
      String voiceError = '';
      for (var i = 0; i < subs.length; i++) {
        setState(() => _aiStatus = 'Generating voice ${i + 1}/${subs.length} …');
        final path = await VoiceService.synthesizeCached(
          subs[i].text,
          p.speakerId,
          geminiKey: state.geminiKey,
        );
        subs[i].audioPath = path;
        if (path.isNotEmpty) {
          voiceCount++;
        } else {
          voiceError = VoiceService.lastError;
        }
      }
      _snack(voiceCount == 0
          ? '⚠️ ${subs.length} subtitles · Voice failed: $voiceError'
          : '✅ ${subs.length} subtitles · $voiceCount voices ready');
    } catch (e) {
      _snack('❌ AI error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _aiBusy = false;
          _aiStatus = '';
        });
      }
    }
  }

  Future<void> _generateVoices() async {
    final state = context.read<AppState>();
    if (state.geminiKey == null || state.geminiKey!.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Set Gemini API key in Settings first')),
      );
      return;
    }
    String lastErr = '';
    int done = 0;
    for (final sub in p.subtitles) {
      if (sub.audioPath != null && sub.audioPath!.isNotEmpty) continue;
      final path = await VoiceService.synthesizeCached(
        sub.text,
        p.speakerId,
        geminiKey: state.geminiKey,
      );
      sub.audioPath = path;
      if (path.isNotEmpty) {
        done++;
      } else {
        lastErr = VoiceService.lastError;
      }
    }
    if (mounted) {
      setState(() {});
      if (done > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('🔊 $done voices generated')),
        );
      } else if (lastErr.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('⚠️ Voice failed: $lastErr')),
        );
      }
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

        // Subtitles that start inside this chunk, re-timed to chunk start
        final chunkSubs = p.subtitles.where((s) {
          final t = s.start.inMilliseconds / 1000.0;
          return t >= startSec && t < endSec;
        }).toList();
        final shifted = chunkSubs
            .map((s) => Subtitle(
                  index: s.index,
                  start: s.start - Duration(seconds: startSec.toInt()),
                  end: s.end - Duration(seconds: startSec.toInt()),
                  text: s.text,
                  audioPath: s.audioPath,
                ))
            .toList();
        final voiced = shifted
            .where((s) => s.audioPath != null && s.audioPath!.isNotEmpty)
            .toList();

        // Put every Burmese voice clip at its subtitle start time
        String mixed = chunkVideo;
        if (voiced.isNotEmpty) {
          // A voice that runs longer than its slot pushes the next one back
          final clips = <MapEntry<String, int>>[];
          int nextFree = 0;
          for (final s in voiced) {
            final at = math.max(s.start.inMilliseconds, nextFree);
            clips.add(MapEntry(s.audioPath!, at));
            nextFree = at + await VoiceService.wavDurationMs(s.audioPath!) + 150;
          }
          mixed = '${chunkDir.path}/mixed.mp4';
          var ok = await FfmpegService.mixVoiceover(chunkVideo, clips, mixed);
          if (!ok) {
            // video without an original sound track
            ok = await FfmpegService.mixVoiceover(chunkVideo, clips, mixed,
                keepOriginal: false);
          }
          if (!ok) throw 'Voice mixing failed';
        }

        String watermarked = mixed;
        if (p.logoPath != null && await File(p.logoPath!).exists()) {
          watermarked = '${chunkDir.path}/watermarked.mp4';
          await FfmpegService.overlayWatermark(mixed, p.logoPath!, watermarked);
        }

        String withSubs = watermarked;
        if (shifted.isNotEmpty) {
          final srt = '${chunkDir.path}/subs.srt';
          await File(srt).writeAsString(
            shifted.map((s) => s.toSrt()).join('\n'),
          );
          withSubs = '${chunkDir.path}/with_subs.mp4';
          final ok = await FfmpegService.drawSubtitles(watermarked, srt, withSubs,
              fontsDir: await _fontsDir());
          if (!ok) throw 'Burning subtitles failed';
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
      setState(() => _rendering = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ Render done: $output')),
      );
    } catch (e) {
      if (mounted) setState(() => _rendering = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Render failed: $e')),
        );
      }
    }
  }

  Future<String> _fontsDir() async {
    try {
      final data = await rootBundle.load('assets/fonts/NotoSansMyanmar-Regular.ttf');
      final tmp = await getTemporaryDirectory();
      final dir = Directory('${tmp.path}/fonts');
      await dir.create(recursive: true);
      await File('${dir.path}/NotoSansMyanmar-Regular.ttf').writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      return dir.path;
    } catch (_) {
      return '/system/fonts';
    }
  }

  void _save() {
    context.read<AppState>().addProject(p);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Project saved')),
    );
  }
}
