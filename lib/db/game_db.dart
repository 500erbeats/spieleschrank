import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/game.dart';

/// Ordner für die Schachtel-Fotos (in main() einmal initialisieren)
late String imagesDir;

Future<void> initStorage() async {
  final dir = await getApplicationDocumentsDirectory();
  imagesDir = join(dir.path, 'images');
  await Directory(imagesDir).create(recursive: true);
}

File? imageFile(String? name) =>
    name == null ? null : File(join(imagesDir, name));

class GameDb {
  GameDb._();
  static final instance = GameDb._();
  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'spieleschrank.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (d, _) => d.execute('''
        CREATE TABLE games(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          imagePath TEXT,
          minPlayers INTEGER, maxPlayers INTEGER, durationMin INTEGER,
          complexity INTEGER, minAge INTEGER, types TEXT,
          lastPlayed INTEGER, favorite INTEGER DEFAULT 0,
          notes TEXT DEFAULT ''
        )'''),
      onUpgrade: (d, oldV, _) async {
        if (oldV < 2) {
          await d.execute("ALTER TABLE games ADD COLUMN notes TEXT DEFAULT ''");
        }
      },
    );
  }

  Future<List<Game>> all() async {
    final rows =
        await (await _database).query('games', orderBy: 'name COLLATE NOCASE');
    return rows.map(Game.fromMap).toList();
  }

  Future<void> save(Game g) async {
    final d = await _database;
    if (g.id == null) {
      await d.insert('games', g.toMap()..remove('id'));
    } else {
      await d.update('games', g.toMap(), where: 'id = ?', whereArgs: [g.id]);
    }
  }

  Future<void> delete(int id) async =>
      (await _database).delete('games', where: 'id = ?', whereArgs: [id]);
}
