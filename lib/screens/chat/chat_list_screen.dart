import 'package:flutter/material.dart';
import '../../utils/avatar_image.dart';
import '../../theme/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/app_parts.dart';
import '../../widgets/delete_chat_dialog.dart';
import 'chat_room_screen.dart';
import '../../utils/thai_format.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();

    return Scaffold(
      appBar: AppBar(title: const Text('แชท')),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final conversations = appState.conversationsForCurrentUser;
          if (conversations.isEmpty) {
            return const EmptyNote(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'ยังไม่มีการสนทนา',
              detail: 'กดแชทในหน้าสินค้าเพื่อถามผู้ขาย',
            );
          }

          return ListView.separated(
            itemCount: conversations.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 84),
            itemBuilder: (context, index) {
              final conv = conversations[index];
              final peer = appState.conversationPeer(conv);
              final name = peer?.displayName ?? conv.peerName;
              final unread = appState.unreadCountFor(
                conv,
                appState.currentUser.id,
              );
              return Dismissible(
                key: ValueKey(conv.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: AppColors.error,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.white,
                    semanticLabel: 'ลบ',
                  ),
                ),
                // Deleting takes the chat off the list by itself.
                confirmDismiss: (_) async {
                  await confirmDeleteChat(context, conv);
                  return false;
                },
                child: ListTile(
                  onLongPress: () => confirmDeleteChat(context, conv),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatRoomScreen(conversation: conv),
                      ),
                    );
                  },
                  leading: CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.aquaPale,
                    foregroundImage: avatarImage(
                      peer?.avatarUrl ?? conv.peerAvatar,
                    ),
                    onForegroundImageError: (_, _) {},
                    child: Text(
                      name.isNotEmpty ? name[0] : '?',
                      style: const TextStyle(
                        fontSize: AppFont.heading,
                        fontWeight: FontWeight.bold,
                        color: AppColors.oceanBlue,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: AppFont.strong,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(
                          formatThaiAgo(conv.lastMessageTime),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFont.small,
                            color: unread > 0
                                ? AppColors.oceanBlueDark
                                : AppColors.graySecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conv.lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFont.body,
                                color: unread > 0
                                    ? AppColors.deepNavy
                                    : AppColors.graySecondary,
                                fontWeight: unread > 0
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (unread > 0) ...[
                            const SizedBox(width: 8),
                            Badge(
                              backgroundColor: AppColors.oceanBlue,
                              label: Text('$unread'),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        conv.isShopInquiry
                            ? 'สอบถามร้านค้า'
                            : '${conv.productTitle}  '
                                  '${conv.productPrice == 0 ? 'ฟรี' : formatBaht(conv.productPrice)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: AppFont.small,
                          color: AppColors.graySecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
