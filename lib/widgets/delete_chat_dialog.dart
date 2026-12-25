import 'package:flutter/material.dart';

import '../models/chat.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Asks before deleting [conversation] for the signed-in member. Returns
/// whether it was deleted.
Future<bool> confirmDeleteChat(
  BuildContext context,
  ChatConversation conversation,
) async {
  final appState = AppState();
  final peerName =
      appState.conversationPeer(conversation)?.displayName ??
      conversation.peerName;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('ลบแชทนี้?'),
      content: Text(
        'ข้อความทั้งหมดจะหายไปจากบัญชีของคุณและกู้คืนไม่ได้ '
        'แต่ $peerName ยังเห็นแชทนี้อยู่\n\n'
        'ออเดอร์และนัดรับที่มีอยู่จะไม่ถูกยกเลิก',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('ยกเลิก'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
          child: const Text('ลบแชท'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  final error = appState.deleteConversation(conversation.id);
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'ลบแชทแล้ว')));
  }
  return error == null;
}
