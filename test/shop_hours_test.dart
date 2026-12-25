import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/models/shop_profile.dart';
import 'package:moor_market/utils/shop_hours.dart';

const _nineToEight = DayHours(openMinute: 9 * 60, closeMinute: 20 * 60);

OpeningHours daily([DayHours hours = _nineToEight]) =>
    OpeningHours(days: {for (var day = 1; day <= 7; day++) day: hours});

void main() {
  // 2026-11-23 is a Monday. These are already Thai times.
  DateTime at(int day, int hour, [int minute = 0]) =>
      DateTime.utc(2026, 11, day, hour, minute);

  group('shopHoursStatus', () {
    test('open shop says until when and how long is left', () {
      final status = shopHoursStatus(daily(), at(23, 17, 40));
      expect(status.state, ShopOpenState.open);
      expect(status.isOpen, isTrue);
      expect(status.label, 'เปิดถึง 20:00');
      expect(status.detail, 'เหลืออีก 2 ชม. 20 นาที');
    });

    test('warns in the last hour, and leaves out zero hours or minutes', () {
      final soon = shopHoursStatus(daily(), at(23, 19, 15));
      expect(soon.state, ShopOpenState.closingSoon);
      expect(soon.isOpen, isTrue);
      expect(soon.label, 'เปิดถึง 20:00 ใกล้ปิด');
      expect(soon.detail, 'เหลืออีก 45 นาที');
      expect(shopHoursStatus(daily(), at(23, 18)).detail, 'เหลืออีก 2 ชม.');
    });

    test('before opening says when it opens today', () {
      final status = shopHoursStatus(daily(), at(23, 7, 30));
      expect(status.state, ShopOpenState.closed);
      expect(status.label, 'จะเปิดวันนี้ 09:00');
      expect(status.detail, 'อีก 1 ชม. 30 นาที');
    });

    test('after closing says tomorrow and when it closed', () {
      final status = shopHoursStatus(daily(), at(23, 20));
      expect(status.state, ShopOpenState.closed);
      expect(status.label, 'เปิดพรุ่งนี้ 09:00');
      expect(status.detail, 'ปิดไปเมื่อ 20:00');
    });

    test('names the weekday when the next opening is further away', () {
      final hours = OpeningHours(
        days: {for (var d = 1; d <= 5; d++) d: _nineToEight},
      );
      final saturday = shopHoursStatus(hours, at(28, 12));
      expect(saturday.label, 'เปิดวันจันทร์ 09:00');
      expect(saturday.detail, 'วันนี้ร้านหยุด');
    });

    test('a shop open one day a week points at next week', () {
      const hours = OpeningHours(days: {1: _nineToEight});
      expect(
        shopHoursStatus(hours, at(23, 21)).label,
        'เปิดวันจันทร์หน้า 09:00',
      );
    });

    test('overnight hours carry on past midnight', () {
      const hours = OpeningHours(
        days: {1: DayHours(openMinute: 18 * 60, closeMinute: 2 * 60)},
      );
      final evening = shopHoursStatus(hours, at(23, 23));
      expect(evening.label, 'เปิดถึง 02:00');
      expect(evening.detail, 'เหลืออีก 3 ชม.');
      final night = shopHoursStatus(hours, at(24, 1, 30));
      expect(night.label, 'เปิดถึง 02:00 ใกล้ปิด');
      final after = shopHoursStatus(hours, at(24, 3));
      expect(after.isOpen, isFalse);
      expect(after.detail, 'ปิดไปเมื่อ 02:00');
    });

    test('no hours at all', () {
      final status = shopHoursStatus(const OpeningHours(), at(23, 12));
      expect(status.isOpen, isFalse);
      expect(status.label, 'ยังไม่ได้แจ้งเวลาเปิด');
      expect(status.detail, isNull);
    });

    test('agrees with isOpenAt for every quarter hour of a week', () {
      const hours = OpeningHours(
        days: {
          1: _nineToEight,
          3: DayHours(openMinute: 18 * 60, closeMinute: 2 * 60),
          7: DayHours(openMinute: 20 * 60, closeMinute: 60),
        },
      );
      for (var i = 0; i < 7 * 96; i++) {
        final time = at(23, 0).add(Duration(minutes: 15 * i));
        expect(
          shopHoursStatus(hours, time).isOpen,
          hours.isOpenAt(time),
          reason: '$time',
        );
      }
    });
  });

  group('weeklyHours', () {
    test('groups neighbouring days with the same hours', () {
      final hours = OpeningHours(
        days: {
          for (var day = 1; day <= 5; day++) day: _nineToEight,
          6: const DayHours(openMinute: 600, closeMinute: 60),
        },
      );
      expect(weeklyHours(hours), [
        ('จันทร์ - ศุกร์', '09:00 - 20:00'),
        ('เสาร์', '10:00 - 01:00 (วันถัดไป)'),
        ('อาทิตย์', 'ปิด'),
      ]);
    });

    test('one line when every day is the same', () {
      expect(weeklyHours(daily()), [('ทุกวัน', '09:00 - 20:00')]);
    });
  });

  group('openSpanOn', () {
    test('gives today as fractions of the day, cut at midnight', () {
      expect(openSpanOn(daily(), 1), (9 / 24, 20 / 24));
      const night = OpeningHours(
        days: {1: DayHours(openMinute: 18 * 60, closeMinute: 2 * 60)},
      );
      expect(openSpanOn(night, 1), (18 / 24, 1.0));
      expect(openSpanOn(night, 2), isNull);
    });
  });
}
