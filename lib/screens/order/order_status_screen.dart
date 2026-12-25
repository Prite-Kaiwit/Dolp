import 'package:flutter/material.dart';
import '../../widgets/sea_motion.dart';

import '../../models/order.dart';
import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/meetup_sharing.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/order_progress.dart';
import '../../widgets/product_image.dart';
import '../../widgets/safety_tips_sheet.dart';
import '../chat/chat_room_screen.dart';
import '../profile/public_user_profile_screen.dart';
import '../review_safety/rate_review_screen.dart';
import '../review_safety/report_screen.dart';
import '../../utils/thai_format.dart';

class OrderStatusScreen extends StatelessWidget {
  final String orderId;

  const OrderStatusScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final order = appState.orders
            .where((item) => item.id == orderId)
            .firstOrNull;
        return Scaffold(
          appBar: AppBar(title: const Text('สถานะคำสั่งซื้อ')),
          body: order == null
              ? const Center(child: Text('ไม่พบคำสั่งซื้อนี้'))
              : SafeArea(child: _body(context, appState, order)),
          bottomNavigationBar: order == null
              ? null
              : _mainAction(context, appState, order),
        );
      },
    );
  }

  Widget _body(BuildContext context, AppState appState, OrderModel order) {
    final isBuyer = appState.currentUser.id == order.buyerId;
    final isSeller = appState.currentUser.id == order.sellerId;
    final isParticipant = isBuyer || isSeller;
    final otherUserId = isBuyer ? order.sellerId : order.buyerId;
    final otherName =
        appState.userById(otherUserId)?.displayName ?? otherUserId;
    final hasDisputeWindow =
        order.status == OrderStatus.pending ||
        (order.status == OrderStatus.completed &&
            order.completedAt != null &&
            DateTime.now().difference(order.completedAt!) <=
                const Duration(days: 7));
    final sharedAddress = appState.sharedAddressForOrder(order.id);
    final showProgress =
        order.status == OrderStatus.pending ||
        order.status == OrderStatus.completed;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        _hero(context, appState, order, isBuyer: isBuyer),
        if (showProgress) ...[
          const SizedBox(height: 22),
          OrderProgress(current: _step(appState, order)),
        ],
        if (isParticipant && appState.isBlocked(otherUserId)) ...[
          const SizedBox(height: 18),
          const NoticeBox(
            icon: Icons.info_outline_rounded,
            text:
                'ผู้ซื้อและผู้ขายบล็อกกัน ออเดอร์เดิมยังไม่ถูกยกเลิก '
                'คุณยังยกเลิกหรือรายงานปัญหาได้',
          ),
        ],
        if (sharedAddress != null) ...[
          const SizedBox(height: 18),
          NoticeBox(
            icon: Icons.location_on_outlined,
            text: 'ที่อยู่ที่ผู้ขายแชร์ในแชท\n$sharedAddress',
            color: AppColors.successDark,
            background: AppColors.successPale,
          ),
        ],
        const SizedBox(height: 22),
        for (final item in order.items) _item(order, item),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            InkWell(
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PublicUserProfileScreen(userId: otherUserId),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${isBuyer ? 'ผู้ขาย' : 'ผู้ซื้อ'}: $otherName',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.oceanBlueDark,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                order.items.length > 1
                    ? 'รวม ${formatBaht(order.totalPrice)} '
                          '${order.paymentMethod.label}'
                    : 'จ่าย${order.paymentMethod.label}',
                style: const TextStyle(color: AppColors.graySecondary),
              ),
            ),
          ],
        ),
        const Divider(height: 24),
        MenuRow(
          plain: true,
          icon: Icons.shield_outlined,
          title: 'คำแนะนำก่อนนัดรับ',
          onTap: () => showSafetyTipsSheet(context, force: true),
        ),
        if (hasDisputeWindow && isParticipant)
          MenuRow(
            plain: true,
            icon: Icons.flag_outlined,
            title: 'รายงานปัญหา',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ReportScreen(
                  orderId: order.id,
                  targetUserId: otherUserId,
                  targetName: otherName,
                ),
              ),
            ),
          ),
        if (order.status == OrderStatus.pending && isParticipant)
          MenuRow(
            plain: true,
            danger: true,
            icon: Icons.close_rounded,
            title: 'ยกเลิกคำสั่งซื้อ',
            onTap: () => _showCancelDialog(context, appState, order),
          ),
        const SizedBox(height: 14),
        Text(
          'เลขที่ ${order.id}',
          style: const TextStyle(
            fontSize: AppFont.small,
            color: AppColors.graySecondary,
          ),
        ),
      ],
    );
  }

  static int _step(AppState appState, OrderModel order) {
    if (order.status == OrderStatus.completed) {
      return appState.hasReviewedOrder(order.id, appState.currentUser.id)
          ? OrderProgress.steps.length
          : 3;
    }
    return order.handedOverAt != null ? 2 : 1;
  }

  /// The one thing to know now: when and where to meet, or how it ended.
  Widget _hero(
    BuildContext context,
    AppState appState,
    OrderModel order, {
    required bool isBuyer,
  }) {
    final time = order.agreedTime;
    final (
      Color background,
      String? lead,
      String headline,
      String? detail,
    ) = switch (order.status) {
      OrderStatus.pending when order.isMeetupOverdue() => (
        AppColors.warningPale,
        'นัดไว้ ${formatThaiDay(time!)} ${formatThaiClock(time)} น.',
        'เลยเวลานัดแล้ว',
        '${isBuyer ? 'ได้ของแล้วกด "ได้รับสินค้าแล้ว"' : 'ส่งของแล้วกด "ยืนยันส่งมอบ"'} '
            'ถ้ายังไม่ได้เจอกัน นัดใหม่ในแชทหรือยกเลิกได้',
      ),
      OrderStatus.pending when time != null => (
        AppColors.aquaPale,
        formatMeetingDay(time),
        '${formatThaiClock(time)} น.',
        null,
      ),
      OrderStatus.pending => (
        AppColors.aquaPale,
        null,
        'ยังไม่ได้ตกลงเวลานัดรับ',
        'คุยกันในแชทเพื่อเลือกวันและสถานที่',
      ),
      OrderStatus.completed => (
        AppColors.successPale,
        order.completedAt == null
            ? null
            : 'รับของแล้ว ${formatThaiDay(order.completedAt!)}',
        'ซื้อขายสำเร็จ',
        null,
      ),
      OrderStatus.cancelled => (
        AppColors.grayBg,
        order.cancelledAt == null ? null : formatThaiDay(order.cancelledAt!),
        'ยกเลิกแล้ว',
        order.cancelReason,
      ),
      OrderStatus.disputed => (
        AppColors.warningPale,
        null,
        'กำลังตรวจสอบปัญหา',
        'รายงานปัญหานี้อยู่ระหว่างการตรวจสอบ',
      ),
    };
    final showPlace =
        order.status == OrderStatus.pending ||
        order.status == OrderStatus.disputed;
    final action = FilledButton.styleFrom(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.oceanBlueDark,
      minimumSize: const Size(0, 46),
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lead != null)
            Text(
              lead,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color:
                    order.status == OrderStatus.pending &&
                        !order.isMeetupOverdue()
                    ? AppColors.oceanBlueDark
                    : AppColors.deepNavy,
              ),
            ),
          Text(
            headline,
            style: TextStyle(
              fontSize:
                  order.status == OrderStatus.pending &&
                      time != null &&
                      !order.isMeetupOverdue()
                  ? AppFont.figure
                  : AppFont.title,
              height: 1.3,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (detail != null) Text(detail),
          if (showPlace) ...[
            if (order.agreedPlaceLabel != null)
              Text(
                order.agreedPlaceLabel!,
                style: const TextStyle(
                  fontSize: AppFont.strong,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Text(
              order.pickupType.label,
              style: const TextStyle(color: AppColors.graySecondary),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: action,
                onPressed: () => _openChat(context, appState, order.id),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                label: Text(isBuyer ? 'แชทกับผู้ขาย' : 'แชทกับผู้ซื้อ'),
              ),
              if (order.meetupId != null &&
                  order.agreedPlaceLabel != null &&
                  order.agreedTime != null)
                FilledButton.icon(
                  style: action,
                  onPressed: () async => shareOrderMeetupPlan(appState, order),
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                  label: const Text('แชร์แผนนัด'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(OrderModel order, OrderItemSnapshot item) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          child: SizedBox.square(
            dimension: 68,
            child: ProductImage(
              source: item.coverImage,
              fallbackUrl: item.coverImage?.url ?? '',
            ),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                item.listingType == ListingType.donate
                    ? 'ฟรี'
                    : formatBaht(item.price),
                style: const TextStyle(
                  fontSize: AppFont.strong,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// The next step for this member, always in the same place. Null when
  /// there is nothing left to press.
  Widget? _mainAction(
    BuildContext context,
    AppState appState,
    OrderModel order,
  ) {
    final me = appState.currentUser.id;
    final isBuyer = me == order.buyerId;
    final isSeller = me == order.sellerId;
    if (!isBuyer && !isSeller) return null;
    final (
      String? hint,
      String? label,
      VoidCallback? onPressed,
    ) = switch (order.status) {
      OrderStatus.pending when isBuyer => (
        order.handedOverAt == null
            ? 'กดเมื่อตรวจของและจ่ายเงินแล้ว'
            : 'ผู้ขายแจ้งว่าส่งมอบแล้ว กดเมื่อได้รับของครบ',
        'ได้รับสินค้าแล้ว',
        () => _confirmReceipt(context, appState, order.id),
      ),
      OrderStatus.pending when order.handedOverAt == null => (
        'กดเมื่อส่งของให้ผู้ซื้อแล้ว',
        'ยืนยันส่งมอบ',
        () => _showResult(
          context,
          appState.markOrderHandedOver(order.id),
          'บันทึกการส่งมอบแล้ว',
        ),
      ),
      OrderStatus.pending => ('ส่งมอบแล้ว รอผู้ซื้อยืนยันรับของ', null, null),
      OrderStatus.completed when !appState.hasReviewedOrder(order.id, me) => (
        null,
        'ให้คะแนน',
        () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RateReviewScreen(order: order),
          ),
        ),
      ),
      _ => (null, null, null),
    };
    if (hint == null && label == null) return null;
    return BottomActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hint != null)
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: AppFont.small,
                color: AppColors.graySecondary,
              ),
            ),
          if (label != null) ...[
            if (hint != null) const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: onPressed,
              child: Text(label),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmReceipt(
    BuildContext context,
    AppState appState,
    String id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ยืนยันว่าได้รับสินค้าแล้ว?'),
        content: const Text('โปรดตรวจสอบสินค้าและตกลงชำระเงินกับผู้ขายหน้างาน'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('กลับ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ยืนยัน'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final error = appState.completeOrder(id);
    if (error == null) celebrateDeal(context);
    _showResult(context, error, 'คำสั่งซื้อสำเร็จ');
  }

  Future<void> _showCancelDialog(
    BuildContext context,
    AppState appState,
    OrderModel order,
  ) async {
    const reasons = [
      'เปลี่ยนใจ',
      'นัดหมายไม่สะดวก',
      'สินค้าไม่พร้อม',
      'อื่น ๆ',
    ];
    var reason = reasons.first;
    final noteController = TextEditingController();
    final selectedReason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('ยกเลิกคำสั่งซื้อ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: reason,
                items: reasons
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setDialogState(() => reason = value);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteController,
                maxLength: 200,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'หมายเหตุเพิ่มเติม (ไม่เกิน 200 ตัวอักษร)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('กลับ'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                noteController.text.trim().isEmpty
                    ? reason
                    : '$reason: ${noteController.text.trim()}',
              ),
              child: const Text('ยืนยันยกเลิก'),
            ),
          ],
        ),
      ),
    );
    noteController.dispose();
    if (selectedReason == null || !context.mounted) return;
    final error = appState.cancelOrder(order.id, selectedReason);
    _showResult(context, error, 'ยกเลิกคำสั่งซื้อแล้ว');
  }

  Future<void> _openChat(
    BuildContext context,
    AppState appState,
    String id,
  ) async {
    final conversation = appState.conversationForOrder(id);
    if (conversation == null) {
      _showResult(context, 'เปิดบทสนทนาไม่ได้', '');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(conversation: conversation),
      ),
    );
  }

  void _showResult(BuildContext context, String? error, String success) {
    final message = error ?? success;
    if (message.isEmpty) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
