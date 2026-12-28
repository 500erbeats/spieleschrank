import 'package:flutter/foundation.dart';
import '../models/game.dart';
import 'game_db.dart';

/// Hält alle Tags im Speicher, damit Listen, Formular und Filter
/// die Namen sofort anzeigen können.
class TagStore extends ChangeNotifier {
  TagStore._();
  static final instance = TagStore._();

  List<Tag> tags = [];

  Future<void> load() async {
    tags = await GameDb.instance.allTags();
    notifyListeners();
  }

  String nameOf(int id) {
    for (final t in tags) {
      if (t.id == id) return t.name;
    }
    return '?';
  }

  int? idByName(String name) {
    final n = name.trim().toLowerCase();
    for (final t in tags) {
      if (t.name.toLowerCase() == n) return t.id;
    }
    return null;
  }

  /// Legt ein Tag an, oder gibt die ID des vorhandenen Tags gleichen Namens zurück
  Future<int?> add(String name) async {
    final n = name.trim();
    if (n.isEmpty) return null;
    final existing = idByName(n);
    if (existing != null) return existing;
    final id = await GameDb.instance.insertTag(n);
    await load();
    return id;
  }

  /// false, wenn der Name schon von einem anderen Tag benutzt wird
  Future<bool> rename(int id, String name) async {
    final n = name.trim();
    if (n.isEmpty) return false;
    final other = idByName(n);
    if (other != null && other != id) return false;
    await GameDb.instance.renameTag(id, n);
    await load();
    return true;
  }

  Future<void> remove(int id) async {
    await GameDb.instance.deleteTag(id);
    await load();
  }
}
