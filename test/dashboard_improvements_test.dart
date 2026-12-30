import 'dart:async';

import 'package:clicksone_client_dashboard/client/client_app.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/client/screens/header.dart';
import 'package:clicksone_client_dashboard/client/screens/home_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

class _Notices extends DemoClientRepository {
  _Notices(this.userId, this.latest);

  @override
  final String userId;
  final List<ClientNotice> latest;
  final changes = StreamController<List<ClientNotice>>.broadcast();

  @override
  Stream<List<ClientNotice>> notices() async* {
    yield latest;
    yield* changes.stream;
  }

  @override
  Future<void> markNoticeRead(ClientNotice notice) async {
    throw StateError('Clear All must not write to shared notifications');
  }
}

const _testUser = ClientUser(
  uid: 'sample',
  name: 'Demo Client',
  email: 'demo@example.com',
);

Future<void> _bell(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('client-bell')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Open once, keep other alerts, persist across login and allow fresh chat alerts',
    (tester) async {
      final repo = DemoClientRepository();
      void add(String id) => repo.addNotice(
        ClientNotice(
          id: id,
          title: 'New message',
          body: 'Hi',
          conversationId: 'chat-1',
          at: DateTime.now(),
        ),
      );
      Future<void> load() async {
        await tester.pumpWidget(
          MaterialApp(
            home: HomePage(
              user: _testUser,
              repository: repo,
              onLogOut: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      void count(int value) {
        final badge = tester.widget<Badge>(
          find.byKey(const ValueKey('notice-badge')),
        );
        expect(badge.isLabelVisible, value > 0);
        expect((badge.label as Text).data, '$value');
      }

      add('second');
      await load();
      await _bell(tester);
      count(2);
      final tap = tester
          .widget<MenuItemButton>(find.byKey(const ValueKey('notice-second')))
          .onPressed!;
      tap();
      tap();
      await tester.pumpAndSettle();
      count(1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await load();
      await _bell(tester);
      expect(find.byKey(const ValueKey('notice-second')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('notice-n1')));
      await tester.pumpAndSettle();
      count(0);
      add('third');
      await tester.pumpAndSettle();
      count(1);
      await _bell(tester);
      expect(find.byKey(const ValueKey('notice-third')), findsOneWidget);
      expect((await repo.notices().first).where((n) => n.read), hasLength(2));
    },
  );

  testWidgets('Failed individual read restores the row and badge', (
    tester,
  ) async {
    final notice = ClientNotice(
      id: 'failed',
      title: 'Try again',
      body: '',
      at: DateTime.now(),
    );
    final repo = _Notices('failed-read', [notice, notice]);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          user: _testUser,
          repository: repo,
          onLogOut: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _bell(tester);
    expect(find.byKey(const ValueKey('notice-failed')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('notice-failed')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not mark'), findsOneWidget);
    expect(
      tester
          .widget<Badge>(find.byKey(const ValueKey('notice-badge')))
          .isLabelVisible,
      isTrue,
    );
    await _bell(tester);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets(
    'Clear All cancels or dismisses beyond the visible list per account',
    (tester) async {
      final date = DateTime(2026, 12, 29);
      final existing = [
        for (var i = 0; i < 55; i++)
          ClientNotice(
            id: 'n$i',
            title: 'Notice $i',
            body: 'Details',
            at: date.subtract(Duration(seconds: i)),
            read: i == 0,
          ),
      ];
      final repository = _Notices('first-clear-test', existing);
      Future<void> load(_Notices repo) async {
        await tester.pumpWidget(
          MaterialApp(
            home: HomePage(
              key: ValueKey(repo.userId),
              user: _testUser,
              repository: repo,
              onLogOut: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await load(repository);
      expect(
        tester
            .widget<Badge>(find.byKey(const ValueKey('notice-badge')))
            .isLabelVisible,
        isTrue,
      );
      await _bell(tester);
      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();
      expect(
        find.text('Are you sure you want to clear all notifications?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await _bell(tester);
      expect(find.text('Notice 0'), findsNothing);
      expect(find.text('Notice 1'), findsOneWidget);
      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Clear All'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Badge>(find.byKey(const ValueKey('notice-badge')))
            .isLabelVisible,
        isFalse,
      );
      await _bell(tester);
      expect(find.text("You're all caught up!"), findsOneWidget);
      expect(repository.latest, hasLength(55));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final refreshed = _Notices(repository.userId, existing.skip(20).toList());
      await load(refreshed);
      await _bell(tester);
      expect(find.text("You're all caught up!"), findsOneWidget);
      final fresh = ClientNotice(
        id: 'fresh',
        title: 'New notification',
        body: 'Details',
        at: date.add(const Duration(seconds: 1)),
      );
      refreshed.changes.add([fresh, ...existing]);
      await tester.pumpAndSettle();
      expect(find.text('New notification'), findsOneWidget);
      expect(find.text('Notice 0'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await load(_Notices('second-clear-test', existing));
      await _bell(tester);
      expect(find.text('Notice 0'), findsNothing);
      expect(find.text('Notice 1'), findsOneWidget);
    },
  );

  for (final width in [1440.0, 768.0, 390.0]) {
    testWidgets('Growth destinations and layout at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final tapped = <CompanyLink>[];
      Future<void> open() async {
        await tester.tap(
          width > 900
              ? find.text('Growth & Marketing')
              : find.byTooltip('Menu'),
        );
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: ClientHeader(
                user: _testUser,
                services: const [],
                notices: const [],
                onService: (_) {},
                onLink: tapped.add,
                onNotice: (_) {},
                onClearNotices: () {},
                onLogOut: () {},
              ),
            ),
          ),
        ),
      );
      await open();
      expect(find.text('Portfolio'), findsNothing);
      final labels = ['Website', 'Instagram', 'Behance'];
      final ys = labels
          .map((label) => tester.getTopLeft(find.text(label)).dy)
          .toList();
      expect(ys, orderedEquals([...ys]..sort()));
      for (final label in labels) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        if (label != labels.last) await open();
      }
      expect(
        tapped.map((link) => link.url),
        orderedEquals([
          'https://clicksone.com/',
          'https://www.instagram.com/clicksone87/',
          'https://www.behance.net/Makkin-sol',
        ]),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Text actions reply, edit and tombstone without offering Download',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = DemoClientRepository(textActionsEnabled: true);
      await tester.pumpWidget(
        ClientApp(
          auth: DemoClientAuth(loggedIn: true),
          repositoryFor: (_) => repo,
        ),
      );
      await tester.pumpAndSettle();
      final chat = (await repo.chats().first).first;
      final team = (await repo.messages(chat.id).first).firstWhere(
        (message) => message.fromTeam && message.canReply,
      );
      final teamRow = find.byKey(ValueKey('message-${team.id}'));
      await tester.ensureVisible(teamRow);
      await tester.longPress(teamRow);
      await tester.pumpAndSettle();
      expect(find.text('Download'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Cancel reply'), findsOneWidget);
      await tester.tap(find.byTooltip('Cancel reply'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Cancel reply'), findsNothing);
      await tester.longPress(teamRow);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('inbox-field')),
        'My draft',
      );
      await tester.tap(find.byKey(const ValueKey('inbox-send')));
      await tester.pumpAndSettle();
      final sent = (await repo.messages(chat.id).first).last;
      expect(sent.replyTo, team.id);
      expect(find.text(team.text), findsWidgets);
      final row = find.byKey(ValueKey('message-${sent.id}'));
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Message actions')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-text-field')),
        '   ',
      );
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const ValueKey('edit-text-field')),
        'Corrected text',
      );
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Corrected text'), findsOneWidget);
      expect(find.textContaining('Edited'), findsOneWidget);
      expect((await repo.messages(chat.id).first).last.at, sent.at);
      await tester.longPress(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('This message was deleted'), findsOneWidget);
      expect((await repo.messages(chat.id).first).last.id, sent.id);
    },
  );

  test('Firestore candidate action ownership and live gate', () async {
    final db = FakeFirebaseFirestore();
    final chat = db.doc('conversations/a');
    await chat.set({'userId': 'u'});
    final at = Timestamp.fromDate(DateTime(2026, 12, 29));
    Future<void> seed(
      String id,
      String uid,
      String role, [
      Map<String, dynamic> extras = const {},
    ]) => chat.collection('messages').doc(id).set({
      'senderId': uid,
      'senderRole': role,
      'text': id,
      'createdAt': at,
      ...extras,
    });
    await seed('own', 'u', 'customer');
    await seed('team', 'staff', 'team');
    await seed('offer', 'u', 'customer', {'offerId': 'offer'});
    await seed('other', 'other', 'customer');
    final online = FirestoreClientRepository(db, 'u');
    await expectLater(online.deleteText('a', 'own'), throwsStateError);
    await expectLater(
      online.send('a', 'Reply', replyTo: 'team'),
      throwsStateError,
    );
    final candidate = FirestoreClientRepository(
      db,
      'u',
      textActionsEnabled: true,
    );
    for (final id in ['team', 'offer', 'other']) {
      await expectLater(candidate.deleteText('a', id), throwsStateError);
    }
    await candidate.editText('a', 'own', 'Edited');
    final edited = (await chat.collection('messages').doc('own').get()).data()!;
    expect(edited['createdAt'], at);
    expect(edited['text'], 'Edited');
    expect(edited['editedAt'], isNotNull);
    await candidate.deleteText('a', 'own');
    await expectLater(
      candidate.editText('a', 'own', 'Again'),
      throwsStateError,
    );
    final erased = (await chat.collection('messages').doc('own').get()).data()!;
    expect(erased['text'], 'Message deleted');
    expect(erased['createdAt'], at);
  });
}
