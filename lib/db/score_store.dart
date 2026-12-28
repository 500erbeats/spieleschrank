import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Namen und Punktestände des Spieleblocks, bleiben beim App-Neustart erhalten
class Scoreboard {
  List<String> names;
  List<int> scores;
  int step;

  Scoreboard({List<String>? names, List<int>? scores, this.step = 1})
      : names = names ?? [],
        scores = scores ?? [];

  static Future<File> _file() async => File(
      p.join((await getApplicationDocumentsDirectory()).path, 'scoreboard.json'));

  static Future<Scoreboard> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return Scoreboard();
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final names = (m['names'] as List).cast<String>().toList();
      final scores = (m['scores'] as List).cast<int>().toList();
      while (scores.length < names.length) {
        scores.add(0);
      }
      return Scoreboard(
        names: names,
        scores: scores.take(names.length).toList(),
        step: (m['step'] as int?) ?? 1,
      );
    } catch (_) {
      return Scoreboard();
    }
  }

  Future<void> save() async {
    final f = await _file();
    await f.writeAsString(
        jsonEncode({'names': names, 'scores': scores, 'step': step}));
  }
}
