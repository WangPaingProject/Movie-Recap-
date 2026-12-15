import 'dart:io';
import 'package:flutter/material.dart';
import '../../../data/models/recap_project.dart';

class LivePreview extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: Colors.black),
          const Center(
            child: Icon(Icons.play_circle, size: 64, color: Colors.white24),
          ),
          ...project.activeSubtitles.map(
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
          if (project.logoPath != null && File(project.logoPath!).existsSync())
            Positioned(
              right: 12,
              top: 12,
              child: Image.file(File(project.logoPath!), width: 48),
            ),
        ],
      ),
    );
  }
}