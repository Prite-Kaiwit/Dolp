import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants/app_info.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/safety_tips_sheet.dart';
import '../order/order_history_screen.dart';
import 'my_reports_screen.dart';

/// Answers to what members get stuck on, each with a way to act on it.
class HelpScreen extends StatelessWidget {
  final String teamEmail;

  const HelpScreen({super.key, this.teamEmail = kTeamEmail});

  @override
  Widget build(BuildContext context) {
    final isMember = AppState().isLoggedIn;
    void open(Widget screen) => Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('ช่วยเหลือ')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            _Answer(
              question: 'มีปัญหากับการซื้อขาย',
              answer:
                  'เปิดคำสั่งซื้อนั้นแล้วกด "รายงานปัญหา" ทีมงานจะเข้ามา'
                  'ตรวจสอบ แจ้งได้ตั้งแต่รอนัดรับจนถึง 7 วันหลังรับของ',
              actionLabel: isMember ? 'เปิดซื้อขายของฉัน' : null,
              onAction: () => open(const OrderHistoryScreen()),
            ),
            const _Answer(
              question: 'อีกฝ่ายไม่มาตามนัด',
              answer:
                  'ทักแชทเพื่อเสนอเวลาใหม่ เมื่ออีกฝ่ายตอบรับ '
                  'เวลาในคำสั่งซื้อจะเปลี่ยนตาม ถ้าไม่สะดวกแล้ว'
                  'ยกเลิกได้จากหน้าคำสั่งซื้อ',
            ),
            _Answer(
              question: 'เจอประกาศหรือผู้ใช้ที่ไม่น่าไว้ใจ',
              answer:
                  'กด ⋮ มุมขวาบนของประกาศหรือโปรไฟล์ แล้วเลือกรายงาน '
                  'ถ้าไม่อยากติดต่อกันอีก บล็อกได้จากหน้าโปรไฟล์ของเขา',
              actionLabel: isMember ? 'ดูรายงานที่เคยส่ง' : null,
              onAction: () => open(const MyReportsScreen()),
            ),
            _Answer(
              question: 'จ่ายเงินอย่างไร',
              answer:
                  'จ่ายเงินสดหรือโอนให้ผู้ขายตอนรับของ '
                  'แอปไม่ได้เก็บเงินแทนใคร จึงควรดูของก่อนจ่ายทุกครั้ง',
              actionLabel: 'ดูแนวทางซื้อขายอย่างระมัดระวัง',
              onAction: () => showSafetyTipsSheet(context, force: true),
            ),
            const _Answer(
              question: 'ใครเห็นที่อยู่ของฉันบ้าง',
              answer:
                  'คนอื่นเห็นแค่ตำแหน่งโดยประมาณ ที่อยู่จริงจะส่งให้'
                  'อีกฝ่ายก็ต่อเมื่อตกลงนัดแล้วและคุณกดแชร์ในแชทเอง',
            ),
            if (teamEmail.isNotEmpty) ...[
              const SizedBox(height: 26),
              const SectionHeading('ติดต่อทีมงาน'),
              const SizedBox(height: 6),
              MenuRow(
                icon: Icons.mail_outline_rounded,
                title: teamEmail,
                detail: 'แตะเพื่อคัดลอกอีเมล',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: teamEmail));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('คัดลอกอีเมลแล้ว')),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  final String question;
  final String answer;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Answer({
    required this.question,
    required this.answer,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(question, style: const TextStyle(fontWeight: FontWeight.w600)),
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 12),
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    shape: const Border(bottom: BorderSide(color: AppColors.grayLine)),
    collapsedShape: const Border(bottom: BorderSide(color: AppColors.grayLine)),
    children: [
      Text(answer),
      if (actionLabel != null)
        TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: onAction,
          child: Text(actionLabel!),
        ),
    ],
  );
}
