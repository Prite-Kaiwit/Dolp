import 'package:flutter/material.dart';

import '../../constants/shop_limits.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_parts.dart';

/// Lets a shop write the answers it sends often.
class QuickRepliesScreen extends StatelessWidget {
  const QuickRepliesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final replies = appState.currentUser.quickReplies;
        final full = replies.length >= kMaxQuickReplies;
        return Scaffold(
          appBar: AppBar(title: const Text('ข้อความตอบเร็ว')),
          body: replies.isEmpty
              ? const EmptyNote(
                  icon: Icons.quickreply_outlined,
                  title: 'ตั้งคำตอบที่พิมพ์บ่อยไว้ที่นี่',
                  detail:
                      'เช่น วิธีเดินทางมาร้าน หรือการรับประกัน '
                      'แล้วแตะส่งในแชทได้ทันที',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: [
                    const Text(
                      'ข้อความเหล่านี้อยู่เหนือช่องพิมพ์ในแชทกับลูกค้า '
                      'แตะครั้งเดียวส่งเลย',
                      style: TextStyle(color: AppColors.graySecondary),
                    ),
                    const SizedBox(height: 12),
                    for (final (index, reply) in replies.indexed)
                      _reply(context, replies, index, reply),
                  ],
                ),
          bottomNavigationBar: BottomActionBar(
            child: FilledButton.icon(
              onPressed: full ? null : () => _edit(context, replies),
              icon: const Icon(Icons.add_rounded),
              label: Text(
                full ? 'ตั้งครบ $kMaxQuickReplies ข้อความแล้ว' : 'เพิ่มข้อความ',
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _reply(
    BuildContext context,
    List<String> replies,
    int index,
    String reply,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: AppColors.grayBg,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        onTap: () => _edit(context, replies, index: index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
          child: Row(
            children: [
              Expanded(child: Text(reply)),
              IconButton(
                tooltip: 'ลบข้อความ',
                onPressed: () => _delete(context, replies, index),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.graySecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  void _delete(BuildContext context, List<String> replies, int index) {
    final messenger = ScaffoldMessenger.of(context);
    final error = AppState().saveQuickReplies([
      for (final (i, reply) in replies.indexed)
        if (i != index) reply,
    ]);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(error ?? 'ลบข้อความแล้ว'),
          action: error == null
              ? SnackBarAction(
                  label: 'เลิกทำ',
                  textColor: AppColors.aquaLight,
                  onPressed: () => AppState().saveQuickReplies(replies),
                )
              : null,
        ),
      );
  }

  Future<void> _edit(
    BuildContext context,
    List<String> replies, {
    int? index,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReplyEditor(replies: replies, index: index),
  );
}

class _ReplyEditor extends StatefulWidget {
  final List<String> replies;

  /// Which reply to change; null adds a new one.
  final int? index;

  const _ReplyEditor({required this.replies, this.index});

  @override
  State<_ReplyEditor> createState() => _ReplyEditorState();
}

class _ReplyEditorState extends State<_ReplyEditor> {
  late final _controller = TextEditingController(
    text: widget.index == null ? '' : widget.replies[widget.index!],
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final error = AppState().saveQuickReplies([
      for (final (i, reply) in widget.replies.indexed)
        i == widget.index ? _controller.text : reply,
      if (widget.index == null) _controller.text,
    ]);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeading(widget.index == null ? 'ข้อความใหม่' : 'แก้ข้อความ'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: kMaxQuickReplyLength,
            decoration: InputDecoration(
              hintText: 'เช่น ร้านอยู่ตรงข้ามตลาด จอดรถหน้าร้านได้เลยครับ',
              hintMaxLines: 2,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: _save,
            child: const Text('บันทึก'),
          ),
        ],
      ),
    ),
  );
}
