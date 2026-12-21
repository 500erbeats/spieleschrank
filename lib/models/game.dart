enum Complexity { einfach, mittel, komplex }
enum GameType { karten, brett, penAndPaper, wuerfel }

class Game {
  final int? id;
  String name;
  String? imagePath;
  int minPlayers;
  int maxPlayers;
  int durationMin;          // Minuten
  Complexity complexity;
  int minAge;
  Set<GameType> types;      // Mehrfachauswahl
  DateTime? lastPlayed;     // null = noch nie gespielt
  bool favorite;

  Game({
    this.id,
    required this.name,
    this.imagePath,
    this.minPlayers = 2,
    this.maxPlayers = 4,
    this.durationMin = 30,
    this.complexity = Complexity.einfach,
    this.minAge = 6,
    Set<GameType>? types,
    this.lastPlayed,
    this.favorite = false,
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
      );
}