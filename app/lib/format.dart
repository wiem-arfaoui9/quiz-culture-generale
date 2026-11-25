// Mise en forme des nombres, durées et dates (en français, sans dépendance).

String two(int n) => n.toString().padLeft(2, '0');

/// 75 -> « 1 min 15 s », 42 -> « 42 s », 3700 -> « 1 h 01 min »
String formatDuration(int seconds) {
  if (seconds < 60) return '$seconds s';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  if (h > 0) return '$h h ${two(m)} min';
  return s == 0 ? '$m min' : '$m min ${two(s)} s';
}

/// 12345 -> « 12 345 »
String formatPoints(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

const _months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];

/// « Aujourd'hui, 14:05 », « Hier, 09:12 », « 3 nov., 18:40 », « 3 nov. 2025 »
String formatDate(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final time = '${two(d.hour)}:${two(d.minute)}';
  final diff = today.difference(day).inDays;
  if (diff == 0) return "Aujourd'hui, $time";
  if (diff == 1) return 'Hier, $time';
  if (d.year == now.year) return '${d.day} ${_months[d.month - 1]}, $time';
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

String formatMonthYear(DateTime? d) => d == null ? '' : '${_months[d.month - 1]} ${d.year}';

String levelName(int level) => switch (level) { 1 => 'Facile', 2 => 'Moyen', _ => 'Difficile' };

String plural(int n, String one, [String? many]) => '$n ${n > 1 ? (many ?? '${one}s') : one}';
