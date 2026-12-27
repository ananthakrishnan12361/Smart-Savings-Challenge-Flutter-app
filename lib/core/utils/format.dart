import 'package:intl/intl.dart';

String formatDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String formatDay(DateTime d) => DateFormat('EEE, d MMM').format(d);
String formatShort(DateTime d) => DateFormat('d MMM').format(d);

String relativeDay(DateTime d, DateTime today) {
  final a = DateTime(d.year, d.month, d.day),
      b = DateTime(today.year, today.month, today.day);
  final diff = a.difference(b).inDays;
  return switch (diff) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => formatDay(d),
  };
}

const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
