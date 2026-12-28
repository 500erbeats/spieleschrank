import 'package:flutter/material.dart';

enum Complexity { locker, familie, kenner, experte }

extension ComplexityInfo on Complexity {
  String get label => const ['Locker', 'Familie', 'Kenner', 'Experte'][index];
  Color get color => const [
        Color(0xFF43A047), // grün
        Color(0xFFFBC02D), // gelb
        Color(0xFFE53935), // rot
        Color(0xFF424242), // schwarz
      ][index];
}

/// Ein frei editierbares Tag (Karten, Brett, Kooperation, ...)
class Tag {
  final int id;
  final String name;
  const Tag(this.id, this.name);
}

/// Eine gespielte Partie (Datum)
class Play {
  final int id;
  final int gameId;
  final DateTime date;
  const Play(this.id, this.gameId, this.date);
}

class Game {
  final int? id;
  String name;
  String? imagePath;
  int minPlayers;
  int maxPlayers;
  int durationMin;
  Complexity complexity;
  int minAge;
  Set<int> tags; // Tag-IDs
  bool favorite;
  String notes;

  // aus den Partien abgeleitet, nicht in der Spiele-Tabelle gespeichert
  DateTime? lastPlayed;
  int playCount;

  Game({
    this.id,
    required this.name,
    this.imagePath,
    this.minPlayers = 2,
    this.maxPlayers = 4,
    this.durationMin = 30,
    this.complexity = Complexity.locker,
    this.minAge = 6,
    Set<int>? tags,
    this.favorite = false,
    this.notes = '',
    this.lastPlayed,
    this.playCount = 0,
  }) : tags = tags ?? <int>{};

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'minPlayers': minPlayers,
        'maxPlayers': maxPlayers,
        'durationMin': durationMin,
        'complexity': complexity.index,
        'minAge': minAge,
        'types': (tags.toList()..sort()).join(','),
        'favorite': favorite ? 1 : 0,
        'notes': notes,
      };

  factory Game.fromMap(Map<String, Object?> m) => Game(
        id: m['id'] as int?,
        name: m['name'] as String,
        imagePath: m['imagePath'] as String?,
        minPlayers: m['minPlayers'] as int,
        maxPlayers: m['maxPlayers'] as int,
        durationMin: m['durationMin'] as int,
        complexity: Complexity.values[m['complexity'] as int],
        minAge: m['minAge'] as int,
        tags: ((m['types'] as String?) ?? '')
            .split(',')
            .map(int.tryParse)
            .whereType<int>()
            .toSet(),
        favorite: (m['favorite'] as int) == 1,
        notes: (m['notes'] as String?) ?? '',
        lastPlayed: m['lp'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['lp'] as int),
        playCount: (m['pc'] as int?) ?? 0,
      );
}
