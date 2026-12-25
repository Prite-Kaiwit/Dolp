import 'package:flutter/material.dart';

import '../../models/shop_profile.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/thai_format.dart';
import '../../utils/thai_time.dart';

/// Asks how long the shop stays closed, then closes it.
Future<void> showShopClosureSheet(
  BuildContext context, {
  required int waitingOrders,
  required DateTime now,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ShopClosureSheet(waitingOrders: waitingOrders, now: now),
);

class _ShopClosureSheet extends StatefulWidget {
  final int waitingOrders;
  final DateTime now;

  const _ShopClosureSheet({required this.waitingOrders, required this.now});

  @override
  State<_ShopClosureSheet> createState() => _ShopClosureSheetState();
}

class _ShopClosureSheetState extends State<_ShopClosureSheet> {
  static const _maxDaysAhead = 365;

  late final DateTime _tomorrow = () {
    final today = toThaiTime(widget.now);
    return DateTime.utc(today.year, today.month, today.day + 1);
  }();
  late DateTime _reopensOn;
  late bool _untilDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = AppState().currentUser.shop?.closure?.reopensOn;
    _untilDate = current != null;
    _reopensOn = current != null && current.isAfter(_tomorrow)
        ? current
        : _tomorrow;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _reopensOn,
      firstDate: _tomorrow,
      lastDate: _tomorrow.add(const Duration(days: _maxDaysAhead)),
      helpText: 'วันที่เปิดร้านอีกครั้ง',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _untilDate = true;
      _reopensOn = DateTime.utc(picked.year, picked.month, picked.day);
    });
  }

  void _close() {
    final error = AppState().setShopClosure(
      ShopClosure(reopensOn: _untilDate ? _reopensOn : null),
      now: widget.now,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ร้านจะกลับมาเปิดเมื่อไหร่',
            style: TextStyle(
              fontSize: AppFont.heading,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'ระหว่างนี้ลูกค้ายังเห็นร้านและทักแชทได้ แต่สั่งซื้อไม่ได้',
            style: TextStyle(color: AppColors.graySecondary),
          ),
          const SizedBox(height: 14),
          _option(
            untilDate: false,
            title: 'จนกว่าฉันจะกดเปิดเอง',
            detail: 'เหมาะกับตอนที่ยังไม่รู้วันแน่นอน',
          ),
          const SizedBox(height: 10),
          _option(
            untilDate: true,
            title: 'เปิดเองตามวันที่เลือก',
            detail: 'ถึงวันนั้นร้านจะเปิดตามเวลาปกติ',
            child: _untilDate
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 18),
                      label: Text('เปิดวันที่ ${formatThaiDate(_reopensOn)}'),
                    ),
                  )
                : null,
          ),
          if (widget.waitingOrders > 0) ...[
            const SizedBox(height: 14),
            Text(
              'ออเดอร์ที่รอนัดรับ ${widget.waitingOrders} รายการ'
              'ยังต้องส่งมอบตามนัดเดิม',
              style: const TextStyle(
                color: AppColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: _close,
            child: const Text('ปิดร้าน'),
          ),
        ],
      ),
    ),
  );

  Widget _option({
    required bool untilDate,
    required String title,
    required String detail,
    Widget? child,
  }) {
    final selected = _untilDate == untilDate;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? AppColors.aquaPale : AppColors.grayBg,
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          onTap: () => setState(() => _untilDate = untilDate),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected
                      ? AppColors.oceanBlue
                      : AppColors.graySecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: AppFont.strong,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        detail,
                        style: const TextStyle(
                          fontSize: AppFont.small,
                          color: AppColors.graySecondary,
                        ),
                      ),
                      ?child,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
