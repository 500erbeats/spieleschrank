import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/game_db.dart';
import '../models/game.dart';
import '../theme.dart';

class RandomizerPage extends StatefulWidget {
  const RandomizerPage({super.key});
  @override
  State<RandomizerPage> createState() => _RandomizerPageState();
}

class _RandomizerPageState extends State<RandomizerPage> {
  static const _itemExtent = 120.0;
  final _rnd = Random();
  final _ctrl = FixedExtentScrollController();

  List<Game> _all = [];

  // Filter
  int? _players;                 // null = egal, 8 = "8+"
  double _maxDuration = 240;     // 240 = egal
  double _youngest = 0;          // 0 = egal
  final Set<Complexity> _cx = {};
  final Set<GameType> _types = {};
  bool _onlyFavs = false;
  bool _preferOld = true;

  bool _spinning = false;
  Game? _winner;

  static const _cxLabels = {
    Complexity.einfach: 'Einfach',
    Complexity.mittel: 'Mittel',
    Complexity.komplex: 'Komplex',
  };
  static const _typeLabels = {
    GameType.karten: 'Karten',
    GameType.brett: 'Brett',
    GameType.penAndPaper: 'Pen & Paper',
    GameType.wuerfel: 'Würfel',
  };

  @override
  void initState() {
    super.initState();
    GameDb.instance.all().then((g) {
      if (mounted) setState(() => _all = g);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<Game> get _candidates => _all.where((g) {
        if (_players != null) {
          final ok = _players == 8
              ? g.maxPlayers >= 8
              : g.minPlayers <= _players! && _players! <= g.maxPlayers;
          if (!ok) return false;
        }
        if (_maxDuration < 240 && g.durationMin > _maxDuration) return false;
        if (_youngest > 0 && g.minAge > _youngest) return false;
        if (_cx.isNotEmpty && !_cx.contains(g.complexity)) return false;
        if (_types.isNotEmpty && g.types.intersection(_types).isEmpty) {
          return false;
        }
        if (_onlyFavs && !g.favorite) return false;
        return true;
      }).toList();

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

  Future<void> _spin() async {
    final list = _candidates;
    if (list.isEmpty || _spinning) return;
    setState(() {
      _spinning = true;
      _winner = null;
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
        _winner = list[target];
      });
    }
  }

  Future<void> _markPlayed() async {
    final g = _winner;
    if (g == null) return;
    g.lastPlayed = DateTime.now();
    await GameDb.instance.save(g);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('„${g.name}“ als heute gespielt markiert')),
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
        padding: const EdgeInsets.all(16),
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
          if (_winner != null) ...[
            const SizedBox(height: 12),
            Card(
              color: scheme.secondary.withOpacity(0.25),
              child: ListTile(
                title: Text('Heute: ${_winner!.name}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Gespielt? Dann gleich abhaken.'),
                trailing: FilledButton.tonal(
                  onPressed: _markPlayed,
                  child: const Text('Gespielt'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text('Filter', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          _filters(),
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
                  physics: const NeverScrollableScrollPhysics(),
                  onSelectedItemChanged: (_) {
                    if (_spinning) HapticFeedback.selectionClick();
                  },
                  childDelegate: ListWheelChildLoopingListDelegate(
                    children: [for (final g in list) _ReelCard(game: g)],
                  ),
                ),
                // Gewinner-Rahmen in der Mitte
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

  Widget _filters() {
    String durLabel =
        _maxDuration >= 240 ? 'egal' : 'bis ${_maxDuration.round()} Min.';
    String ageLabel =
        _youngest == 0 ? 'egal' : '${_youngest.round()} Jahre';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Wie viele Spieler?'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Egal'),
              selected: _players == null,
              onSelected: (_) => setState(() => _players = null),
            ),
            for (var n = 1; n <= 8; n++)
              ChoiceChip(
                label: Text(n == 8 ? '8+' : '$n'),
                selected: _players == n,
                onSelected: (_) => setState(() => _players = n),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Spieldauer: $durLabel'),
        Slider(
          value: _maxDuration, min: 15, max: 240, divisions: 15,
          onChanged: (v) => setState(() => _maxDuration = v),
        ),
        Text('Jüngste Person: $ageLabel'),
        Slider(
          value: _youngest, min: 0, max: 18, divisions: 18,
          onChanged: (v) => setState(() => _youngest = v),
        ),
        const SizedBox(height: 8),
        const Text('Komplexität (leer = alle)'),
        Wrap(
          spacing: 8,
          children: [
            for (final c in Complexity.values)
              FilterChip(
                label: Text(_cxLabels[c]!),
                selected: _cx.contains(c),
                onSelected: (on) =>
                    setState(() => on ? _cx.add(c) : _cx.remove(c)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Spielart (leer = alle)'),
        Wrap(
          spacing: 8,
          children: [
            for (final t in GameType.values)
              FilterChip(
                label: Text(_typeLabels[t]!),
                selected: _types.contains(t),
                onSelected: (on) =>
                    setState(() => on ? _types.add(t) : _types.remove(t)),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Nur Favoriten'),
          value: _onlyFavs,
          onChanged: (v) => setState(() => _onlyFavs = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Lange nicht gespielte bevorzugen'),
          value: _preferOld,
          onChanged: (v) => setState(() => _preferOld = v),
        ),
        TextButton.icon(
          onPressed: () => setState(() {
            _players = null;
            _maxDuration = 240;
            _youngest = 0;
            _cx.clear();
            _types.clear();
            _onlyFavs = false;
          }),
          icon: const Icon(Icons.restart_alt),
          label: const Text('Filter zurücksetzen'),
        ),
      ],
    );
  }
}

class _ReelCard extends StatelessWidget {
  final Game game;
  const _ReelCard({required this.game});

  @override
  Widget build(BuildContext context) {
    final img = imageFile(game.imagePath);
    final hasImg = img != null && img.existsSync();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            hasImg
                ? Image.file(img, fit: BoxFit.cover)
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
              left: 12, right: 12, bottom: 8,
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
    );
  }
}