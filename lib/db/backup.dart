import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/game.dart';
import '../util.dart';
import 'game_db.dart';
import 'tag_store.dart';

const _header = [
  'Name',
  'Spieler_von',
  'Spieler_bis',
  'Dauer_Min',
  'Komplexitaet',
  'Alter',
  'Tags',
  'Zuletzt_gespielt',
  'Gespielt_am',
  'Favorit',
  'Bild',
  'Notizen',
];

String _esc(String s) =>
    (s.contains(';') || s.contains('"') || s.contains('\n') || s.contains('\r'))
        ? '"${s.replaceAll('"', '""')}"'
        : s;

// ---------------------------------------------------------------- Export

Future<void> exportGames() async {
  final games = await GameDb.instance.all();
  final plays = await GameDb.instance.allPlays();
  final playsByGame = <int, List<DateTime>>{};
  for (final pl in plays) {
    playsByGame.putIfAbsent(pl.gameId, () => []).add(pl.date);
  }

  final lines = <String>[_header.join(';')];
  final arch = Archive();

  for (final g in games) {
    String img = '';
    final f = imageFile(g.imagePath);
    if (f != null && f.existsSync()) {
      img = g.imagePath!;
      final bytes = await f.readAsBytes();
      arch.addFile(ArchiveFile('images/$img', bytes.length, bytes));
    }
    final dates = (playsByGame[g.id] ?? [])..sort();
    final tagNames = (g.tags.toList()..sort())
        .map(TagStore.instance.nameOf)
        .join(', ');
    final cells = [
      g.name,
      '${g.minPlayers.clamp(1, 12)}',
      g.maxPlayers > 12 ? 'mehr als 12' : '${g.maxPlayers}',
      '${g.durationMin}',
      g.complexity.label.toLowerCase(),
      '${g.minAge}',
      tagNames,
      g.lastPlayed == null ? '' : isoDate(g.lastPlayed!),
      dates.map(isoDate).join(', '),
      g.favorite ? 'ja' : 'nein',
      img,
      g.notes,
    ];
    lines.add(cells.map(_esc).join(';'));
  }

  // BOM + Semikolon, damit deutsches Excel Umlaute und Spalten richtig öffnet
  final csv = utf8.encode('\uFEFF${lines.join('\r\n')}\r\n');
  arch.addFile(ArchiveFile('spiele.csv', csv.length, csv));

  final zip = ZipEncoder().encode(arch) as List<int>;
  final dir = await getTemporaryDirectory();
  final path = p.join(dir.path, 'spieleschrank_${isoDate(DateTime.now())}.zip');
  await File(path).writeAsBytes(zip);

  await SharePlus.instance.share(
    ShareParams(files: [XFile(path)], subject: 'Spieleschrank'),
  );
}

// ---------------------------------------------------------------- Import

class ImportResult {
  int added = 0, updated = 0, skipped = 0;
}

List<List<String>> _parseCsv(String text, String d) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQ = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inQ) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQ = false;
        }
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      inQ = true;
    } else if (c == d) {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows.where((r) => r.any((c) => c.trim().isNotEmpty)).toList();
}

DateTime? _parseDate(String s) {
  s = s.trim();
  if (s.isEmpty) return null;
  final iso = DateTime.tryParse(s);
  if (iso != null) return iso;
  // Excel (deutsch) macht gern 21.12.2026 daraus
  final m = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(s);
  if (m != null) {
    return DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  }
  return null;
}

List<DateTime> _parseDates(String s) =>
    s.split(RegExp(r'[,|\s]+')).map(_parseDate).whereType<DateTime>().toList();

/// "mehr als 12", "12+" oder "> 12" werden zu 13, alles über 12 ebenfalls
int? _parsePlayers(String s) {
  final t = s.trim().toLowerCase();
  if (t.isEmpty) return null;
  if (t.contains('mehr') || t.contains('+') || t.contains('>')) return 13;
  final n = int.tryParse(t);
  if (n == null) return null;
  return n > 12 ? 13 : n;
}

Complexity _parseCx(String s, Complexity def) {
  final t = s.trim().toLowerCase();
  if (t.isEmpty) return def;
  if (t.startsWith('locker') || t.startsWith('einfach') || t.startsWith('gr')) {
    return Complexity.locker;
  }
  if (t.startsWith('familie') ||
      t.startsWith('mittel') ||
      t.startsWith('gelb')) {
    return Complexity.familie;
  }
  if (t.startsWith('kenner') ||
      t.startsWith('komplex') ||
      t.startsWith('schwer') ||
      t.startsWith('rot')) {
    return Complexity.kenner;
  }
  if (t.startsWith('experte') || t.startsWith('schwarz')) {
    return Complexity.experte;
  }
  return def;
}

String _legacyTag(String t) {
  final l = t.toLowerCase();
  if (l == 'pen and paper') return 'Pen & Paper';
  if (l == 'wuerfel' || l == 'wurfel') return 'Würfel';
  return t;
}

