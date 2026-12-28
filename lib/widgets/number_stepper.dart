import 'package:flutter/material.dart';
import 'dialogs.dart';

/// Zeile mit Beschriftung, Minus, Zahl (antippen zum Eintippen) und Plus
class NumberStepper extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  /// Optionale Anzeige der Zahl, z. B. 13 -> "mehr als 12"
  final String Function(int)? format;

  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.format,
  });

  Future<void> _type(BuildContext context) async {
    final s = await promptText(
      context,
      title: label,
      initial: '$value',
      keyboard: TextInputType.number,
    );
    final n = int.tryParse((s ?? '').trim());
    if (n != null) onChanged(n.clamp(min, max).toInt());
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        InkWell(
          onTap: () => _type(context),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  format?.call(value) ?? '$value',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
