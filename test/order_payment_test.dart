import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/client/screens/payment_dialog.dart';
import 'package:clicksone_client_dashboard/features/payments/order_payments.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'client_dashboard_test.dart' show openDashboard;
import 'support/demo_data.dart';

/// A card gateway that answers with the outcomes it is given.
class _Cards implements OrderPayments {
  _Cards(this.outcomes);

  final List<PaymentOutcome> outcomes;

  @override
  bool get takesCards => true;

  @override
  bool supportsCurrency(String currency) => currency == 'USD';

  @override
  Future<PaymentOutcome> pay(ServiceOrder order) async => outcomes.removeAt(0);
}

Future<void> _accept(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('accept-offer-1')));
  await tester.tap(find.byKey(const ValueKey('accept-offer-1')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('offer-answer-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(1440, 1000), Size(390, 844)]) {
    testWidgets('Accept, ask for payment details, paid (${size.width})', (
      tester,
    ) async {
      final repository = await openDashboard(tester, size: size);
      await _accept(tester);

      // The order is in My orders, waiting for payment.
      await tester.ensureVisible(find.byKey(const ValueKey('orders-toggle')));
      await tester.tap(find.byKey(const ValueKey('orders-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('order-offer-1')), findsOneWidget);
      expect(find.text('AWAITING PAYMENT'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pay-order-offer-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payment-summary')), findsOneWidget);
      expect(find.byKey(const ValueKey('payment-by-team')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('payment-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payment-requested')), findsOneWidget);

      // The team marks it as paid: the open window follows.
      repository.teamMarksPaid('offer-1');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payment-confirmed')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('payment-done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-order-offer-1')), findsNothing);
      expect(find.byKey(const ValueKey('pay-offer-1')), findsNothing);
    });
  }

  testWidgets('With a card gateway: cancelled, failed, then processing', (
    tester,
  ) async {
    final repository = DemoClientRepository(enrollInCheckout: true);
    final offer = (await repository.offers().first).single;
    await repository.answerOffer(offer, accept: true);
    final gateway = _Cards([
      PaymentOutcome.cancelled,
      PaymentOutcome.failed,
      PaymentOutcome.processing,
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentDialog(
          orderId: 'offer-1',
          repository: repository,
          payments: gateway,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pay Now · \$15'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payment-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Payment cancelled'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payment-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('did not go through'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payment-submit')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('payment-processing')), findsOneWidget);
    // Only the order itself says it is paid.
    expect(find.byKey(const ValueKey('payment-confirmed')), findsNothing);
  });

  test('Live data: one offer makes one order at the offer\'s price', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('offers').doc('o1').set({
      'userId': 'u1',
      'conversationId': 'c1',
      'serviceId': 'logo',
      'serviceTitle': 'Logo',
      'price': 50,
      'deliveryDays': 1,
      'revisions': 2,
      'status': 'pending',
      'createdAt': Timestamp.now(),
    });
    final repository = FirestoreClientRepository(db, 'u1');
    final offer = (await repository.offers().first).single;
    await repository.answerOffer(offer, accept: true);
    await repository.ensureOfferOrder(offer);
    final order = (await repository.orders().first).single;
    expect(order.id, 'o1');
    expect(order.price, 50);
    expect(order.deliveryTime, '1 day');
    expect(order.revisions, 2);
    expect(order.status, OrderStatus.awaitingPayment);
    expect(order.isPaid, isFalse);
    expect(dueDate(order), isNull);

    await repository.requestPayment(order);
    final asked = (await repository.orders().first).single;
    expect(asked.paymentRequested, isTrue);
    expect(asked.isPaid, isFalse);
  });

  test('Live data: declining makes no order', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('offers').doc('o1').set({
      'userId': 'u1',
      'status': 'pending',
      'price': 5,
    });
    final repository = FirestoreClientRepository(db, 'u1');
    final offer = (await repository.offers().first).single;
    await repository.answerOffer(offer, accept: false);
    expect(await repository.orders().first, isEmpty);
  });
}
