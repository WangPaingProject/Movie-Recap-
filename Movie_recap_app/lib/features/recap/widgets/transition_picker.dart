import 'package:flutter/material.dart';

class TransitionPicker extends StatefulWidget {
  final int initialIndex;
  final ValueChanged<int> onChanged;

  const TransitionPicker({
    super.key,
    this.initialIndex = 0,
    required this.onChanged,
  });

  static const _transitions = [
    ('None', Icons.block),
    ('Fade In', Icons.gradient),
    ('Fade Out', Icons.opacity),
    ('Cross Fade', Icons.compare_arrows),
  ];

  @override
  State<TransitionPicker> createState() => _TransitionPickerState();
}

class _TransitionPickerState extends State<TransitionPicker> {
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
          child: Text('Transition',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        SizedBox(
          height: 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: TransitionPicker._transitions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (c, i) {
              final t = TransitionPicker._transitions[i];
              final sel = i == _selected;
              return GestureDetector(
                onTap: () {
                  setState(() => _selected = i);
                  widget.onChanged(i);
                },
                child: Container(
                  width: 90,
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
                      Icon(t.$2,
                          size: 28,
                          color: sel ? Colors.blue : Colors.white70),
                      const SizedBox(height: 4),
                      Text(t.$1,
                          style: const TextStyle(
                              fontSize: 10, color: Colors.white70)),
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
