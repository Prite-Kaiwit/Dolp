import 'thai_time.dart';

const List<String> kThaiShortMonths = [
  'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.', //
  'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
];

const List<String> _shortWeekdays = [
  'จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.', //
];

/// "฿1,250", with satang only when there are any.
String formatBaht(double amount) {
  final whole = amount == amount.roundToDouble();
  final parts = amount.toStringAsFixed(whole ? 0 : 2).split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (digit) => '${digit[1]},',
  );
  return '฿${[grouped, ...parts.skip(1)].join('.')}';
}

/// "28 พ.ย." for a date that is already a Thai calendar day.
String formatThaiDate(DateTime thaiDay) =>
    '${thaiDay.day} ${kThaiShortMonths[thaiDay.month - 1]}';

/// "วันนี้", "พรุ่งนี้", "เมื่อวาน" or "ส. 28 พ.ย.", with the year only when
/// it is not this one.
String formatThaiDay(DateTime time, {DateTime? now}) {
  final day = toThaiTime(time);
  final today = toThaiTime(now ?? DateTime.now());
  final offset = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  return switch (offset) {
    0 => 'วันนี้',
    1 => 'พรุ่งนี้',
    -1 => 'เมื่อวาน',
    _ =>
      '${_shortWeekdays[day.weekday - 1]} ${formatThaiDate(day)}'
          '${day.year == today.year ? '' : ' ${day.year + 543}'}',
  };
}

/// "17:05"
String formatThaiClock(DateTime time) {
  final thai = toThaiTime(time);
  return '${thai.hour.toString().padLeft(2, '0')}:'
      '${thai.minute.toString().padLeft(2, '0')}';
}

/// "พรุ่งนี้ 17:22"
String formatThaiDayTime(DateTime time, {DateTime? now}) =>
    '${formatThaiDay(time, now: now)} ${formatThaiClock(time)}';

/// "นัดรับพรุ่งนี้", but "นัดรับ ส. 28 พ.ย."
String formatMeetingDay(DateTime time, {DateTime? now}) {
  final day = formatThaiDay(time, now: now);
  return day.contains(' ') ? 'นัดรับ $day' : 'นัดรับ$day';
}

/// How long ago, for lists: "เมื่อสักครู่", "5 นาทีที่แล้ว", then the clock,
/// then the day.
String formatThaiAgo(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final elapsed = current.difference(time);
  if (elapsed.inMinutes < 1) return 'เมื่อสักครู่';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes} นาทีที่แล้ว';
  final day = formatThaiDay(time, now: current);
  return day == 'วันนี้' ? formatThaiClock(time) : day;
}
