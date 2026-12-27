import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/game.dart';
import 'game_db.dart';

const _header = [
  'Name',
  'Spieler_von',
  'Spieler_bis',
  'Dauer_Min',
  'Komplexitaet',
  'Alter',
  'Tags',
  'Zuletzt_gespielt',
  'Favorit',
  'Bild',
  'Notizen',
];

String _esc(String s) =>
    (s.contains(';') || s.contains('"') || s.contains('\n') || s.contains('\r'))
        ? '"${s.replaceAll('"', '""')}"'
        : s;

String _d(DateTime? d) => d == null
    ? ''
    : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------- Export

Future<void> exportGames() async {
  final games = await GameDb.instance.all();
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
    final cells = [
      g.name,
      '${g.minPlayers}',
      '${g.maxPlayers}',
      '${g.durationMin}',
      g.complexity.label.toLowerCase(),
      '${g.minAge}',
      g.types.map((t) => t.label).join(', '),
      _d(g.lastPlayed),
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
  final path = p.join(dir.path, 'spieleschrank_${_d(DateTime.now())}.zip');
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

Set<GameType> _parseTypes(String s, Set<GameType> def) {
  final t = s.toLowerCase();
  if (t.trim().isEmpty) return def;
  final r = <GameType>{};
  if (t.contains('karte')) r.add(GameType.karten);
  if (t.contains('brett')) r.add(GameType.brett);
  if (t.contains('pen') || t.contains('paper') || t.contains('rollen')) {
    r.add(GameType.penAndPaper);
  }
  if (t.contains('würfel') || t.contains('wuerfel') || t.contains('wurfel')) {
    r.add(GameType.wuerfel);
  }
  if (t.contains('koop')) r.add(GameType.kooperation);
  if (t.contains('reise')) r.add(GameType.reisespiel);
  return r.isEmpty ? def : r;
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

    var minP = int.tryParse(cell('spieler_von')) ?? old?.minPlayers ?? 2;
    var maxP = int.tryParse(cell('spieler_bis')) ?? old?.maxPlayers ?? 4;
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

    final g = old ?? Game(name: name);
    g
      ..name = name
      ..imagePath = imageName
      ..minPlayers = minP
      ..maxPlayers = maxP
      ..durationMin = int.tryParse(cell('dauer_min')) ?? g.durationMin
      ..complexity = _parseCx(cell('komplexitaet'), g.complexity)
      ..minAge = int.tryParse(cell('alter')) ?? g.minAge
      ..types = _parseTypes(
          cell('tags').isNotEmpty ? cell('tags') : cell('spielart'), g.types);

    final note = cell('notizen');
    if (note.isNotEmpty) g.notes = note;

    if (old == null) {
      // Neue Spiele: "zuletzt gespielt" und Favorit aus der Datei
      g.lastPlayed = _parseDate(cell('zuletzt_gespielt'));
      final fav = cell('favorit').toLowerCase();
      g.favorite = fav == 'ja' || fav == '1' || fav == 'true' || fav == 'x';
      res.added++;
    } else {
      res.updated++;
    }
    await GameDb.instance.save(g);
    existing[name.toLowerCase()] = g;
  }
  return res;
}
