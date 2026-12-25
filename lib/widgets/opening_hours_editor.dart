import 'package:flutter/material.dart';

import '../models/shop_profile.dart';
import '../theme/app_theme.dart';
import '../utils/shop_hours.dart';

const _defaultHours = DayHours(openMinute: 9 * 60, closeMinute: 18 * 60);
const _shortDayNames = ['จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส', 'อา'];

/// Sets one pair of times for every open day, then the few days that differ.
class OpeningHoursEditor extends StatefulWidget {
  final OpeningHours initial;
  final ValueChanged<OpeningHours> onChanged;

  const OpeningHoursEditor({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  @override
  State<OpeningHoursEditor> createState() => _OpeningHoursEditorState();
}

class _OpeningHoursEditorState extends State<OpeningHoursEditor> {
  late DayHours _normal;
  late final Set<int> _openDays = widget.initial.days.keys.toSet();
  late final Map<int, DayHours> _exceptions;

  @override
  void initState() {
    super.initState();
    _normal = _mostCommon(widget.initial.days.values) ?? _defaultHours;
    _exceptions = {
      for (final MapEntry(:key, :value) in widget.initial.days.entries)
        if (value != _normal) key: value,
    };
  }

  static DayHours? _mostCommon(Iterable<DayHours> all) {
    DayHours? best;
    var bestCount = 0;
    for (final hours in all) {
      final count = all.where((other) => other == hours).length;
      if (count > bestCount) (best, bestCount) = (hours, count);
    }
    return best;
  }

  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged(
      OpeningHours(
        days: {
          for (var day = 1; day <= 7; day++)
            if (_openDays.contains(day)) day: _exceptions[day] ?? _normal,
        },
      ),
    );
  }

  Future<void> _pickTime(
    DayHours current,
    ValueChanged<DayHours> save, {
    required bool opening,
  }) async {
    final minute = opening ? current.openMinute : current.closeMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (picked == null || !mounted) return;
    final value = picked.hour * 60 + picked.minute;
    _change(
      () => save(
        DayHours(
          openMinute: opening ? value : current.openMinute,
          closeMinute: opening ? current.closeMinute : value,
        ),
      ),
    );
  }

  Future<void> _addException() async {
    final day = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                'วันไหนเวลาไม่เหมือนวันอื่น',
                style: TextStyle(
                  fontSize: AppFont.strong,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final day in _normalDays)
              ListTile(
                title: Text('วัน${kWeekdayNames[day]}'),
                onTap: () => Navigator.pop(context, day),
              ),
          ],
        ),
      ),
    );
    if (day != null && mounted) _change(() => _exceptions[day] = _normal);
  }

  List<int> get _normalDays => [
    for (var day = 1; day <= 7; day++)
      if (_openDays.contains(day) && !_exceptions.containsKey(day)) day,
  ];

  @override
  Widget build(BuildContext context) {
    final exceptionDays = _exceptions.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var day = 1; day <= 7; day++) ...[
              if (day > 1) const SizedBox(width: 5),
              Expanded(child: _dayButton(day)),
            ],
          ],
        ),
        if (_openDays.length < 7)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () =>
                _change(() => _openDays.addAll([1, 2, 3, 4, 5, 6, 7])),
            child: const Text('เลือกทุกวัน'),
          ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _normalTime(opening: true)),
              const SizedBox(width: 12),
              Expanded(child: _normalTime(opening: false)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final day in exceptionDays) _exceptionRow(day, _exceptions[day]!),
        if (_normalDays.isNotEmpty)
          TextButton.icon(
            key: const ValueKey('hours-exception-add'),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: _addException,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('เพิ่มวันที่เวลาไม่เหมือนวันอื่น'),
          ),
      ],
    );
  }

  Widget _dayButton(int day) {
    final open = _openDays.contains(day);
    return Semantics(
      button: true,
      selected: open,
      label: 'วัน${kWeekdayNames[day]}',
      excludeSemantics: true,
      child: Material(
        color: open ? AppColors.deepNavy : AppColors.grayBg,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: InkWell(
          key: ValueKey('hours-day-$day'),
          borderRadius: BorderRadius.circular(AppRadius.medium),
          onTap: () => _change(() {
            if (open) {
              _openDays.remove(day);
              _exceptions.remove(day);
            } else {
              _openDays.add(day);
            }
          }),
          child: SizedBox(
            height: 48,
            child: Center(
              child: FittedBox(
                child: Text(
                  _shortDayNames[day - 1],
                  style: TextStyle(
                    fontSize: AppFont.strong,
                    fontWeight: FontWeight.bold,
                    color: open ? AppColors.white : AppColors.graySecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _normalTime({required bool opening}) {
    final label = opening
        ? 'เปิด'
        : _normal.isOvernight
        ? 'ปิด (วันถัดไป)'
        : 'ปิด';
    return Material(
      color: AppColors.grayBg,
      borderRadius: BorderRadius.circular(AppRadius.large),
      child: InkWell(
        key: ValueKey(opening ? 'hours-normal-open' : 'hours-normal-close'),
        borderRadius: BorderRadius.circular(AppRadius.large),
        onTap: () =>
            _pickTime(_normal, (hours) => _normal = hours, opening: opening),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: AppFont.small,
                  color: AppColors.graySecondary,
                ),
              ),
              FittedBox(
                child: Text(
                  formatMinute(
                    opening ? _normal.openMinute : _normal.closeMinute,
                  ),
                  style: const TextStyle(
                    fontSize: AppFont.figure,
                    height: 1.2,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exceptionRow(int day, DayHours hours) {
    Widget time({required bool opening}) => TextButton(
      key: ValueKey(opening ? 'hours-open-$day' : 'hours-close-$day'),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(48, 48),
      ),
      onPressed: () => _pickTime(
        hours,
        (value) => _exceptions[day] = value,
        opening: opening,
      ),
      child: Text(formatMinute(opening ? hours.openMinute : hours.closeMinute)),
    );

    return Row(
      children: [
        Expanded(
          child: Text(
            kWeekdayNames[day]!,
            style: const TextStyle(
              fontSize: AppFont.strong,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              time(opening: true),
              const Text('-'),
              time(opening: false),
            ],
          ),
        ),
        IconButton(
          key: ValueKey('hours-exception-remove-$day'),
          tooltip: 'ใช้เวลาเหมือนวันอื่น',
          icon: const Icon(Icons.close_rounded, size: 20),
          onPressed: () => _change(() => _exceptions.remove(day)),
        ),
      ],
    );
  }
}
