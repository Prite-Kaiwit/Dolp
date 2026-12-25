import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/utils/thai_format.dart';

void main() {
  test('baht shows satang only when there are any, with thousands grouped', () {
    expect(formatBaht(180), '฿180');
    expect(formatBaht(99.5), '฿99.50');
    expect(formatBaht(1250), '฿1,250');
    expect(formatBaht(1234567.25), '฿1,234,567.25');
    expect(formatBaht(0), '฿0');
  });

  test('a day reads as today, tomorrow or a short Thai date', () {
    // 23 November 2026, 17:40 in Thailand.
    final now = DateTime.utc(2026, 11, 23, 10, 40);
    expect(
      formatThaiDay(DateTime.utc(2026, 11, 23, 16, 59), now: now),
      'วันนี้',
    );
    expect(formatThaiDay(DateTime.utc(2026, 11, 23, 17), now: now), 'พรุ่งนี้');
    expect(formatThaiDay(DateTime.utc(2026, 11, 22, 5), now: now), 'เมื่อวาน');
    expect(
      formatThaiDay(DateTime.utc(2026, 11, 28, 5), now: now),
      'ส. 28 พ.ย.',
    );
    expect(
      formatThaiDay(DateTime.utc(2027, 1, 2, 5), now: now),
      'ส. 2 ม.ค. 2570',
    );
  });

  test('times are 24-hour Thai time', () {
    expect(formatThaiClock(DateTime.utc(2026, 11, 23, 10, 5)), '17:05');
    expect(
      formatThaiDayTime(
        DateTime.utc(2026, 11, 24, 10, 22),
        now: DateTime.utc(2026, 11, 23, 10),
      ),
      'พรุ่งนี้ 17:22',
    );
  });

  test('how long ago gets coarser with age', () {
    final now = DateTime.utc(2026, 11, 23, 10);
    String ago(Duration age) => formatThaiAgo(now.subtract(age), now: now);
    expect(ago(const Duration(seconds: 20)), 'เมื่อสักครู่');
    expect(ago(const Duration(minutes: 5)), '5 นาทีที่แล้ว');
    expect(ago(const Duration(hours: 2)), '15:00');
    expect(ago(const Duration(hours: 20)), 'เมื่อวาน');
    expect(ago(const Duration(days: 3)), 'ศ. 20 พ.ย.');
  });
}
