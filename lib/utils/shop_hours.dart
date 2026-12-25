import '../models/shop_profile.dart';
import 'thai_format.dart';

enum ShopOpenState { open, closingSoon, closed }

const int _minutesPerDay = 24 * 60;
const int _closingSoonMinutes = 60;

const Map<int, String> kWeekdayNames = {
  1: 'จันทร์',
  2: 'อังคาร',
  3: 'พุธ',
  4: 'พฤหัสบดี',
  5: 'ศุกร์',
  6: 'เสาร์',
  7: 'อาทิตย์',
};

/// What a customer needs to know about a shop's hours right now.
class ShopHoursStatus {
  final ShopOpenState state;

  /// The headline, such as "เปิดถึง 20:00" or "เปิดพรุ่งนี้ 09:00".
  final String label;

  /// Extra line, such as the time left. Null when there is nothing to add.
  final String? detail;

  const ShopHoursStatus(this.state, this.label, [this.detail]);

  bool get isOpen => state != ShopOpenState.closed;
}

/// [shopHoursStatus] of a whole profile, closure included.
ShopHoursStatus shopStatus(ShopProfile shop, DateTime thaiTime) =>
    shopHoursStatus(shop.openingHours, thaiTime, closure: shop.closure);

String formatMinute(int minute) {
  final h = (minute ~/ 60).toString().padLeft(2, '0');
  final m = (minute % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

String formatDayHours(DayHours? hours) {
  if (hours == null) return 'ปิด';
  return '${formatMinute(hours.openMinute)} - '
      '${formatMinute(hours.closeMinute)}'
      '${hours.isOvernight ? ' (วันถัดไป)' : ''}';
}

/// [thaiTime] must already be in Thailand time (see `toThaiTime`).
ShopHoursStatus shopHoursStatus(
  OpeningHours hours,
  DateTime thaiTime, {
  ShopClosure? closure,
}) {
  if (closure != null && closure.isActiveAt(thaiTime)) {
    final day = closure.reopensOn;
    return ShopHoursStatus(
      ShopOpenState.closed,
      'ปิดชั่วคราว',
      day == null
          ? 'ร้านยังไม่ได้แจ้งวันเปิด'
          : 'เปิดอีกครั้ง ${formatThaiDate(day)}',
    );
  }
  if (hours.isEmpty) {
    return const ShopHoursStatus(ShopOpenState.closed, 'ยังไม่ได้แจ้งเวลาเปิด');
  }
  final now = thaiTime.hour * 60 + thaiTime.minute;
  final today = hours.days[thaiTime.weekday];
  final yesterday = hours.days[_weekdayAfter(thaiTime.weekday, -1)];

  // Closing times in minutes from today's midnight, for the shifts that can
  // cover this moment.
  int? closesAt;
  int? closedAt;
  if (yesterday != null && yesterday.isOvernight) {
    if (now < yesterday.closeMinute) {
      closesAt = yesterday.closeMinute;
    } else {
      closedAt = yesterday.closeMinute;
    }
  }
  if (today != null && now >= today.openMinute) {
    final close = today.closeMinute + (today.isOvernight ? _minutesPerDay : 0);
    if (now < close) {
      closesAt = closesAt == null || close > closesAt ? close : closesAt;
    } else {
      closedAt = close;
    }
  }

  if (closesAt != null) {
    final left = closesAt - now;
    final label = 'เปิดถึง ${formatMinute(closesAt % _minutesPerDay)}';
    final detail = 'เหลืออีก ${_duration(left)}';
    return left <= _closingSoonMinutes
        ? ShopHoursStatus(ShopOpenState.closingSoon, '$label ใกล้ปิด', detail)
        : ShopHoursStatus(ShopOpenState.open, label, detail);
  }

  if (today != null && now < today.openMinute) {
    return ShopHoursStatus(
      ShopOpenState.closed,
      'จะเปิดวันนี้ ${formatMinute(today.openMinute)}',
      'อีก ${_duration(today.openMinute - now)}',
    );
  }

  final detail = closedAt != null
      ? 'ปิดไปเมื่อ ${formatMinute(closedAt)}'
      : 'วันนี้ร้านหยุด';
  for (var offset = 1; offset <= 7; offset++) {
    final weekday = _weekdayAfter(thaiTime.weekday, offset);
    final next = hours.days[weekday];
    if (next == null) continue;
    final day = switch (offset) {
      1 => 'พรุ่งนี้',
      7 => 'วัน${kWeekdayNames[weekday]}หน้า',
      _ => 'วัน${kWeekdayNames[weekday]}',
    };
    return ShopHoursStatus(
      ShopOpenState.closed,
      'เปิด$day ${formatMinute(next.openMinute)}',
      detail,
    );
  }
  return ShopHoursStatus(ShopOpenState.closed, 'ปิดอยู่', detail);
}

/// Hours for the whole week, with neighbouring equal days on one line.
List<(String, String)> weeklyHours(OpeningHours hours) {
  final lines = <(String, String)>[];
  var first = 1;
  while (first <= 7) {
    var last = first;
    while (last < 7 && hours.days[last + 1] == hours.days[first]) {
      last++;
    }
    final days = first == 1 && last == 7
        ? 'ทุกวัน'
        : first == last
        ? kWeekdayNames[first]!
        : '${kWeekdayNames[first]} - ${kWeekdayNames[last]}';
    lines.add((days, formatDayHours(hours.days[first])));
    first = last + 1;
  }
  return lines;
}

/// Opening span of [weekday] as fractions of the day, cut at midnight.
(double, double)? openSpanOn(OpeningHours hours, int weekday) {
  final day = hours.days[weekday];
  if (day == null) return null;
  return (
    day.openMinute / _minutesPerDay,
    day.isOvernight ? 1.0 : day.closeMinute / _minutesPerDay,
  );
}

int _weekdayAfter(int weekday, int offset) => (weekday - 1 + offset) % 7 + 1;

String _duration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return [if (h > 0) '$h ชม.', if (m > 0) '$m นาที'].join(' ');
}
