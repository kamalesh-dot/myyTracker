DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${two(d.day)}-${two(d.month)}-${d.year}';

String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '$h:${two(d.minute)} $ap';
}

String monthKey(DateTime d) => '${d.year}-${two(d.month)}';

DateTime addMonths(DateTime d, int n) {
  final total = d.year * 12 + (d.month - 1) + n;
  final y = total ~/ 12;
  final m = total % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  final day = d.day > last ? last : d.day;
  return DateTime(y, m, day, d.hour, d.minute);
}

String _indian(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

String money(int paise) {
  final neg = paise < 0;
  final p = paise.abs();
  final r = p ~/ 100;
  final f = p % 100;
  var s = _indian(r);
  if (f != 0) s = '$s.${two(f)}';
  return '${neg ? '-' : ''}₹$s';
}

String plainAmount(int paise) {
  if (paise % 100 == 0) return '${paise ~/ 100}';
  return (paise / 100).toStringAsFixed(2);
}

int? parsePaise(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', ''));
  if (v == null) return null;
  return (v * 100).round();
}

String plainQty(double q) {
  if (q == q.roundToDouble()) return q.toInt().toString();
  return q.toString();
}
