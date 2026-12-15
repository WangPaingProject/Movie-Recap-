import 'package:flutter/material.dart';
import '../../../data/models/recap_project.dart';

class TimelineEditor extends StatelessWidget {
  final RecapProject project;
  final double playhead;
  final void Function(double) onSeek;
  final void Function(int) onSceneSelect;

  const TimelineEditor({
    super.key,
    required this.project,
    required this.playhead,
    required this.onSeek,
    required this.onSceneSelect,
  });

  @override
  Widget build(BuildContext context) {
    final total = project.totalDuration;
    return LayoutBuilder(
      builder: (c, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          onTapDown: (d) {
            if (total <= 0) return;
            final t = (d.localPosition.dx / width) * total;
            onSeek(t);
          },
          child: CustomPaint(
            painter: _TimelinePainter(project, playhead),
            size: Size(width, 90),
          ),
        );
      },
    );
  }
}

class _TimelinePainter extends CustomPainter {
  final RecapProject p;
  final double playhead;

  _TimelinePainter(this.p, this.playhead);

  @override
  void paint(Canvas canvas, Size size) {
    final total = p.totalDuration;
    if (total <= 0) return;

    // Scene track
    final scenePaint = Paint()..color = Colors.blue.shade400;
    double x = 0;
    for (final s in p.scenes) {
      final w = (s.duration / total) * size.width;
      canvas.drawRect(Rect.fromLTWH(x, 4, w - 2, 28), scenePaint);
      x += w;
    }

    // Subtitle track
    final subPaint = Paint()..color = Colors.amber;
    for (final sub in p.subtitles) {
      final sx = (sub.start.inMilliseconds / 1000) / total * size.width;
      final ex = (sub.end.inMilliseconds / 1000) / total * size.width;
      canvas.drawRect(
        Rect.fromLTWH(sx, 40, (ex - sx).clamp(2, size.width), 14),
        subPaint,
      );
    }

    // Playhead
    final px = (playhead / total) * size.width;
    canvas.drawLine(
      Offset(px, 0),
      Offset(px, size.height),
      Paint()
        ..color = Colors.red
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter old) => old.playhead != playhead;
}