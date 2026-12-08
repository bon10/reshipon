/// 金額を「¥1,234」形式に整形する（税込・円のみを扱う）。
String yen(int v) {
  final s = v.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${v < 0 ? '-' : ''}¥$buf';
}

const _weekdayJa = ['月', '火', '水', '木', '金', '土', '日'];

/// 「12/8(月)」形式。
String dateLabel(DateTime d) =>
    '${d.month}/${d.day}(${_weekdayJa[d.weekday - 1]})';

/// その週の月曜 0:00。
DateTime weekStart(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// その月の1日 0:00。
DateTime monthStart(DateTime d) => DateTime(d.year, d.month, 1);

/// 月を n か月ずらす（n は負も可）。
DateTime addMonths(DateTime d, int n) {
  final total = d.year * 12 + (d.month - 1) + n;
  return DateTime(total ~/ 12, total % 12 + 1, 1);
}
