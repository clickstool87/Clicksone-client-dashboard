import 'dart:ui' show PointerDeviceKind;

import 'package:clicksone_client_dashboard/client/screens/inbox_section.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

Finder _message(String id) => find.byKey(ValueKey('message-$id'));

Future<void> _openActions(WidgetTester tester, String id) async {
  final body = find
      .descendant(of: _message(id), matching: find.byType(Text))
      .first;
  await tester.ensureVisible(body);
  await tester.pumpAndSettle();
  await tester.longPress(body);
  await tester.pumpAndSettle();
}

Future<void> _load(
  WidgetTester tester,
  DemoClientRepository repo,
  double width,
) async {
  tester.view.physicalSize = Size(width, 920);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final chats = await repo.chats().first;
  final draft = ValueNotifier<String?>(null);
  addTearDown(draft.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: InboxSection(
          chats: chats,
          selected: chats.first.id,
          offers: const {},
          orders: null,
          repository: repo,
          onSelect: (_) {},
          draft: draft,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [1440.0, 768.0, 390.0]) {
    testWidgets('Copy preserves text and permissions at width $width', (
      tester,
    ) async {
      final repo = DemoClientRepository();
      final chat = (await repo.chats().first).first;
      const multiline = 'First line\n  Indented second line\nThird line';
      await repo.send(chat.id, multiline);
      final messages = await repo.messages(chat.id).first;
      final mine = messages.last;
      final team = messages.firstWhere(
        (message) => message.fromTeam && message.canReply,
      );
      await _load(tester, repo, width);
      String? copied;
      var blocked = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (blocked) throw PlatformException(code: 'clipboard-denied');
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await _openActions(tester, mine.id);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Reply'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Download'), findsNothing);
      expect(find.byKey(const ValueKey('reaction-menu')), findsOneWidget);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copied, multiline);
      expect(find.text('Message copied'), findsOneWidget);

      await _openActions(tester, team.id);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copied, team.text);

      ScaffoldMessenger.of(
        tester.element(find.byType(InboxSection)),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      blocked = true;
      await _openActions(tester, mine.id);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copied, team.text);
      expect(find.textContaining('Could not copy the message'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Desktop hover reveals the button and clicking outside closes it',
    (tester) async {
      final repo = DemoClientRepository();
      final chat = (await repo.chats().first).first;
      await repo.send(chat.id, 'Hover to open this message');
      final message = (await repo.messages(chat.id).first).last;
      await _load(tester, repo, 1440);
      final button = find.descendant(
        of: _message(message.id),
        matching: find.byTooltip('Message actions'),
      );
      final visibility = find.ancestor(
        of: button,
        matching: find.byType(AnimatedOpacity),
      );
      expect(tester.widget<AnimatedOpacity>(visibility).opacity, 0);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(1, 1));
      await mouse.moveTo(
        tester.getCenter(find.text('Hover to open this message')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(visibility).opacity, 1);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsNothing);
    },
  );

  test(
    'Copy hides attachment fallback, deleted messages and system messages',
    () {
      final date = DateTime(2026);
      const file = MessageAttachment(
        id: 'asset',
        name: 'design.pdf',
        mime: 'application/pdf',
        size: 2048,
        parts: 1,
        isImage: false,
      );
      ClientMessage message(
        String text, {
        bool deleted = false,
        bool system = false,
      }) => ClientMessage(
        id: 'm',
        text: text,
        fromTeam: true,
        at: date,
        senderRole: 'team',
        attachment: file,
        deleted: deleted,
        system: system,
      );
      expect(message(file.fallbackText).copyText, isNull);
      expect(message('Sent a file: design.pdf').copyText, isNull);
      expect(message('  ').copyText, isNull);
      expect(
        message('My caption\nsecond line').copyText,
        'My caption\nsecond line',
      );
      expect(message('Hidden', deleted: true).copyText, isNull);
      expect(message('Internal', system: true).copyText, isNull);
    },
  );

  testWidgets(
    'Write actions keep the original draft when edit or delete is cancelled',
    (tester) async {
      final repo = DemoClientRepository(textActionsEnabled: true);
      final chat = (await repo.chats().first).first;
      await repo.send(chat.id, 'Original own text');
      final message = (await repo.messages(chat.id).first).last;
      await _load(tester, repo, 1440);
      await _openActions(tester, message.id);
      expect(find.text('Reply'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Cancel reply'), findsOneWidget);
      await tester.tap(find.byTooltip('Cancel reply'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Cancel reply'), findsNothing);

      await _openActions(tester, message.id);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final edit = find.byKey(const ValueKey('edit-text-field'));
      expect(
        tester.widget<TextField>(edit).controller!.text,
        'Original own text',
      );
      await tester.enterText(edit, 'Uncommitted edit');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await _openActions(tester, message.id);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Original own text'), findsOneWidget);
      expect(find.text('Uncommitted edit'), findsNothing);
      expect(find.text('This message was deleted'), findsNothing);
      expect((await repo.messages(chat.id).first).last.at, message.at);
    },
  );

  test('Latest message previews sync after an edit or tombstone', () async {
    final db = FakeFirebaseFirestore();
    final chat = db.doc('conversations/example');
    await chat.set({
      'userId': 'u1',
      'lastMessage': 'latest',
      'lastSenderRole': 'customer',
      'unreadForUser': 0,
      'unreadForTeam': 2,
      'lastMessageAt': Timestamp.fromDate(DateTime(2026, 12, 29, 2)),
    });
    for (var i = 1; i <= 2; i++) {
      final time = Timestamp.fromDate(DateTime(2026, 12, 29, i));
      await chat.collection('messages').doc('m$i').set({
        'senderId': 'u1',
        'senderRole': 'customer',
        'createdAt': time,
        'text': i == 1 ? 'older' : 'latest',
      });
    }
    final repo = FirestoreClientRepository(db, 'u1', textActionsEnabled: true);
    await repo.editText(chat.id, 'm1', 'older edited');
    expect((await chat.get()).data()!['lastMessage'], 'latest');
    await repo.editText(chat.id, 'm2', 'latest edited');
    expect((await chat.get()).data()!['lastMessage'], 'latest edited');
    await repo.deleteText(chat.id, 'm2');
    expect((await chat.get()).data()!['lastMessage'], 'Message deleted');
    expect((await chat.get()).data()!['unreadForTeam'], 2);
    final revisited = FirestoreClientRepository(db, 'u1');
    final messages = await revisited.messages(chat.id).first;
    expect(messages.first.visibleText, 'older edited');
    expect(messages.first.edited, isTrue);
    expect(messages.last.visibleText, 'This message was deleted');
    expect(messages.last.at, DateTime(2026, 12, 29, 2));
  });
}
