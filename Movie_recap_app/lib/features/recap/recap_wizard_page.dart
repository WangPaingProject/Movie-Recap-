import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter/material.dart';
import 'recap_editor_page.dart';
import '../../data/models/recap_project.dart';
import '../../data/models/scene.dart';

class RecapWizardPage extends StatefulWidget {
  const RecapWizardPage({super.key});

  @override
  State<RecapWizardPage> createState() => _RecapWizardPageState();
}

class _RecapWizardPageState extends State<RecapWizardPage> {
  int _step = 0;
  String? _videoPath;
  String _title = '';
  String _type = 'Movie Recap';
  String _langSource = 'English';
  int _speakerId = 0;
  bool _autoAI = true;
  final _titleCtrl = TextEditingController();

  // Myanmar speakers (4 types)
  static const _speakers = [
    ('Narrator Male\n(မြန်မာ)', Icons.record_voice_over_rounded),
    ('Narrator Female\n(မြန်မာ)', Icons.mic_rounded),
    ('Cinematic\n(မြန်မာ)', Icons.movie_filter_rounded),
    ('Energetic\n(မြန်မာ)', Icons.bolt_rounded),
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.video);
    if (r == null || r.files.isEmpty) return;
    final path = r.files.single.path;
    if (path == null) return;
    setState(() {
      _videoPath = path;
      if (_titleCtrl.text.isEmpty) {
        _title = r.files.single.name;
        _titleCtrl.text = _title;
      }
    });
  }

  Future<void> _create() async {
    if (_videoPath == null) return;
    // Read the real video length (was hard-coded to 60 seconds)
    double dur = 60;
    try {
      final c = VideoPlayerController.file(File(_videoPath!));
      await c.initialize();
      dur = c.value.duration.inMilliseconds / 1000.0;
      await c.dispose();
    } catch (_) {}
    final project = RecapProject(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      movieTitle: _titleCtrl.text.isEmpty ? 'Untitled' : _titleCtrl.text,
      sourcePath: _videoPath!,
      scenes: [Scene(src: _videoPath!, start: 0, duration: dur)],
      speakerId: _speakerId,
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => RecapEditorPage(
          project: project,
          autoAI: _autoAI,
          sourceLang: _langSource,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'New Recap Project',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.circle,
                            color: Colors.orangeAccent, size: 8),
                        const SizedBox(width: 4),
                        Text(
                          'Unsaved',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Step tabs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _StepTab(
                    num: 1,
                    label: 'Source',
                    active: _step == 0,
                    onTap: () => setState(() => _step = 0),
                  ),
                  const SizedBox(width: 8),
                  _StepTab(
                    num: 2,
                    label: 'AI & Voice',
                    active: _step == 1,
                    onTap: () => setState(() => _step = 1),
                  ),
                  const SizedBox(width: 8),
                  _StepTab(
                    num: 3,
                    label: 'Subtitles',
                    active: _step == 2,
                    onTap: () => setState(() => _step = 2),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Body
            Expanded(
              child: IndexedStack(
                index: _step,
                children: [
                  _SourceStep(
                    videoPath: _videoPath,
                    titleCtrl: _titleCtrl,
                    type: _type,
                    langSource: _langSource,
                    onPickVideo: _pickVideo,
                    onTypeChanged: (v) => setState(() => _type = v),
                    onLangChanged: (v) => setState(() => _langSource = v),
                  ),
                  _AiStep(
                    speakerId: _speakerId,
                    autoAI: _autoAI,
                    onSpeaker: (v) => setState(() => _speakerId = v),
                    onAuto: (v) => setState(() => _autoAI = v),
                  ),
                  _SubtitleStep(title: _title),
                ],
              ),
            ),

            // Footer buttons
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => setState(() => _step--),
                        child: const Text('Back'),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B82F6),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _step < 2
                          ? () => setState(() => _step++)
                          : _create,
                      child: Text(
                        _step < 2 ? 'Next' : 'Create Recap',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Step tab ---
class _StepTab extends StatelessWidget {
  final int num;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _StepTab({
    required this.num,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = active ? const Color(0xFF3B82F6) : Colors.white24;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? c.withOpacity(0.15) : Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.withOpacity(active ? 0.6 : 0.2)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? c : Colors.white24,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$num',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? Colors.white : Colors.white60,
                    fontSize: 11,
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Step 1: Source ---
class _SourceStep extends StatelessWidget {
  final String? videoPath;
  final TextEditingController titleCtrl;
  final String type;
  final String langSource;
  final VoidCallback onPickVideo;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<String> onLangChanged;

  const _SourceStep({
    required this.videoPath,
    required this.titleCtrl,
    required this.type,
    required this.langSource,
    required this.onPickVideo,
    required this.onTypeChanged,
    required this.onLangChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label('SOURCE'),
          const Text('Source',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: onPickVideo,
            child: Container(
              height: 160,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: videoPath != null
                        ? const Color(0xFF3B82F6)
                        : Colors.white24),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      videoPath != null
                          ? Icons.check_circle_rounded
                          : Icons.cloud_upload_rounded,
                      color: videoPath != null
                          ? const Color(0xFF3B82F6)
                          : Colors.white54,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      videoPath != null
                          ? 'Video selected'
                          : 'Drag & drop video file here',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Upload video',
                        style: TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'MP4, MOV, MKV, AVI',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _Label('Title'),
          TextField(
            controller: titleCtrl,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDeco('Movie or episode name'),
          ),
          const SizedBox(height: 16),
          _Label('Type'),
          DropdownButtonFormField<String>(
            value: type,
            dropdownColor: const Color(0xFF1A2235),
            style: const TextStyle(color: Colors.white),
            decoration: _inputDeco(null),
            items: const [
              DropdownMenuItem(value: 'Movie Recap', child: Text('Movie Recap')),
              DropdownMenuItem(
                  value: 'Short Drama', child: Text('Short Drama')),
              DropdownMenuItem(value: 'Anime', child: Text('Anime')),
              DropdownMenuItem(value: 'Drama', child: Text('Drama')),
            ],
            onChanged: (v) => onTypeChanged(v ?? 'Movie Recap'),
          ),
          const SizedBox(height: 16),
          _Label('Language (Source)'),
          DropdownButtonFormField<String>(
            value: langSource,
            dropdownColor: const Color(0xFF1A2235),
            style: const TextStyle(color: Colors.white),
            decoration: _inputDeco(null),
            items: const [
              DropdownMenuItem(value: 'English', child: Text('English')),
              DropdownMenuItem(value: 'Burmese', child: Text('Burmese')),
              DropdownMenuItem(value: 'Chinese', child: Text('Chinese')),
            ],
            onChanged: (v) => onLangChanged(v ?? 'English'),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// --- Step 2: AI & Voice ---
class _AiStep extends StatelessWidget {
  final int speakerId;
  final bool autoAI;
  final ValueChanged<int> onSpeaker;
  final ValueChanged<bool> onAuto;

  const _AiStep({
    required this.speakerId,
    required this.autoAI,
    required this.onSpeaker,
    required this.onAuto,
  });

  static const _speakers = [
    ('Narrator Male\n(မြန်မာ)', Icons.record_voice_over_rounded),
    ('Narrator Female\n(မြန်မာ)', Icons.mic_rounded),
    ('Cinematic\n(မြန်မာ)', Icons.movie_filter_rounded),
    ('Energetic\n(မြန်မာ)', Icons.bolt_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label('AI & VOICE'),
          const Text('Voice',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _speakers.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.9,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemBuilder: (c, i) {
              final s = _speakers[i];
              final sel = i == speakerId;
              return GestureDetector(
                onTap: () => onSpeaker(i),
                child: Container(
                  decoration: BoxDecoration(
                    color: sel
                        ? const Color(0xFF3B82F6).withOpacity(0.18)
                        : Colors.white.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sel
                          ? const Color(0xFF3B82F6)
                          : Colors.white24,
                      width: sel ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(s.$2,
                          color: sel
                              ? const Color(0xFF3B82F6)
                              : Colors.white60,
                          size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          s.$1,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                          style: TextStyle(
                            color: sel ? Colors.white : Colors.white70,
                            fontSize: 12,
                            fontWeight:
                                sel ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome_rounded,
                    color: Color(0xFF3B82F6), size: 20),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Auto-generate AI script + voice on open',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                Switch(
                  value: autoAI,
                  onChanged: onAuto,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- Step 3: Subtitles ---
class _SubtitleStep extends StatelessWidget {
  final String title;
  const _SubtitleStep({required this.title});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label('SUBTITLES'),
          const Text('Subtitles',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24),
            ),
            child: const Row(
              children: [
                Icon(Icons.subtitles_rounded,
                    color: Color(0xFF3B82F6)),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Subtitles will be auto-generated after you create the project.\nYou can edit them anytime in the editor.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: const Color(0xFF3B82F6).withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: Color(0xFF3B82F6)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Ready to create: $title',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- helpers ---
class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
            color: Colors.white54,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1),
      ),
    );
  }
}

InputDecoration _inputDeco(String? hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
    filled: true,
    fillColor: Colors.white.withOpacity(0.06),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );
}