/// Wandelt "Karten, Brett, Neues Tag" in Tag-IDs um. Unbekannte Tags werden angelegt.
Future<Set<int>> _resolveTags(String s) async {
  final ids = <int>{};
  for (final raw in s.split(RegExp(r'[,|]'))) {
    final name = _legacyTag(raw.trim());
    if (name.isEmpty) continue;
    final id = await TagStore.instance.add(name);
    if (id != null) ids.add(id);
  }
  return ids;
}

/// Gibt null zurück, wenn der Dialog abgebrochen wurde.
Future<ImportResult?> importGames() async {
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['zip', 'csv'],
  );
  if (picked.isEmpty) return null; // abgebrochen
  final file = picked.first;
  final bytes = await File(file.path!).readAsBytes();

  String csvText;
  final images = <String, List<int>>{}; // Dateiname -> Bytes

  if (file.name.toLowerCase().endsWith('.zip')) {
    final arch = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? csvFile;
    for (final f in arch) {
      if (!f.isFile) continue;
      final n = f.name.replaceAll('\\', '/');
      if (n.contains('__MACOSX') || p.basename(n).startsWith('.')) continue;
      final low = n.toLowerCase();
      if (low.endsWith('.csv')) {
        csvFile ??= f;
      } else if (low.endsWith('.jpg') ||
          low.endsWith('.jpeg') ||
          low.endsWith('.png') ||
          low.endsWith('.webp')) {
        images[p.basename(n)] = f.content as List<int>;
      }
    }
    if (csvFile == null) throw 'Keine CSV-Datei im ZIP gefunden';
    csvText = utf8.decode(csvFile.content as List<int>, allowMalformed: true);
  } else {
    csvText = utf8.decode(bytes, allowMalformed: true);
  }

  if (csvText.startsWith('\uFEFF')) csvText = csvText.substring(1);
  final firstLine = csvText.split(RegExp(r'[\r\n]')).first;
  final delim = firstLine.contains(';') ? ';' : ',';
  final rows = _parseCsv(csvText, delim);
  if (rows.isEmpty) return ImportResult();

  final cols = <String, int>{
    for (var i = 0; i < rows.first.length; i++)
      rows.first[i].trim().toLowerCase(): i,
  };

  final existing = {
    for (final g in await GameDb.instance.all()) g.name.trim().toLowerCase(): g,
  };
  final res = ImportResult();
  var counter = 0;

  for (final r in rows.skip(1)) {
    String cell(String key) {
      final i = cols[key];
      return (i == null || i >= r.length) ? '' : r[i].trim();
    }

    final name = cell('name');
    if (name.isEmpty) {
      res.skipped++;
      continue;
    }
    final old = existing[name.toLowerCase()];

    var minP = _parsePlayers(cell('spieler_von')) ?? old?.minPlayers ?? 2;
    var maxP = _parsePlayers(cell('spieler_bis')) ?? old?.maxPlayers ?? 4;
    if (minP > 12) minP = 12;
    if (maxP > 13) maxP = 13; // 13 = mehr als 12
    if (maxP < minP) maxP = minP;

    // Foto aus dem ZIP übernehmen, wenn eines angegeben ist
    String? imageName = old?.imagePath;
    final bild = p.basename(cell('bild'));
    if (bild.isNotEmpty && images.containsKey(bild)) {
      final newName =
          '${DateTime.now().microsecondsSinceEpoch}_${counter++}${p.extension(bild)}';
      await File(p.join(imagesDir, newName)).writeAsBytes(images[bild]!);
      final oldFile = imageFile(old?.imagePath);
      if (oldFile != null && oldFile.existsSync()) await oldFile.delete();
      imageName = newName;
    }

    final tagCell = cell('tags').isNotEmpty ? cell('tags') : cell('spielart');
    Set<int> tagIds;
    if (tagCell.isNotEmpty) {
      tagIds = await _resolveTags(tagCell);
    } else if (old != null) {
      tagIds = old.tags;
    } else {
      final brett = TagStore.instance.idByName('Brett');
      tagIds = {if (brett != null) brett};
    }

    final g = old ?? Game(name: name);
    g
      ..name = name
      ..imagePath = imageName
      ..minPlayers = minP
      ..maxPlayers = maxP
      ..durationMin = int.tryParse(cell('dauer_min')) ?? g.durationMin
      ..complexity = _parseCx(cell('komplexitaet'), g.complexity)
      ..minAge = int.tryParse(cell('alter')) ?? g.minAge
      ..tags = tagIds;

    final note = cell('notizen');
    if (note.isNotEmpty) g.notes = note;

    if (old == null) {
      // Neue Spiele: Favorit und Partien aus der Datei
      final fav = cell('favorit').toLowerCase();
      g.favorite = fav == 'ja' || fav == '1' || fav == 'true' || fav == 'x';
      final id = await GameDb.instance.save(g);
      var dates = _parseDates(cell('gespielt_am'));
      if (dates.isEmpty) {
        final last = _parseDate(cell('zuletzt_gespielt'));
        if (last != null) dates = [last];
      }
      for (final d in dates) {
        await GameDb.instance.addPlay(id, d);
      }
      res.added++;
    } else {
      // Vorhandene Spiele: Stammdaten aktualisieren, Partien bleiben unberührt
      await GameDb.instance.save(g);
      res.updated++;
    }
    existing[name.toLowerCase()] = g;
  }
  return res;
}
