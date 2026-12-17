import 'dart:io';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import '../../../data/models/recap_project.dart';

class LivePreview extends StatefulWidget {
  final RecapProject project;
  final double playhead;
  final void Function(TapDownDetails) onTap;

  const LivePreview({
    super.key,
    required this.project,
    required this.playhead,
    required this.onTap,
  });

  @override
  State<LivePreview> createState() => _LivePreviewState();
}

class _LivePreviewState extends State<LivePreview> {
  VideoPlayerController? _controller;
  bool _ready = false;
  String? _lastPath;
  final AudioPlayer _voice = AudioPlayer();
  int? _lastSubIndex;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _initController() async {
    final src = widget.project.sourcePath;
    if (src.isEmpty || !File(src).existsSync()) return;

    if (_lastPath == src && _controller != null) return;
    _lastPath = src;

    try {
      await _controller?.dispose();
      final c = VideoPlayerController.file(File(src));
      _controller = c;
      await c.initialize();
      c.addListener(_onTick);
      if (!mounted) return;
      await c.seekTo(widget.project.playhead);
      setState(() => _ready = true);
    } catch (_) {
      _ready = false;
    }
  }

  @override
  void didUpdateWidget(covariant LivePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.sourcePath != widget.project.sourcePath) {
      _initController();
    }
    if (_ready && _controller != null) {
      final target = widget.project.playhead;
      if ((_controller!.value.position - target).abs() >
          const Duration(milliseconds: 500)) {
        _controller!.seekTo(target);
      }
    }
  }

  /// Keeps the project playhead in step with the video and plays the
  /// Burmese voice clip when a subtitle starts.
  void _onTick() {
    final c = _controller;
    if (c == null || !mounted) return;
    final proj = widget.project;
    proj.playhead = c.value.position;
    final hasVoice = proj.subtitles
        .any((s) => s.audioPath != null && s.audioPath!.isNotEmpty);
    c.setVolume(hasVoice ? 0.15 : 1.0);
    final active = proj.activeSubtitles;
    final cur = active.isEmpty ? null : active.first;
    if (cur?.index != _lastSubIndex) {
      _lastSubIndex = cur?.index;
      final path = cur?.audioPath;
      if (cur != null &&
          c.value.isPlaying &&
          path != null &&
          path.isNotEmpty &&
          File(path).existsSync()) {
        _voice.stop();
        _voice.play(DeviceFileSource(path));
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _voice.dispose();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() async {
    if (_controller == null || !_ready) return;
    if (_controller!.value.isPlaying) {
      await _voice.stop();
      await _controller!.pause();
      setState(() {});
    } else {
      await _controller!.play();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final subs = widget.project.activeSubtitles.isNotEmpty
        ? widget.project.activeSubtitles
        : widget.project.subtitles.take(1).toList();

    return GestureDetector(
      onTapDown: widget.onTap,
      child: Container(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Video layer
            if (_ready && _controller != null)
              Center(
                child: AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio,
                  child: VideoPlayer(_controller!),
                ),
              )
            else
              const Center(
                child: Icon(Icons.movie_rounded,
                    size: 80, color: Colors.white24),
              ),

            // Play/Pause button
            if (_ready)
              Center(
                child: GestureDetector(
                  onTap: _togglePlay,
                  child: AnimatedOpacity(
                    opacity: _controller?.value.isPlaying == true ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _controller?.value.isPlaying == true
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              ),

            // Subtitles
            ...subs.map(
              (s) => Positioned(
                left: 20,
                right: 20,
                bottom: 60,
                child: Text(
                  s.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                  ),
                ),
              ),
            ),

            // Logo watermark
            if (widget.project.logoPath != null &&
                File(widget.project.logoPath!).existsSync())
              Positioned(
                right: 12,
                top: 12,
                child: Image.file(
                    File(widget.project.logoPath!), width: 48),
              ),
          ],
        ),
      ),
    );
  }
}
