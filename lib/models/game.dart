import 'package:flutter/material.dart';

enum Complexity { locker, familie, kenner, experte }

// Neue Tags immer ans ENDE, die Position wird in der DB gespeichert
enum GameType { karten, brett, penAndPaper, wuerfel, kooperation, reisespiel }

extension ComplexityInfo on Complexity {
  String get label => const ['Locker', 'Familie', 'Kenner', 'Experte'][index];
  Color get color => const [
        Color(0xFF43A047), // grün
        Color(0xFFFBC02D), // gelb
        Color(0xFFE53935), // rot
        Color(0xFF424242), // schwarz
      ][index];
}

extension GameTypeInfo on GameType {
  String get label => const [
        'Karten',
        'Brett',
        'Pen & Paper',
        'Würfel',
        'Kooperation',
        'Reisespiel',
      ][index];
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
  Set<GameType> types;
  DateTime? lastPlayed;
  bool favorite;
  String notes;

  Game({
    this.id,
    required this.name,
    this.imagePath,
    this.minPlayers = 2,
    this.maxPlayers = 4,
    this.durationMin = 30,
    this.complexity = Complexity.locker,
    this.minAge = 6,
    Set<GameType>? types,
    this.lastPlayed,
    this.favorite = false,
    this.notes = '',
  }) : types = types ?? {GameType.brett};

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'minPlayers': minPlayers,
        'maxPlayers': maxPlayers,
        'durationMin': durationMin,
        'complexity': complexity.index,
        'minAge': minAge,
        'types': types.map((t) => t.index).join(','),
        'lastPlayed': lastPlayed?.millisecondsSinceEpoch,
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
        types: (m['types'] as String)
            .split(',')
            .where((s) => s.isNotEmpty)
            .map((s) => GameType.values[int.parse(s)])
            .toSet(),
        lastPlayed: m['lastPlayed'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['lastPlayed'] as int),
        favorite: (m['favorite'] as int) == 1,
        notes: (m['notes'] as String?) ?? '',
      );
}
