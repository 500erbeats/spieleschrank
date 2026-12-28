String _two(int n) => n.toString().padLeft(2, '0');

/// 27.12.2026
String fmtDate(DateTime d) => '${_two(d.day)}.${_two(d.month)}.${d.year}';

/// 2026-12-27
String isoDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Ab 13 gilt "mehr als 12" (die Obergrenze wird als 13 gespeichert)
String playerCountLabel(int n) => n > 12 ? 'mehr als 12' : '$n';

String playersLabel(int min, int max) {
  if (max > 12) return min > 12 ? 'mehr als 12' : '$min bis mehr als 12';
  return min == max ? '$min' : '$min–$max';
}
