import 'package:flutter/material.dart';
import '../../../data/models/scene.dart';

class SceneTrimBar extends StatelessWidget {
  final Scene scene;
  final VoidCallback onDetectSilence;
  final VoidCallback onAutoDelete2;
  final VoidCallback onAutoDelete3;
  final VoidCallback onAutoDelete5;
  final bool detecting;

  const SceneTrimBar({
    super.key,
    required this.scene,
    required this.onDetectSilence,
    required this.onAutoDelete2,
    required this.onAutoDelete3,
    required this.onAutoDelete5,
    this.detecting = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      color: Colors.grey[900],
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Text(
              'Scene: ${scene.duration.toStringAsFixed(1)}s',
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(width: 12),
            if (detecting)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              _chip('Detect Silence', onDetectSilence),
            _chip('2s', onAutoDelete2),
            _chip('3s', onAutoDelete3),
            _chip('5s', onAutoDelete5),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: ActionChip(
          label: Text(label, style: const TextStyle(fontSize: 11)),
          onPressed: onTap,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      );
}