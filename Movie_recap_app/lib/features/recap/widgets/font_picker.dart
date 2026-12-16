import 'package:flutter/material.dart';

class FontPicker extends StatefulWidget {
  final int initialIndex;
  final ValueChanged<int> onChanged;

  const FontPicker({super.key, this.initialIndex = 0, required this.onChanged});

  static const _fonts = [
    ('Roboto', FontWeight.normal, FontStyle.normal, 'Default'),
    ('Roboto', FontWeight.bold, FontStyle.normal, 'Bold Sans'),
    ('serif', FontWeight.normal, FontStyle.italic, 'Italic Serif'),
    ('monospace', FontWeight.normal, FontStyle.normal, 'Mono'),
  ];

  @override
  State<FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<FontPicker> {
  late int _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text('Font Style',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: FontPicker._fonts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (c, i) {
              final f = FontPicker._fonts[i];
              final sel = i == _selected;
              return GestureDetector(
                onTap: () {
                  setState(() => _selected = i);
                  widget.onChanged(i);
                },
                child: Container(
                  width: 110,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: sel ? Colors.blue : Colors.white24,
                      width: sel ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    color: sel ? Colors.blue.withOpacity(0.15) : Colors.white10,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Sample',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: f.$1,
                          fontWeight: f.$2,
                          fontStyle: f.$3,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        f.$4,
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
