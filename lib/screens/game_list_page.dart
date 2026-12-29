import 'package:flutter/material.dart';
import '../db/backup.dart';
import '../db/game_db.dart';
import '../models/game.dart';
import '../models/game_filter.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/filter_panel.dart';
import 'clock_page.dart';
import 'dice_page.dart';
import 'game_form_page.dart';
import 'info_page.dart';
import 'randomizer_page.dart';
import 'score_page.dart';
import 'stats_page.dart';
import 'tags_page.dart';

class GameListPage extends StatefulWidget {
  const GameListPage({super.key});
  @override
  State<GameListPage> createState() => _GameListPageState();
}

class _GameListPageState extends State<GameListPage> {
  List<Game> _games = [];
  String _query = '';
  final _filter = GameFilter();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final g = await GameDb.instance.all();
    if (mounted) setState(() => _games = g);
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load(); // Spiele, Tags oder Partien können sich geändert haben
  }

  Future<void> _openForm([Game? g]) async {
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(builder: (_) => GameFormPage(game: g)),
    );
    await _load();
    if (result is DeletedGame) _showUndo(result);
  }

  Future<void> _toggleFav(Game g) async {
    g.favorite = !g.favorite;
    await GameDb.instance.save(g);
    _load();
  }

  Future<void> _markPlayed(Game g) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Gespielt am',
    );
    if (picked == null) return;
    await GameDb.instance.addPlay(g.id!, picked);
    _load();
  }

  void _showUndo(DeletedGame d) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('„${d.game.name}“ gelöscht'),
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () async {
          final copy = Game.fromMap(d.game.toMap()..remove('id'));
          final id = await GameDb.instance.save(copy);
          for (final date in d.plays) {
            await GameDb.instance.addPlay(id, date);
          }
          _load();
        },
      ),
    ));
  }

  void _openFilter() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: pagePadding(ctx),
        child: FilterPanel(
          filter: _filter,
          onChanged: () => setState(() {}),
        ),
      ),
    );
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'stats':
        return _push(const StatsPage());
      case 'score':
        return _push(const ScorePage());
      case 'clock':
        return _push(const ClockPage());
      case 'dice':
        return _push(const DicePage());
      case 'tags':
        return _push(const TagsPage());
      case 'info':
        return _push(const InfoPage());
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (v == 'export') {
        await exportGames();
      } else if (v == 'import') {
        final r = await importGames();
        if (r == null) return;
        await _load();
        messenger.showSnackBar(SnackBar(
          content: Text('${r.added} neu, ${r.updated} aktualisiert'
              '${r.skipped > 0 ? ', ${r.skipped} übersprungen' : ''}'),
        ));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  String _lastPlayedText(Game g) {
    final d = g.lastPlayed;
    if (d == null) return 'Noch nie gespielt';
    final days = DateTime.now().difference(d).inDays;
    final String when;
    if (days <= 0) {
      when = 'Heute gespielt';
    } else if (days == 1) {
      when = 'Gestern gespielt';
    } else if (days < 60) {
      when = 'Vor $days Tagen gespielt';
    } else if (days < 730) {
      when = 'Vor ${(days / 30).round()} Monaten gespielt';
    } else {
      when = 'Vor ${(days / 365).floor()} Jahren gespielt';
    }
    return g.playCount > 1 ? '$when · ${g.playCount}×' : when;
  }

  String _snippet(String notes, String q) {
    final flat = notes.replaceAll(RegExp(r'\s+'), ' ');
    final i = flat.toLowerCase().indexOf(q);
    if (i < 0) return flat;
    final start = (i - 25).clamp(0, flat.length).toInt();
    final end = (i + q.length + 40).clamp(0, flat.length).toInt();
    return '${start > 0 ? '…' : ''}${flat.substring(start, end)}${end < flat.length ? '…' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final base = _games.where(_filter.matches).toList();
    final nameHits = q.isEmpty
        ? base
        : base.where((g) => g.name.toLowerCase().contains(q)).toList();
    final noteHits = q.isEmpty
        ? <Game>[]
        : base
            .where((g) =>
                !g.name.toLowerCase().contains(q) &&
                g.notes.toLowerCase().contains(q))
            .toList();
    final noteIds = noteHits.map((g) => g.id).toSet();
    final items = <Object>[
      ...nameHits,
      if (noteHits.isNotEmpty) 'Treffer in den Notizen',
      ...noteHits,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Spieleschrank'),
        flexibleSpace: const WoodBackground(),
        actions: [
          IconButton(
            icon: const Icon(Icons.casino),
            tooltip: 'Zufallsspiel',
            onPressed: () => _push(const RandomizerPage()),
          ),
          IconButton(
            icon: Badge(
              smallSize: 8,
              isLabelVisible: _filter.active,
              child: const Icon(Icons.tune),
            ),
            tooltip: 'Filter',
            onPressed: _openFilter,
          ),
          IconButton(
            icon: Icon(_filter.onlyFavs ? Icons.star : Icons.star_border),
            tooltip: 'Nur Favoriten',
            onPressed: () =>
                setState(() => _filter.onlyFavs = !_filter.onlyFavs),
          ),
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'stats', child: Text('Statistik')),
              PopupMenuItem(value: 'score', child: Text('Spieleblock')),
              PopupMenuItem(
                  value: 'clock', child: Text('Uhr (Timer & Stoppuhr)')),
              PopupMenuItem(value: 'dice', child: Text('Würfel')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'tags', child: Text('Tags verwalten')),
              PopupMenuItem(
                  value: 'export', child: Text('Exportieren / Teilen')),
              PopupMenuItem(value: 'import', child: Text('Importieren')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'info', child: Text('Info & Datenschutz')),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Spiel oder Notiz suchen',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          if (_filter.active)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.2),
              padding: const EdgeInsets.only(left: 16, right: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        'Filter aktiv: ${base.length} von ${_games.length} Spielen'),
                  ),
                  TextButton(
                    onPressed: () => setState(_filter.reset),
                    child: const Text('Zurücksetzen'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      _games.isEmpty
                          ? 'Noch keine Spiele.\nTipp auf + zum Anlegen.'
                          : 'Nichts gefunden.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: items.length + 1,
                    itemBuilder: (_, i) {
                      if (i == items.length) {
                        return Padding(
                          padding: EdgeInsets.fromLTRB(16, 16, 16,
                              96 + MediaQuery.viewPaddingOf(context).bottom),
                          child: const Center(child: VersionText()),
                        );
                      }
                      final it = items[i];
                      if (it is String) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text(it,
                              style: Theme.of(context).textTheme.titleSmall),
                        );
                      }
                      final g = it as Game;
                      return _tile(g, noteQuery: noteIds.contains(g.id) ? q : null);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Game g, {String? noteQuery}) {
    final img = imageFile(g.imagePath);
    final players = playersLabel(g.minPlayers, g.maxPlayers);
    final small = Theme.of(context).textTheme.bodySmall;

    return InkWell(
      onTap: () => _openForm(g),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 72,
                height: 72,
                child: Container(
                  color: Colors.black12,
                  child: img != null && img.existsSync()
                      ? Image.file(img, fit: BoxFit.contain)
                      : const Icon(Icons.casino, size: 32),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: '$players Spieler · ${g.durationMin} Min. · '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Icon(Icons.circle,
                            size: 10, color: g.complexity.color),
                      ),
                      TextSpan(text: ' ${g.complexity.label} · ab ${g.minAge}'),
                    ]),
                    style: small,
                  ),
                  Text(
                    _lastPlayedText(g),
                    style: small?.copyWith(
                        color: g.lastPlayed == null ? Colors.orange : null),
                  ),
                  if (noteQuery != null)
                    Text(
                      _snippet(g.notes, noteQuery),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: small?.copyWith(fontStyle: FontStyle.italic),
                    ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(g.favorite ? Icons.star : Icons.star_border,
                      color: g.favorite ? Colors.amber : null),
                  onPressed: () => _toggleFav(g),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.check_circle_outline),
                  tooltip: 'Gespielt',
                  onPressed: () => _markPlayed(g),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
