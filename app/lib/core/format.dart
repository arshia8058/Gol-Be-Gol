// Number, date and timezone formatting. Pure Dart (no intl dependency) so it
// stays light and is unit-testable.

const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// Converts ASCII digits in [input] to Persian digits when [fa] is true.
String digits(Object? input, {required bool fa}) {
  final s = '${input ?? ''}';
  if (!fa) return s;
  return s.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _faDigits[int.parse(m[0]!)],
  );
}

String two(int n, {required bool fa}) =>
    digits(n.toString().padLeft(2, '0'), fa: fa);

/// A selectable display timezone. Fixed offsets only (no DST database);
/// zones with DST are intentionally not offered to avoid wrong kickoff times.
class TzOption {
  const TzOption(this.id, this.labelFa, this.labelEn, this.offsetMinutes);
  final String id;
  final String labelFa;
  final String labelEn;

  /// Minutes east of UTC; null means "device local time".
  final int? offsetMinutes;
  String label(bool fa) => fa ? labelFa : labelEn;
}

const tzOptions = <TzOption>[
  TzOption('tehran', 'تهران (UTC+۳:۳۰)', 'Tehran (UTC+3:30)', 210),
  TzOption('device', 'ساعت گوشی', 'Device time', null),
  TzOption('utc', 'UTC', 'UTC', 0),
  TzOption('istanbul', 'استانبول (UTC+۳)', 'Istanbul (UTC+3)', 180),
  TzOption('dubai', 'دبی (UTC+۴)', 'Dubai (UTC+4)', 240),
  TzOption('kabul', 'کابل (UTC+۴:۳۰)', 'Kabul (UTC+4:30)', 270),
  TzOption('karachi', 'کراچی (UTC+۵)', 'Karachi (UTC+5)', 300),
];

TzOption tzById(String id) =>
    tzOptions.firstWhere((t) => t.id == id, orElse: () => tzOptions.first);

/// Shifts a UTC instant into the display timezone. The returned DateTime is
/// a UTC-flagged value whose fields read as wall-clock time in that zone.
DateTime inTz(DateTime utc, TzOption tz) {
  final u = utc.toUtc();
  final off = tz.offsetMinutes;
  if (off == null) return u.toLocal();
  return u.add(Duration(minutes: off));
}

/// "HH:mm" kickoff time in the chosen timezone.
String kickoffTime(DateTime? utc, {required TzOption tz, required bool fa}) {
  if (utc == null) return '--:--';
  final t = inTz(utc, tz);
  return '${two(t.hour, fa: fa)}:${two(t.minute, fa: fa)}';
}

// ---------------------------------------------------------------------------
// Jalali (Persian) calendar conversion — standard arithmetic algorithm.
// ---------------------------------------------------------------------------

class JalaliDate {
  const JalaliDate(this.year, this.month, this.day);
  final int year;
  final int month;
  final int day;

  static const monthNamesFa = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];
  static const monthNamesEn = [
    'Farvardin',
    'Ordibehesht',
    'Khordad',
    'Tir',
    'Mordad',
    'Shahrivar',
    'Mehr',
    'Aban',
    'Azar',
    'Dey',
    'Bahman',
    'Esfand',
  ];

  String format({required bool fa}) {
    final m = fa ? monthNamesFa[month - 1] : monthNamesEn[month - 1];
    return '${digits(day, fa: fa)} $m ${digits(year, fa: fa)}';
  }

  @override
  bool operator ==(Object other) =>
      other is JalaliDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;
  @override
  int get hashCode => Object.hash(year, month, day);
  @override
  String toString() => '$year/$month/$day';
}

/// Converts a Gregorian date to Jalali.
JalaliDate gregorianToJalali(int gy, int gm, int gd) {
  final gDm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  var jy = gy <= 1600 ? 0 : 979;
  var y = gy <= 1600 ? gy - 621 : gy - 1600;
  final gy2 = gm > 2 ? y + 1 : y;
  var days =
      365 * y +
      (gy2 + 3) ~/ 4 -
      (gy2 + 99) ~/ 100 +
      (gy2 + 399) ~/ 400 -
      80 +
      gd +
      gDm[gm - 1];
  jy += 33 * (days ~/ 12053);
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final jm = days < 186 ? 1 + days ~/ 31 : 7 + (days - 186) ~/ 30;
  final jd = 1 + (days < 186 ? days % 31 : (days - 186) % 30);
  return JalaliDate(jy, jm, jd);
}

const _weekdayFa = [
  'دوشنبه',
  'سه‌شنبه',
  'چهارشنبه',
  'پنجشنبه',
  'جمعه',
  'شنبه',
  'یکشنبه',
];
const _weekdayEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Full display date, Jalali or Gregorian depending on [jalali].
String displayDate(
  DateTime date, {
  required bool fa,
  required bool jalali,
  bool withWeekday = false,
}) {
  final wd = withWeekday
      ? '${fa ? _weekdayFa[date.weekday - 1] : _weekdayEn[date.weekday - 1]}، '
            .replaceAll('، ', fa ? '، ' : ', ')
      : '';
  if (jalali) {
    return '$wd${gregorianToJalali(date.year, date.month, date.day).format(fa: fa)}';
  }
  if (fa) {
    return '$wd${digits(date.day, fa: true)}/${digits(date.month, fa: true)}/${digits(date.year, fa: true)}';
  }
  return '$wd${date.day} ${_monthEn[date.month - 1]} ${date.year}';
}

/// Short date for the date strip, e.g. "۹ دی" / "30 Dec".
String shortDate(DateTime date, {required bool fa, required bool jalali}) {
  if (jalali) {
    final j = gregorianToJalali(date.year, date.month, date.day);
    return '${digits(j.day, fa: fa)} ${fa ? JalaliDate.monthNamesFa[j.month - 1] : JalaliDate.monthNamesEn[j.month - 1]}';
  }
  const shortEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return fa
      ? '${digits(date.day, fa: true)}/${digits(date.month, fa: true)}'
      : '${date.day} ${shortEn[date.month - 1]}';
}

String weekdayShort(DateTime date, {required bool fa}) {
  const faNames = [
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
    'شنبه',
    'یکشنبه',
  ];
  const enNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return fa ? faNames[date.weekday - 1] : enNames[date.weekday - 1];
}

/// yyyy-MM-dd key used by the API and caches.
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
