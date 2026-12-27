import 'package:flutter/material.dart';
import '../db/backup.dart';
import '../db/game_db.dart';
import '../models/game.dart';
import '../theme.dart';
import 'game_form_page.dart';
import 'randomizer_page.dart';
import 'info_page.dart';

class GameListPage extends StatefulWidget {
  const GameListPage({super.key});
  @override
  State<GameListPage> createState() => _GameListPageState();
}

class _GameListPageState extends State<GameListPage> {
  List<Game> _games = [];
  String _query = '';
  bool _onlyFavs = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final g = await GameDb.instance.all();
    if (mounted) setState(() => _games = g);
  }

  Future<void> _openForm([Game? g]) async {
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(builder: (_) => GameFormPage(game: g)),
    );
    if (result == null) return;
    await _load();
    if (result is Game) _showUndo(result);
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
    g.lastPlayed = picked;
    await GameDb.instance.save(g);
    _load();
  }

  void _showUndo(Game g) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('„${g.name}“ gelöscht'),
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () async {
          await GameDb.instance.save(Game.fromMap(g.toMap()..remove('id')));
          _load();
        },
      ),
    ));
  }

  Future<void> _menu(String v) async {
    if (v == 'info') {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const InfoPage()));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (v == 'export') {
        await exportGames();
      } else {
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

  String _lastPlayedText(DateTime? d) {
    if (d == null) return 'Noch nie gespielt';
    final days = DateTime.now().difference(d).inDays;
    if (days <= 0) return 'Heute gespielt';
    if (days == 1) return 'Gestern gespielt';
    if (days < 60) return 'Vor $days Tagen gespielt';
    if (days < 730) return 'Vor ${(days / 30).round()} Monaten gespielt';
    return 'Vor ${(days / 365).floor()} Jahren gespielt';
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final shown = _games
        .where((g) => g.name.toLowerCase().contains(q))
        .where((g) => !_onlyFavs || g.favorite)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Spieleschrank'),
        flexibleSpace: const WoodBackground(),
        actions: [
          IconButton(
            icon: const Icon(Icons.casino),
            tooltip: 'Zufallsspiel',
            onPressed: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RandomizerPage()));
              _load(); // falls dort "gespielt" markiert wurde
            },
          ),
          IconButton(
            icon: Icon(_onlyFavs ? Icons.star : Icons.star_border),
            tooltip: 'Nur Favoriten',
            onPressed: () => setState(() => _onlyFavs = !_onlyFavs),
          ),
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'export', child: Text('Exportieren / Teilen')),
              PopupMenuItem(value: 'import', child: Text('Importieren')),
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
                hintText: 'Spiel suchen',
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
      body: shown.isEmpty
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
              itemCount: shown.length + 1,
              itemBuilder: (_, i) => i < shown.length
                  ? _tile(shown[i])
                  : const Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 96),
                      child: Center(child: VersionText()),
                    ),
            ),
    );
  }

  Widget _tile(Game g) {
    final img = imageFile(g.imagePath);
    final players = g.minPlayers == g.maxPlayers
        ? '${g.minPlayers}'
        : '${g.minPlayers}–${g.maxPlayers}';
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
                      TextSpan(text: '$players Spieler · ${g.durationMin} Min. · '),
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
                    _lastPlayedText(g.lastPlayed),
                    style: small?.copyWith(
                        color: g.lastPlayed == null ? Colors.orange : null),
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
