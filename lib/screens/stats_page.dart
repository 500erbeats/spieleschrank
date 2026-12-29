import 'package:flutter/material.dart';
import '../db/game_db.dart';
import '../models/game.dart';
import '../models/game_filter.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/filter_panel.dart';
import 'game_form_page.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  List<Game> _games = [];
  List<Play> _plays = [];
  final _filter = GameFilter();
  String _preset = 'month'; // month | year | all | custom
  DateTimeRange? _custom;
  bool _notPlayed = false;
  bool _sortByName = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final g = await GameDb.instance.all();
    final p = await GameDb.instance.allPlays();
    if (!mounted) return;
    setState(() {
      _games = g;
      _plays = p;
      _loading = false;
    });
  }

  /// Halboffenes Intervall [von, bis) oder null für "alle"
  (DateTime, DateTime)? _rangeFor(String preset) {
    final n = DateTime.now();
    switch (preset) {
      case 'month':
        return (DateTime(n.year, n.month), DateTime(n.year, n.month + 1));
      case 'year':
        return (DateTime(n.year), DateTime(n.year + 1));
      case 'custom':
        final c = _custom;
        if (c == null) return null;
        return (
          dateOnly(c.start),
          dateOnly(c.end).add(const Duration(days: 1)),
        );
      default:
        return null;
    }
  }

  /// Partien pro Spiel im gewählten Zeitraum (nur Spiele, die der Filter durchlässt)
  Map<int, List<DateTime>> _playsByGame(String preset) {
    final r = _rangeFor(preset);
    final ids = _games.where(_filter.matches).map((g) => g.id!).toSet();
    final m = <int, List<DateTime>>{};
    for (final p in _plays) {
      if (!ids.contains(p.gameId)) continue;
      if (r != null && (p.date.isBefore(r.$1) || !p.date.isBefore(r.$2))) {
        continue;
      }
      m.putIfAbsent(p.gameId, () => []).add(p.date);
    }
    return m;
  }

  int _total(String preset) =>
      _playsByGame(preset).values.fold(0, (a, l) => a + l.length);

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: _custom,
      helpText: 'Zeitraum wählen',
    );
    if (r == null) return;
    setState(() {
      _custom = r;
      _preset = 'custom';
    });
  }

  String get _rangeText {
    switch (_preset) {
      case 'month':
        return 'Diesen Monat';
      case 'year':
        return 'Dieses Jahr';
      case 'custom':
        final c = _custom;
        return c == null
            ? 'Zeitraum'
            : '${fmtDate(c.start)} – ${fmtDate(c.end)}';
      default:
        return 'Gesamt';
    }
  }

  @override
  Widget build(BuildContext context) {
    final byGame = _playsByGame(_preset);
    final filtered = _games.where(_filter.matches).toList();
    final List<Game> rows;
    int byName(Game a, Game b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (_notPlayed) {
      rows = filtered.where((g) => !byGame.containsKey(g.id)).toList();
      if (_sortByName) {
        rows.sort(byName);
      } else {
        // am längsten her zuerst, nie gespielte ganz vorn
        rows.sort((a, b) {
          final da = a.lastPlayed, db = b.lastPlayed;
          if (da == null && db == null) return byName(a, b);
          if (da == null) return -1;
          if (db == null) return 1;
          final c = da.compareTo(db);
          return c != 0 ? c : byName(a, b);
        });
      }
    } else {
      rows = filtered.where((g) => byGame.containsKey(g.id)).toList();
      if (_sortByName) {
        rows.sort(byName);
      } else {
        rows.sort((a, b) {
          final c = byGame[b.id]!.length.compareTo(byGame[a.id]!.length);
          return c != 0 ? c : byName(a, b);
        });
      }
    }
    final total = byGame.values.fold(0, (a, l) => a + l.length);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik'),
        flexibleSpace: const WoodBackground(),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: pagePadding(context),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Diesen Monat (${_total('month')})'),
                      selected: _preset == 'month',
                      onSelected: (_) => setState(() => _preset = 'month'),
                    ),
                    ChoiceChip(
                      label: Text('Dieses Jahr (${_total('year')})'),
                      selected: _preset == 'year',
                      onSelected: (_) => setState(() => _preset = 'year'),
                    ),
                    ChoiceChip(
                      label: Text('Gesamt (${_total('all')})'),
                      selected: _preset == 'all',
                      onSelected: (_) => setState(() => _preset = 'all'),
                    ),
                    ChoiceChip(
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(_preset == 'custom' && _custom != null
                          ? '${fmtDate(_custom!.start)} – ${fmtDate(_custom!.end)} ($total)'
                          : 'Zeitraum wählen'),
                      selected: _preset == 'custom',
                      onSelected: (_) => _pickRange(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Gespielt')),
                    ButtonSegment(value: true, label: Text('Nicht gespielt')),
                  ],
                  selected: {_notPlayed},
                  onSelectionChanged: (s) =>
                      setState(() => _notPlayed = s.first),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Sortieren:'),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: Text(_notPlayed ? 'Am längsten her' : 'Anzahl'),
                      selected: !_sortByName,
                      onSelected: (_) => setState(() => _sortByName = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Name'),
                      selected: _sortByName,
                      onSelected: (_) => setState(() => _sortByName = true),
                    ),
                  ],
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('Filter${_filter.active ? ' (aktiv)' : ''}'),
                  children: [
                    FilterPanel(
                      filter: _filter,
                      showNeverPlayed: false,
                      onChanged: () => setState(() {}),
                    ),
                  ],
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _notPlayed
                        ? '$_rangeText: ${rows.length} Spiele nicht gespielt'
                        : '$_rangeText: $total Partien · ${rows.length} verschiedene Spiele',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Keine Einträge in diesem Zeitraum.')),
                  ),
                for (final g in rows) _row(g, byGame[g.id] ?? const []),
              ],
            ),
    );
  }

  Widget _row(Game g, List<DateTime> dates) {
    final img = imageFile(g.imagePath);
    final sorted = [...dates]..sort((a, b) => b.compareTo(a));
    final shown = sorted.take(6).map(fmtDate).join(', ');
    final subtitle = _notPlayed
        ? (g.lastPlayed == null
            ? 'Noch nie gespielt'
            : 'Zuletzt gespielt: ${fmtDate(g.lastPlayed!)}')
        : '$shown${sorted.length > 6 ? ' …' : ''}';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () async {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => GameFormPage(game: g)));
        _load();
      },
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 48,
          height: 48,
          color: Colors.black12,
          child: img != null && img.existsSync()
              ? Image.file(img, fit: BoxFit.contain)
              : const Icon(Icons.casino),
        ),
      ),
      title: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: _notPlayed
          ? null
          : Text('${dates.length}×',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
    );
  }
}
