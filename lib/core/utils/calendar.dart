/// Pure calendar helpers. All dates are date-only local `DateTime`s
/// (midnight). Day arithmetic uses the `DateTime(y, m, d + n)` constructor
/// instead of `add(Duration)` so daylight-saving changes cannot shift a date.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

bool isLeapYear(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Monday of the ISO week containing [d].
DateTime weekStart(DateTime d) =>
    addDays(dateOnly(d), -(d.weekday - DateTime.monday));

/// Inclusive day iteration.
Iterable<DateTime> eachDay(DateTime from, DateTime to) sync* {
  var d = dateOnly(from);
  final end = dateOnly(to);
  while (!d.isAfter(end)) {
    yield d;
    d = addDays(d, 1);
  }
}

int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
