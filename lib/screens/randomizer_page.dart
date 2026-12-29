import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/game_db.dart';
import '../models/game.dart';
import '../models/game_filter.dart';
import '../theme.dart';
import '../widgets/filter_panel.dart';

class RandomizerPage extends StatefulWidget {
  const RandomizerPage({super.key});
  @override
  State<RandomizerPage> createState() => _RandomizerPageState();
}

class _RandomizerPageState extends State<RandomizerPage> {
  static const _itemExtent = 120.0;
  final _rnd = Random();
  final _ctrl = FixedExtentScrollController();
  final _filter = GameFilter();

  List<Game> _all = [];
  bool _preferOld = true;
  bool _spinning = false;
  Game? _selected; // das Spiel in der Mitte, auf das sich "Gespielt" bezieht
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final g = await GameDb.instance.all();
    if (mounted) setState(() => _all = g);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<Game> get _candidates => _all.where(_filter.matches).toList();

  /// Zufallswahl, auf Wunsch mit Bonus für lange nicht gespielte Spiele
  int _pickIndex(List<Game> list) {
    if (!_preferOld) return _rnd.nextInt(list.length);
    final now = DateTime.now();
    final weights = list.map((g) {
      if (g.lastPlayed == null) return 4.0;
      final days = now.difference(g.lastPlayed!).inDays;
      return 1.0 + (days / 30).clamp(0, 6).toDouble();
    }).toList();
    var r = _rnd.nextDouble() * weights.reduce((a, b) => a + b);
    for (var i = 0; i < weights.length; i++) {
      r -= weights[i];
      if (r <= 0) return i;
    }
    return list.length - 1;
  }

  void _select(Game g) {
    if (_selected?.id == g.id) return;
    setState(() {
      _selected = g;
      _marked = false;
    });
  }

  Future<void> _spin() async {
    final list = _candidates;
    if (list.isEmpty || _spinning) return;
    setState(() {
      _spinning = true;
      _selected = null;
      _marked = false;
    });
    final n = list.length;
    final target = _pickIndex(list);
    final current = _ctrl.hasClients ? _ctrl.selectedItem : 0;
    // mindestens ~3 volle Runden, dann exakt auf dem Gewinner landen
    final rounds = max(3, (24 / n).ceil());
    final base = current - (current % n);
    final to = base + rounds * n + target;
    await _ctrl.animateToItem(
      to,
      duration: Duration(milliseconds: 2800 + min(n, 20) * 60),
      curve: Curves.easeOutCubic,
    );
    HapticFeedback.heavyImpact();
    if (mounted) {
      setState(() {
        _spinning = false;
        _selected = list[target];
      });
    }
  }

  /// Tippt man ein sichtbares Spiel im Rad an, rückt es in die Mitte und ist ausgewählt
  void _centerOn(int i, List<Game> list) {
    if (_spinning || !_ctrl.hasClients) return;
    final n = list.length;
    final current = _ctrl.selectedItem;
    final base = current - (current % n);
    var best = base + i;
    for (final c in [base + i - n, base + i + n]) {
      if ((c - current).abs() < (best - current).abs()) best = c;
    }
    _select(list[i]);
    if (best != current) {
      _ctrl.animateToItem(best,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
  }

  Future<void> _markPlayed() async {
    final g = _selected;
    if (g == null || _marked) return;
    await GameDb.instance.addPlay(g.id!, DateTime.now());
    await _reload();
    if (!mounted) return;
    setState(() => _marked = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('„${g.name}“ als heute gespielt eingetragen')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _candidates;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Was spielen wir?'),
        flexibleSpace: const WoodBackground(),
      ),
      body: ListView(
        padding: pagePadding(context, extraBottom: 32),
        children: [
          _reel(list, scheme),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: list.isEmpty || _spinning ? null : _spin,
              icon: const Icon(Icons.casino),
              label: Text(
                list.isEmpty
                    ? 'Kein Spiel passt'
                    : _spinning
                        ? 'Dreht …'
                        : 'Drehen  (${list.length} passend)',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
          if (_selected != null) ...[
            const SizedBox(height: 12),
            Card(
              color: scheme.secondary.withValues(alpha: 0.25),
              child: ListTile(
                title: Text(_selected!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Ausgewählt – gespielt? Dann gleich abhaken.'),
                trailing: FilledButton.tonal(
                  onPressed: _marked ? null : _markPlayed,
                  child: Text(_marked ? 'Eingetragen' : 'Gespielt'),
                ),
              ),
            ),
          ] else if (list.isNotEmpty && !_spinning)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Tipp: Ein Spiel im Rad antippen oder das Rad wischen, um es auszuwählen.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 20),
          // "Zurücksetzen" sitzt im Panel ganz oben
          FilterPanel(filter: _filter, onChanged: () => setState(() {})),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Lange nicht gespielte bevorzugen'),
            value: _preferOld,
            onChanged: (v) => setState(() => _preferOld = v),
          ),
        ],
      ),
    );
  }

  Widget _reel(List<Game> list, ColorScheme scheme) {
    return Container(
      height: 3 * _itemExtent,
      decoration: BoxDecoration(
        color: const Color(0xFF3B2616),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.secondary, width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: list.isEmpty
          ? const Center(
              child: Text('Keine Spiele für diese Filter',
                  style: TextStyle(color: Colors.white70)))
          : Stack(
              children: [
                ListWheelScrollView.useDelegate(
                  key: ValueKey(list.map((g) => g.id).join(',')),
                  controller: _ctrl,
                  itemExtent: _itemExtent,
                  diameterRatio: 2.4,
                  perspective: 0.003,
                  physics: _spinning
                      ? const NeverScrollableScrollPhysics()
                      : const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (i) {
                    HapticFeedback.selectionClick();
                    if (!_spinning) _select(list[i % list.length]);
                  },
                  childDelegate: ListWheelChildLoopingListDelegate(
                    children: [
                      for (var i = 0; i < list.length; i++)
                        _ReelCard(
                          game: list[i],
                          onTap: () => _centerOn(i, list),
                        ),
                    ],
                  ),
                ),
                // Rahmen um das mittlere (ausgewählte) Spiel
                IgnorePointer(
                  child: Center(
                    child: Container(
                      height: _itemExtent,
                      decoration: BoxDecoration(
                        border: Border.symmetric(
                          horizontal:
                              BorderSide(color: scheme.secondary, width: 3),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ReelCard extends StatelessWidget {
  final Game game;
  final VoidCallback onTap;
  const _ReelCard({required this.game, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final img = imageFile(game.imagePath);
    final hasImg = img != null && img.existsSync();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              hasImg
                  ? Container(
                      color: const Color(0xFF2B1B10),
                      child: Image.file(img, fit: BoxFit.contain))
                  : Container(
                      color: const Color(0xFF7A4B2A),
                      child: const Icon(Icons.casino,
                          size: 40, color: Colors.white54)),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 8,
                child: Text(
                  game.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
