import 'package:clicksone_client_dashboard/client/client_app.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/client/screens/home_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

Future<DemoClientRepository> openDashboard(
  WidgetTester tester, {
  Size size = const Size(1440, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = DemoClientRepository();
  await tester.pumpWidget(
    ClientApp(
      auth: DemoClientAuth(loggedIn: true),
      repositoryFor: (_) => repository,
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('Logged out: log in only, no sign-up form', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ClientApp(
        auth: DemoClientAuth(),
        repositoryFor: (_) => DemoClientRepository(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byKey(const ValueKey('login-google')), findsOneWidget);
    expect(find.textContaining('Sign up'), findsNothing);
    expect(find.text('Get started on our website'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('login-error')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('login-email')),
      'sara@example.com',
    );
    await tester.enterText(find.byKey(const ValueKey('login-password')), 'x');
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('My orders'), findsOneWidget);
  });

  testWidgets('Logged in from the website: straight to the dashboard', (
    tester,
  ) async {
    await openDashboard(tester);
    expect(find.byKey(const ValueKey('header-logo')), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('Growth & Marketing'), findsOneWidget);
    expect(find.text('My orders'), findsOneWidget);
    expect(find.text('Inbox · ClicksOne Team'), findsOneWidget);
    expect(find.text('Hi, Sara'), findsOneWidget);
    expect(find.text('Business card'), findsOneWidget);
    expect(find.text('Loyalty points'), findsOneWidget);
    expect(find.text('Your projects at a glance'), findsNothing);
    expect(find.text('Profile strength'), findsNothing);
    expect(find.text('Popular with clients like you'), findsNothing);
    expect(find.text('Need a hand?'), findsNothing);
    // One page: the dashboard itself does not scroll on a computer.
    expect(
      find.descendant(
        of: find.byType(HomePage),
        matching: find.byWidgetPredicate(
          (w) => w is SingleChildScrollView && w.child is Column,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('My orders: active by default, the filter shows the rest', (
    tester,
  ) async {
    await openDashboard(tester);
    // Folded into one line so the inbox has the room.
    expect(find.text('1 active · 2 in total'), findsOneWidget);
    expect(find.byKey(const ValueKey('order-order-a1b2c3')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('orders-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('order-order-a1b2c3')), findsOneWidget);
    expect(find.byKey(const ValueKey('order-order-d4e5f6')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('orders-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed (1)').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('order-order-d4e5f6')), findsOneWidget);
    expect(find.byKey(const ValueKey('order-order-a1b2c3')), findsNothing);
  });

  testWidgets('The client accepts the team\'s offer in the inbox', (
    tester,
  ) async {
    final repository = await openDashboard(tester);
    expect(find.byKey(const ValueKey('offer-offer-1')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('accept-offer-1')));
    await tester.tap(find.byKey(const ValueKey('accept-offer-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('offer-answer-confirm')));
    await tester.pumpAndSettle();
    expect(repository.answered['offer-1'], isTrue);
    expect(find.byKey(const ValueKey('accept-offer-1')), findsNothing);
    expect(find.text('Accepted'), findsOneWidget);

    // View order opens the order's details and price.
    await tester.tap(find.byKey(const ValueKey('view-order-offer-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('order-details-offer-1')), findsOneWidget);
    expect(find.text('What you get'), findsOneWidget);
    expect(find.text('Expected delivery'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('order-total')),
        matching: find.text('\$15'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Sending a message and emoji in the inbox', (tester) async {
    await openDashboard(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('inbox-emoji')));
    await tester.tap(find.byKey(const ValueKey('inbox-emoji')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('emoji-👋')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('inbox-field')),
      'Thanks, looks great!',
    );
    await tester.tap(find.byKey(const ValueKey('inbox-send')));
    await tester.pumpAndSettle();
    expect(find.text('Thanks, looks great!'), findsOneWidget);
  });

  testWidgets('Opening the chat marks it read; the bell shows notices', (
    tester,
  ) async {
    final repository = await openDashboard(tester);
    final chats = await repository.chats().first;
    expect(chats.single.unreadForUser, 0);
    await tester.tap(find.byKey(const ValueKey('client-bell')));
    await tester.pumpAndSettle();
    expect(find.text('New custom offer from ClicksOne Team'), findsOneWidget);
  });

  testWidgets('A service from the menu puts a question in the inbox', (
    tester,
  ) async {
    await openDashboard(tester);
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-service-website-design')));
    await tester.pumpAndSettle();
    expect(find.text('Your specialist: Aksel'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('service-ask')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('inbox-field')),
    );
    expect(field.controller!.text, contains('Website & Web Design'));
  });

  testWidgets('Fits a phone screen', (tester) async {
    await openDashboard(tester, size: const Size(390, 844));
    expect(find.text('My orders'), findsOneWidget);
  });

  test(
    'Live data: a first message starts the chat with the ClicksOne Team',
    () async {
      final db = FakeFirebaseFirestore();
      final repository = FirestoreClientRepository(db, 'u1');
      final chatId = await repository.send(null, 'Hello!');
      final chat = await db.collection('conversations').doc(chatId).get();
      expect(chat['userId'], 'u1');
      expect(chat['title'], 'ClicksOne Team');
      expect(chat['unreadForTeam'], 1);
      final message = (await repository.messages(chatId).first).single;
      expect(message.text, 'Hello!');
      expect(message.fromTeam, isFalse);
    },
  );

  test('Live data: answering an offer tells the team', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('offers').doc('o1').set({
      'userId': 'u1',
      'conversationId': 'c1',
      'serviceTitle': 'Logo',
      'price': 50,
      'deliveryDays': 2,
      'status': 'pending',
      'teamSeen': true,
      'createdAt': Timestamp.now(),
    });
    final repository = FirestoreClientRepository(db, 'u1');
    final offer = (await repository.offers().first).single;
    await repository.answerOffer(offer, accept: true);
    final saved = await db.collection('offers').doc('o1').get();
    expect(saved['status'], 'accepted');
    expect(saved['teamSeen'], isFalse);
    expect(OfferStatus.fromValue(saved['status']), OfferStatus.accepted);
  });
}
