import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/game.dart';
import '../util.dart';

/// Ordner für die Schachtel-Fotos (in main() einmal initialisieren)
late String imagesDir;

Future<void> initStorage() async {
  final dir = await getApplicationDocumentsDirectory();
  imagesDir = join(dir.path, 'images');
  await Directory(imagesDir).create(recursive: true);
}

File? imageFile(String? name) =>
    name == null ? null : File(join(imagesDir, name));

/// Ein gelöschtes Spiel samt Partien, damit "Rückgängig" alles wiederherstellt
class DeletedGame {
  final Game game;
  final List<DateTime> plays;
  DeletedGame(this.game, this.plays);
}

class GameDb {
  GameDb._();
  static final instance = GameDb._();
  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  static const _defaultTags = [
    'Karten',
    'Brett',
    'Pen & Paper',
    'Würfel',
    'Kooperation',
    'Reisespiel',
  ];

  Future<void> _createTagsAndPlays(Database d) async {
    await d.execute('''
      CREATE TABLE tags(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE
      )''');
    await d.execute('''
      CREATE TABLE plays(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        gameId INTEGER NOT NULL,
        date INTEGER NOT NULL
      )''');
    await d.execute('CREATE INDEX idx_plays_game ON plays(gameId)');
    // Die IDs 0..5 entsprechen den früheren festen Spielarten,
    // dadurch bleiben bestehende Spiele automatisch richtig zugeordnet.
    for (var i = 0; i < _defaultTags.length; i++) {
      await d.insert('tags', {'id': i, 'name': _defaultTags[i]});
    }
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'spieleschrank.db');
    return openDatabase(
      path,
      version: 3,
      onCreate: (d, _) async {
        await d.execute('''
          CREATE TABLE games(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            imagePath TEXT,
            minPlayers INTEGER, maxPlayers INTEGER, durationMin INTEGER,
            complexity INTEGER, minAge INTEGER, types TEXT,
            lastPlayed INTEGER, favorite INTEGER DEFAULT 0,
            notes TEXT DEFAULT ''
          )''');
        await _createTagsAndPlays(d);
      },
      onUpgrade: (d, oldV, _) async {
        if (oldV < 2) {
          await d.execute("ALTER TABLE games ADD COLUMN notes TEXT DEFAULT ''");
        }
        if (oldV < 3) {
          await _createTagsAndPlays(d);
          // bisheriges "zuletzt gespielt" wird zur ersten Partie
          await d.execute(
              'INSERT INTO plays(gameId, date) SELECT id, lastPlayed FROM games WHERE lastPlayed IS NOT NULL');
        }
      },
    );
  }

  // ------------------------------------------------------------ Spiele

  Future<List<Game>> all() async {
    final rows = await (await _database).rawQuery('''
      SELECT g.*,
        (SELECT MAX(date) FROM plays p WHERE p.gameId = g.id) AS lp,
        (SELECT COUNT(*) FROM plays p WHERE p.gameId = g.id) AS pc
      FROM games g
      ORDER BY g.name COLLATE NOCASE''');
    return rows.map(Game.fromMap).toList();
  }

  /// Gibt die ID des Spiels zurück
  Future<int> save(Game g) async {
    final d = await _database;
    if (g.id == null) {
      return d.insert('games', g.toMap()..remove('id'));
    }
    await d.update('games', g.toMap(), where: 'id = ?', whereArgs: [g.id]);
    return g.id!;
  }

  /// Löscht Spiel und Partien, gibt die gelöschten Partien-Daten zurück
  Future<List<DateTime>> delete(int id) async {
    final d = await _database;
    final rows = await d.query('plays',
        where: 'gameId = ?', whereArgs: [id], orderBy: 'date');
    final dates = rows
        .map((r) => DateTime.fromMillisecondsSinceEpoch(r['date'] as int))
        .toList();
    await d.delete('plays', where: 'gameId = ?', whereArgs: [id]);
    await d.delete('games', where: 'id = ?', whereArgs: [id]);
    return dates;
  }

  // ------------------------------------------------------------ Partien

  Future<void> addPlay(int gameId, DateTime date) async {
    final d = await _database;
    await d.insert('plays', {
      'gameId': gameId,
      'date': dateOnly(date).millisecondsSinceEpoch,
    });
  }

  Future<void> deletePlay(int id) async {
    final d = await _database;
    await d.delete('plays', where: 'id = ?', whereArgs: [id]);
  }

  Play _play(Map<String, Object?> r) => Play(
        r['id'] as int,
        r['gameId'] as int,
        DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
      );

  Future<List<Play>> playsFor(int gameId) async {
    final rows = await (await _database).query('plays',
        where: 'gameId = ?', whereArgs: [gameId], orderBy: 'date DESC, id DESC');
    return rows.map(_play).toList();
  }

  Future<List<Play>> allPlays() async {
    final rows =
        await (await _database).query('plays', orderBy: 'date DESC, id DESC');
    return rows.map(_play).toList();
  }

  // ------------------------------------------------------------ Tags

  Future<List<Tag>> allTags() async {
    final rows = await (await _database).query('tags', orderBy: 'id');
    return rows.map((r) => Tag(r['id'] as int, r['name'] as String)).toList();
  }

  Future<int> insertTag(String name) async {
    final d = await _database;
    return d.insert('tags', {'name': name});
  }

  Future<void> renameTag(int id, String name) async {
    final d = await _database;
    await d.update('tags', {'name': name}, where: 'id = ?', whereArgs: [id]);
  }

  /// Anzahl der Spiele, die dieses Tag tragen
  Future<int> gamesWithTag(int id) async {
    final d = await _database;
    final rows = await d.query('games', columns: ['types']);
    var n = 0;
    for (final r in rows) {
      final ids = ((r['types'] as String?) ?? '')
          .split(',')
          .map(int.tryParse)
          .whereType<int>();
      if (ids.contains(id)) n++;
    }
    return n;
  }

  /// Löscht das Tag und entfernt es von allen Spielen
  Future<void> deleteTag(int id) async {
    final d = await _database;
    final rows = await d.query('games', columns: ['id', 'types']);
    for (final r in rows) {
      final ids = ((r['types'] as String?) ?? '')
          .split(',')
          .map(int.tryParse)
          .whereType<int>()
          .toList();
      if (ids.remove(id)) {
        await d.update('games', {'types': ids.join(',')},
            where: 'id = ?', whereArgs: [r['id']]);
      }
    }
    await d.delete('tags', where: 'id = ?', whereArgs: [id]);
  }
}
