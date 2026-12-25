import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/features/orders/data/order_reviews.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'client_dashboard_test.dart' show openDashboard;
import 'support/demo_data.dart';

/// Opens the dashboard with a paid custom order that was just delivered.
Future<DemoClientRepository> _delivered(
  WidgetTester tester, {
  Size size = const Size(1440, 1000),
  int revisions = 2,
}) async {
  final repository = await openDashboard(tester, size: size);
  final offer = (await repository.offers().first).single;
  await repository.answerOffer(
    ChatOffer(
      id: offer.id,
      userId: offer.userId,
      conversationId: offer.conversationId,
      serviceId: offer.serviceId,
      serviceTitle: offer.serviceTitle,
      description: offer.description,
      price: offer.price,
      deliveryDays: offer.deliveryDays,
      revisions: revisions,
      status: offer.status,
      createdAt: offer.createdAt,
    ),
    accept: true,
  );
  repository
    ..teamMarksPaid('offer-1')
    ..teamDelivers('offer-1');
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await Scrollable.maybeOf(
    tester.element(target),
  )?.position.ensureVisible(tester.renderObject(target), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<ServiceOrder> _order(DemoClientRepository repository) async =>
    (await repository.orders().first).firstWhere((o) => o.id == 'offer-1');

void main() {
  for (final size in const [Size(1440, 1000), Size(390, 844)]) {
    testWidgets('Revisions until none are left, then accept (${size.width})', (
      tester,
    ) async {
      final repository = await _delivered(tester, size: size);
      // A delivery to review is among the active orders.
      await _tap(tester, 'orders-toggle');
      await _tap(tester, 'review-order-offer-1');
      expect(find.text('2 of 2 left'), findsOneWidget);

      for (final n in [1, 2]) {
        await _tap(tester, 'review-revise');
        // Nothing to send without a description.
        final send = find.byKey(const ValueKey('revision-send'));
        expect(tester.widget<FilledButton>(send).onPressed, isNull);
        await tester.enterText(
          find.byKey(const ValueKey('revision-description')),
          'Change number $n',
        );
        await tester.pumpAndSettle();
        await _tap(tester, 'revision-send');
        expect((await _order(repository)).status, OrderStatus.inProgress);
        expect(find.byKey(const ValueKey('review-accept')), findsNothing);
        expect(find.byKey(const ValueKey('review-revise')), findsNothing);
        expect(find.text('Change number $n'), findsOneWidget);
        // The open window follows the team's next delivery.
        repository.teamDelivers('offer-1');
        await tester.pumpAndSettle();
      }
      expect(find.text('0 of 2 left'), findsOneWidget);
      expect(find.byKey(const ValueKey('review-revise')), findsNothing);

      await _tap(tester, 'review-accept');
      await _tap(tester, 'review-accept-confirm');
      final order = await _order(repository);
      expect(order.status, OrderStatus.completed);
      expect(order.teamSeen, isFalse);
      expect(find.byKey(const ValueKey('review-accept')), findsNothing);
      expect(find.textContaining('completed'), findsWidgets);
      await _tap(tester, 'review-close');
    });
  }

  testWidgets('An offer without revisions can only be accepted', (
    tester,
  ) async {
    await _delivered(tester, revisions: 0);
    await _tap(tester, 'orders-toggle');
    await _tap(tester, 'review-order-offer-1');
    expect(find.text('Not included in this offer'), findsOneWidget);
    expect(find.byKey(const ValueKey('review-accept')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-revise')), findsNothing);
  });

  testWidgets('A failed request says so and keeps the text', (tester) async {
    final repository = await _delivered(tester);
    await _tap(tester, 'orders-toggle');
    await _tap(tester, 'review-order-offer-1');
    await _tap(tester, 'review-revise');
    await tester.enterText(
      find.byKey(const ValueKey('revision-description')),
      'Please make it blue',
    );
    await tester.pumpAndSettle();
    repository.reviewError = Exception('offline');
    await _tap(tester, 'revision-send');
    expect(find.byKey(const ValueKey('review-problem')), findsOneWidget);
    expect(find.text('Please make it blue'), findsOneWidget);
    expect((await _order(repository)).revisionsUsed, 0);
  });

  testWidgets('The delivery notice opens the review', (tester) async {
    final repository = await _delivered(tester);
    repository.addNotice(
      ClientNotice(
        id: 'n2',
        title: 'Order delivered',
        body: 'Please review it.',
        at: DateTime.now(),
        type: 'order',
        conversationId: 'chat-1',
        orderId: 'offer-1',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order delivered'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('review-dialog')), findsOneWidget);
  });

  testWidgets('Package orders have no review button', (tester) async {
    await openDashboard(tester);
    await _tap(tester, 'orders-toggle');
    expect(find.byKey(const ValueKey('order-order-a1b2c3')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('review-order-order-a1b2c3')),
      findsNothing,
    );
    expect(find.text('\$300 · One payment'), findsOneWidget);
  });

  group('Live data', () {
    late FakeFirebaseFirestore db;
    late FirestoreClientRepository repository;
    setUp(() {
      db = FakeFirebaseFirestore();
      repository = FirestoreClientRepository(db, 'u1');
    });

    Future<ServiceOrder> save([Map<String, Object?> over = const {}]) async {
      await db.collection('orders').doc('o1').set({
        'userId': 'u1',
        'offerId': 'o1',
        'serviceTitle': 'Logo',
        'price': 50,
        'revisions': 1,
        'status': 'delivered',
        'paymentStatus': 'paid',
        'conversationId': 'c1',
        'createdAt': Timestamp.now(),
        ...over,
      });
      return (await repository.orders().first).single;
    }

    Future<ServiceOrder> fresh() async =>
        (await repository.orders().first).single;

    test('a revision is counted and saved with its description', () async {
      final order = await save();
      await repository.requestRevision(order, '  Darker, please ');
      final after = await fresh();
      expect(after.status, OrderStatus.inProgress);
      expect(after.revisionsUsed, 1);
      expect(after.revisionRequested, isTrue);
      expect(dueDate(after), isNull);
      final list = await repository.revisions('o1').first;
      expect(list.single.description, 'Darker, please');
      // The same screen again: refused, nothing counted twice.
      await expectLater(
        repository.requestRevision(order, 'Again'),
        throwsA(isA<OrderReviewException>()),
      );
      expect((await fresh()).revisionsUsed, 1);
      // Delivered again: no revisions left.
      await db.collection('orders').doc('o1').update({'status': 'delivered'});
      await expectLater(
        repository.requestRevision(order, 'More'),
        throwsA(isA<OrderReviewException>()),
      );
    });

    test('no revision without a description, allowance or payment', () async {
      final tries = <(Map<String, Object?>, String)>[
        ({}, '   '),
        ({}, 'x' * 2001),
        ({'revisions': 0}, 'x'),
        ({'revisions': null}, 'x'),
        ({'offerId': null}, 'x'),
        ({'paymentStatus': 'unpaid'}, 'x'),
        ({'status': 'completed'}, 'x'),
        ({'status': 'cancelled'}, 'x'),
      ];
      for (final (over, text) in tries) {
        final order = await save(over);
        await expectLater(
          repository.requestRevision(order, text),
          throwsA(isA<OrderReviewException>()),
          reason: '$over',
        );
        expect(await repository.revisions('o1').first, isEmpty);
      }
    });

    test('accepting completes the order once', () async {
      final order = await save();
      await repository.acceptDelivery(order);
      final after = await fresh();
      expect(after.status, OrderStatus.completed);
      expect(after.completedAt, isNotNull);
      expect(after.teamSeen, isFalse);
      await expectLater(
        repository.acceptDelivery(order),
        throwsA(isA<OrderReviewException>()),
      );
      await expectLater(
        repository.requestRevision(order, 'Too late'),
        throwsA(isA<OrderReviewException>()),
      );
      final notices = await repository.notices().first;
      expect(notices.single.title, 'Order completed');
    });
  });
}
