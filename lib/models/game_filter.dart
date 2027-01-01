import 'game.dart';

class GameFilter {
  int? players; // null = egal
  double maxDuration = 240; // 240 = egal
  double youngest = 0; // 0 = egal
  final Set<Complexity> complexities = {};
  final Set<Complexity> excludedComplexities = {};
  final Set<int> tagIds = {};
  final Set<int> excludedTagIds = {};
  bool onlyFavs = false;
  bool onlyNeverPlayed = false;

  bool get active =>
      players != null ||
      maxDuration < 240 ||
      youngest > 0 ||
      complexities.isNotEmpty ||
      excludedComplexities.isNotEmpty ||
      tagIds.isNotEmpty ||
      excludedTagIds.isNotEmpty ||
      onlyFavs ||
      onlyNeverPlayed;

  void reset() {
    players = null;
    maxDuration = 240;
    youngest = 0;
    complexities.clear();
    excludedComplexities.clear();
    tagIds.clear();
    excludedTagIds.clear();
    onlyFavs = false;
    onlyNeverPlayed = false;
  }

  bool matches(Game g) {
    if (players != null) {
      final p = players!;
      // 13 = "mehr als 12"
      final ok = p > 12
          ? g.maxPlayers > 12
          : g.minPlayers <= p && p <= g.maxPlayers;
      if (!ok) return false;
    }
    if (maxDuration < 240 && g.durationMin > maxDuration) return false;
    if (youngest > 0 && g.minAge > youngest) return false;
    if (complexities.isNotEmpty && !complexities.contains(g.complexity)) {
      return false;
    }
    if (excludedComplexities.contains(g.complexity)) return false;
    if (tagIds.isNotEmpty && g.tags.intersection(tagIds).isEmpty) return false;
    if (g.tags.intersection(excludedTagIds).isNotEmpty) return false;
    if (onlyFavs && !g.favorite) return false;
    if (onlyNeverPlayed && g.playCount > 0) return false;
    return true;
  }
}