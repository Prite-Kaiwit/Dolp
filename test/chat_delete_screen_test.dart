import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/screens/chat/chat_list_screen.dart';
import 'package:moor_market/screens/chat/chat_room_screen.dart';
import 'package:moor_market/state/app_state.dart';

void main() {
  final appState = AppState();
  late String chatId;

  setUp(() {
    appState.signInVerifiedPhone('0800000001');
    appState.conversations.clear();
    chatId = appState.openConversationForProduct('prod_1')!.id;
    appState.sendTextMessage(chatId, 'ยังอยู่ไหม');
  });

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ChatListScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('swiping a chat asks first, and cancel keeps it', (tester) async {
    await pumpList(tester);
    await tester.drag(find.byType(ListTile), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('ลบแชทนี้?'), findsOneWidget);
    await tester.tap(find.text('ยกเลิก'));
    await tester.pumpAndSettle();
    expect(find.text('ยังอยู่ไหม'), findsOneWidget);

    await tester.drag(find.byType(ListTile), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบแชท'));
    await tester.pumpAndSettle();
    expect(find.text('ยังไม่มีการสนทนา'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('holding a chat offers the same delete', (tester) async {
    await pumpList(tester);
    await tester.longPress(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบแชท'));
    await tester.pumpAndSettle();
    expect(find.text('ยังไม่มีการสนทนา'), findsOneWidget);
  });

  testWidgets('deleting inside a chat returns to the list', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ตัวเลือกแชท'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบแชท'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'ลบแชท'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatRoomScreen), findsNothing);
    expect(find.text('ยังไม่มีการสนทนา'), findsOneWidget);
  });

  testWidgets('a reopened chat does not show deleted messages', (tester) async {
    appState.deleteConversation(chatId);
    await tester.pumpWidget(
      MaterialApp(
        home: ChatRoomScreen(
          conversation: appState.openConversationForProduct('prod_1')!,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ยังอยู่ไหม'), findsNothing);
  });
}
