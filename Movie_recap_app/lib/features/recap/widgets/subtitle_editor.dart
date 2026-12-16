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
      decoration: const BoxDecoration(
        color: Color(0xFF14141A),
        border: Border(
          top: BorderSide(color: Colors.white10, width: 1),
          bottom: BorderSide(color: Colors.white10, width: 1),
        ),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                const Icon(Icons.subtitles_rounded,
                    color: Color(0xFF3B82F6), size: 16),
                const SizedBox(width: 6),
                const Text(
                  'Subtitle Editor',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '#${subtitle.index}',
                    style: const TextStyle(
                      color: Color(0xFF3B82F6),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),

          // Toolbar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                _ToolBtn(icon: Icons.format_bold, label: 'B'),
                _ToolBtn(icon: Icons.format_italic, label: 'I'),
                _ToolBtn(icon: Icons.format_align_center, label: 'Align'),
                const SizedBox(width: 4),
                Container(width: 1, height: 20, color: Colors.white12),
                const SizedBox(width: 4),
                _ToolBtn(icon: Icons.color_lens_rounded, label: 'Color'),
                _ToolBtn(icon: Icons.text_fields_rounded, label: 'Size'),
                _ToolBtn(icon: Icons.format_size_rounded, label: 'Font'),
                const Spacer(),
                _ToolBtn(
                  icon: Icons.access_time_rounded,
                  label: '${subtitle.start.inSeconds}s-${subtitle.end.inSeconds}s',
                ),
              ],
            ),
          ),

          // Text area
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: TextFormField(
                key: ValueKey(subtitle.index),
                initialValue: subtitle.text,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.4,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write subtitle text...',
                  hintStyle: TextStyle(color: Colors.white38),
                ),
                onChanged: (v) => onChanged(subtitle..text = v),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ToolBtn({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 15),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
