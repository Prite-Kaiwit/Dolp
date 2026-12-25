import 'package:flutter/material.dart';

import '../../models/order.dart';
import '../../models/product.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/product_image.dart';
import '../chat/chat_room_screen.dart';
import 'order_status_screen.dart';
import '../../utils/thai_format.dart';

class OrderSummaryScreen extends StatefulWidget {
  final String sellerId;

  const OrderSummaryScreen({super.key, required this.sellerId});

  @override
  State<OrderSummaryScreen> createState() => _OrderSummaryScreenState();
}

class _OrderSummaryScreenState extends State<OrderSummaryScreen> {
  PaymentMethod? _paymentMethod;

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return Scaffold(
      appBar: AppBar(title: const Text('สรุปการสั่งซื้อ')),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final items = appState.cartItems
              .where((item) => item.sellerId == widget.sellerId)
              .toList();
          if (items.isEmpty) {
            return const Center(
              child: Text('รายการนี้ไม่มีสินค้าในตะกร้าแล้ว'),
            );
          }
          final sellerName = appState.sellerDisplayName(
            widget.sellerId,
            items.first.sellerName,
          );
          final total = items.fold<double>(0, (sum, item) => sum + item.price);
          final meetup = appState.acceptedMeetupForSeller(
            widget.sellerId,
            items.map((item) => item.id).toSet(),
          );
          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    children: [
                      Text(
                        'ผู้ขาย: $sellerName',
                        style: const TextStyle(
                          fontSize: AppFont.strong,
                          fontWeight: FontWeight.bold,
                          color: AppColors.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...items.map(_buildItem),
                      const Divider(height: 24),
                      const SectionHeading('การนัดรับ'),
                      const SizedBox(height: 4),
                      if (meetup != null) ...[
                        Text(
                          '${formatMeetingDay(meetup.scheduledAt)} '
                          '${formatThaiClock(meetup.scheduledAt)} น.',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(meetup.placeLabel),
                        Text(
                          meetup.pickupType.label,
                          style: const TextStyle(
                            color: AppColors.graySecondary,
                          ),
                        ),
                      ] else ...[
                        Text(
                          'ยังไม่ได้ตกลงวันเวลา '
                          '(${items.first.pickupType.label})',
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          style: softButtonStyle,
                          onPressed: () {
                            final conversation = appState
                                .openConversationForProduct(items.first.id);
                            if (conversation == null) {
                              _showMessage('เปิดบทสนทนาไม่ได้');
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ChatRoomScreen(conversation: conversation),
                              ),
                            );
                          },
                          icon: const Icon(Icons.chat_bubble_outline_rounded),
                          label: const Text('นัดในแชทกับผู้ขาย'),
                        ),
                      ],
                      const Divider(height: 40),
                      const SectionHeading('เลือกวิธีชำระเงิน'),
                      RadioGroup<PaymentMethod>(
                        groupValue: _paymentMethod,
                        onChanged: (value) =>
                            setState(() => _paymentMethod = value),
                        child: const Column(
                          children: [
                            RadioListTile<PaymentMethod>(
                              value: PaymentMethod.cashOnHandover,
                              contentPadding: EdgeInsets.zero,
                              title: Text('เงินสดหน้างาน'),
                            ),
                            RadioListTile<PaymentMethod>(
                              value: PaymentMethod.transferOnHandover,
                              contentPadding: EdgeInsets.zero,
                              title: Text('โอนตอนรับของ'),
                            ),
                          ],
                        ),
                      ),
                      const NoticeBox(
                        icon: Icons.shield_outlined,
                        text:
                            'ตรวจสินค้าก่อนจ่ายเงิน ไม่โอนก่อนเห็นของถ้าไม่มั่นใจ',
                      ),
                    ],
                  ),
                ),
                BottomActionBar(
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            children: [
                              const Text(
                                'ยอดรวม',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                formatBaht(total),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: AppFont.heading,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _paymentMethod == null
                                ? null
                                : () => _createOrder(appState),
                            child: const Text('ยืนยันคำสั่งซื้อ'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildItem(ProductModel item) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          child: SizedBox.square(
            dimension: 62,
            child: ProductImage.forProduct(item),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                item.type == ListingType.donate
                    ? 'ฟรี'
                    : formatBaht(item.price),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _createOrder(AppState appState) async {
    final paymentMethod = _paymentMethod;
    if (paymentMethod == null) return;
    final result = appState.createOrderForSeller(
      widget.sellerId,
      paymentMethod: paymentMethod,
    );
    if (!mounted) return;
    if (!result.isSuccess) {
      _showMessage(result.error ?? 'สร้างคำสั่งซื้อไม่สำเร็จ');
      return;
    }
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OrderStatusScreen(orderId: result.order!.id),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
