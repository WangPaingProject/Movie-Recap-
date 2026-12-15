import 'package:flutter/material.dart';
import '../../../data/models/subtitle.dart';

class SubtitleEditor extends StatelessWidget {
  final Subtitle subtitle;
  final ValueChanged<Subtitle> onChanged;

  const SubtitleEditor({
    super.key,
    required this.subtitle,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[900],
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Row(
            children: [
              _tool(Icons.format_bold),
              _tool(Icons.format_italic),
              _tool(Icons.format_align_center),
              _tool(Icons.color_lens),
              _tool(Icons.text_fields),
            ],
          ),
          Expanded(
            child: TextFormField(
              key: ValueKey(subtitle.index),
              initialValue: subtitle.text,
              maxLines: null,
              style: const TextStyle(color: Colors.white),
              onChanged: (v) => onChanged(subtitle..text = v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tool(IconData i) => IconButton(
        icon: Icon(i, color: Colors.white70, size: 20),
        onPressed: () {},
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
      );
}