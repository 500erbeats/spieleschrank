import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../widgets/number_stepper.dart';

class DicePage extends StatefulWidget {
  const DicePage({super.key});
  @override
  State<DicePage> createState() => _DicePageState();
}

class _DicePageState extends State<DicePage> {
  static const _sidesOptions = [4, 6, 8, 10, 12, 20, 100];

  final _rnd = Random();
  int _count = 2;
  int _sides = 6;
  List<int> _values = [];
  Set<int> _locked = {};
  bool _rolling = false;

  void _reset({int? count, int? sides}) {
    setState(() {
      if (count != null) _count = count;
      if (sides != null) _sides = sides;
      _values = [];
      _locked = {};
    });
  }

  Future<void> _roll() async {
    if (_rolling) return;
    if (_values.length != _count) {
      _values = List.generate(_count, (_) => 1 + _rnd.nextInt(_sides));
      _locked = {};
    }
    setState(() => _rolling = true);
    for (var i = 0; i < 10; i++) {
      await Future.delayed(const Duration(milliseconds: 70));
      if (!mounted) return;
      setState(() {
        for (var j = 0; j < _count; j++) {
          if (!_locked.contains(j)) _values[j] = 1 + _rnd.nextInt(_sides);
        }
      });
      if (i % 3 == 0) HapticFeedback.selectionClick();
    }
    HapticFeedback.mediumImpact();
    if (mounted) setState(() => _rolling = false);
  }

  @override
  Widget build(BuildContext context) {
    final sum = _values.fold(0, (a, b) => a + b);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Würfel'),
        flexibleSpace: const WoodBackground(),
      ),
      body: ListView(
        padding: pagePadding(context),
        children: [
          NumberStepper(
            label: 'Anzahl Würfel',
            value: _count,
            min: 1,
            max: 12,
            onChanged: (v) => _reset(count: v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final s in _sidesOptions)
                ChoiceChip(
                  label: Text('W$s'),
                  selected: _sides == s,
                  onSelected: (_) => _reset(sides: s),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Wrap(
              spacing: 14,
              runSpacing: 14,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < _count; i++)
                  _Die(
                    value: i < _values.length ? _values[i] : null,
                    sides: _sides,
                    locked: _locked.contains(i),
                    onTap: _values.length == _count && !_rolling
                        ? () => setState(() {
                              _locked.contains(i)
                                  ? _locked.remove(i)
                                  : _locked.add(i);
                            })
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_values.length == _count && _count > 1)
            Center(
              child: Text(
                'Summe: $sum',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          const SizedBox(height: 24),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _rolling ? null : _roll,
              icon: const Icon(Icons.casino),
              label: const Text('Würfeln', style: TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tipp: Einen Würfel antippen, um ihn festzuhalten (zum Beispiel bei Kniffel). '
            'Festgehaltene Würfel werden beim nächsten Wurf nicht neu geworfen.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Die extends StatelessWidget {
  final int? value;
  final int sides;
  final bool locked;
  final VoidCallback? onTap;

  const _Die({
    required this.value,
    required this.sides,
    required this.locked,
    required this.onTap,
  });

  static const _pips = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final gold = Theme.of(context).colorScheme.secondary;
    final v = value;
    Widget face;
    if (v == null) {
      face = const Center(
          child: Text('?', style: TextStyle(fontSize: 30, color: Colors.black38)));
    } else if (sides == 6) {
      final on = _pips[v] ?? const <int>[];
      face = Padding(
        padding: const EdgeInsets.all(10),
        child: GridView.count(
          crossAxisCount: 3,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < 9; i++)
              Center(
                child: on.contains(i)
                    ? Container(
                        width: 13,
                        height: 13,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2B211A),
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
          ],
        ),
      );
    } else {
      face = Center(
        child: Text(
          '$v',
          style: TextStyle(
            fontSize: sides == 100 ? 26 : 32,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF2B211A),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          color: const Color(0xFFFBF6EC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: locked ? gold : Colors.black26,
            width: locked ? 4 : 1.5,
          ),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(child: face),
            if (locked)
              Positioned(
                right: 4,
                top: 4,
                child: Icon(Icons.lock, size: 16, color: gold),
              ),
          ],
        ),
      ),
    );
  }
}
