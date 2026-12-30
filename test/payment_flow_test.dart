import 'package:clicksone_client_dashboard/app/theme.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/client/screens/home_page.dart';
import 'package:clicksone_client_dashboard/client/screens/payment_dialog.dart';
import 'package:clicksone_client_dashboard/client/screens/payment_status.dart';
import 'package:clicksone_client_dashboard/features/payments/order_payments.dart';
import 'package:clicksone_client_dashboard/features/payments/payment_policy.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';
import 'support/payment_fixture.dart';

Finder key(String value) => find.byKey(ValueKey(value));

Future<void> show(
  WidgetTester tester,
  ClientRepository repo,
  ServiceOrder order, {
  OrderPayments? bank,
  ChatOffer? offer,
  DateTime Function()? now,
  bool dark = false,
  Size size = const Size(1280, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (repo is DemoClientRepository) repo.publishOrder(order);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? ClicksoneTheme.dark : ClicksoneTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showOrderPayment(
              context,
              orderId: order.id,
              initial: order,
              repository: repo,
              payments: bank,
              offer: offer,
              now: now,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  final start = DateTime.utc(2035, 3, 1, 20);
  for (final expiry in [96, 72]) {
    test('Backend schedule 24/${expiry - 24}/$expiry and exact cutoff', () {
      final data = paymentFixture(accepted: start, expiryHours: expiry);
      final o = fixtureOrder(data);
      expect(
        o.firstReminderDueAt!.toUtc(),
        start.add(const Duration(hours: 24)),
      );
      expect(
        o.finalReminderDueAt!.toUtc(),
        start.add(Duration(hours: expiry - 24)),
      );
      final deadline = o.paymentDueAt!;
      expect(deadline.difference(o.finalReminderDueAt!).inHours, 24);
      expect(
        o.canCheckout(deadline.subtract(const Duration(milliseconds: 1))),
        isTrue,
      );
      expect(o.canCheckout(deadline), isFalse);
      expect(o.paymentState(deadline), PaymentState.expired);
      expect(o.status, OrderStatus.awaitingPayment);
      expect(
        timeRemaining(deadline.difference(start)),
        '${expiry ~/ 24}d 0h 0m remaining',
      );
      expect(timeRemaining(const Duration(seconds: 2)), '0d 0h 1m remaining');
    });
  }
  test(
    'Whole units, offers, historical purchases, and separate invested totals',
    () {
      final usd = fixtureOrder(
        paymentFixture(accepted: start, payment: 'paid', status: 'in_progress'),
      );
      final pkr = fixtureOrder(
        paymentFixture(
          accepted: start,
          payment: 'paid',
          pkr: true,
          status: 'completed',
        ),
      );
      final refunded = fixtureOrder(
        paymentFixture(
          accepted: start,
          payment: 'refunded',
          status: 'in_progress',
        ),
      );
      final purchase = ServiceOrder.fromMap('old', {
        'status': 'completed',
        'price': 49,
        'paymentStore': 'store',
        'paymentProductId': 'sku',
      });
      expect(purchase.formattedPrice, '\$49');
      expect(purchase.paymentProductId, 'sku');
      expect(purchase.paymentStore, 'store');
      expect(purchase.canRequestDetails(start), isFalse);
      expect(purchase.canCheckout(start), isFalse);
      expect(
        investedTotals([usd, pkr, refunded, purchase]),
        '\$549\nRs. 75,000',
      );
      expect(refunded.status, OrderStatus.inProgress);
      expect(
        ChatOffer.fromMap('old', {
          'price': 75000,
          'currency': 'PKR',
        }).priceLabel,
        'Rs. 75,000',
      );
    },
  );
  test('Optional server metadata survives a delivery update', () {
    final data =
        paymentFixture(accepted: start, payment: 'paid', status: 'in_progress')
          ..addAll({
            'paymentProvider': 'test-bank',
            'paymentConfirmedBy': 'team',
            'paymentRequestedAt': Timestamp.fromDate(start),
            'firstReminderAt': start,
            'finalReminderAt': start,
            'lastReminderAt': start,
          });
    final o = fixtureOrder(data).copyWith(status: OrderStatus.delivered);
    expect(o.paymentConfirmedBy, 'team');
    expect(o.paymentProvider, 'test-bank');
    expect(o.paymentTransactionId, 'TEST-4827-0102');
    expect(o.firstReminderAt!.toUtc(), start);
    expect(o.finalReminderAt, o.lastReminderAt);
    expect(o.paymentRequestedAt!.toUtc(), start);
    expect(o.canRequestRevision, isTrue);
  });
  test('Unconfirmed, unsupported and malformed orders fail closed', () {
    for (final field in <String, dynamic>{
      'paymentStatus': null,
      'paymentDueAt': 'invalid',
      'currency': 'EUR',
      'price': -1,
      'paymentFlowVersion': '1',
      'paymentMethod': 'other',
      'paymentReviewRequired': true,
      'paymentRequestedAt': start,
      'paymentStore': 'apple',
      'status': 'cancelled',
      'paidAt': start,
    }.entries) {
      final o = fixtureOrder(
        paymentFixture(accepted: start)..[field.key] = field.value,
      );
      expect(o.canCheckout(start), isFalse, reason: field.key);
      expect(o.canRequestDetails(start), isFalse, reason: field.key);
    }
    for (final status in [
      null,
      'disputed',
      'partially_refunded',
      'processing',
      'verifying',
      'requested',
    ]) {
      final order = fixtureOrder(
        paymentFixture(accepted: start, payment: status),
      );
      expect(order.canCheckout(start), isFalse);
      if (status == 'processing' || status == 'verifying') {
        expect(order.canCancel, isFalse);
        expect(
          order.paymentState(start.add(const Duration(days: 10))),
          PaymentState.processing,
        );
      }
    }
    final noDeadline = fixtureOrder(
      paymentFixture(accepted: start)..remove('paymentDueAt'),
    );
    expect(noDeadline.canCheckout(start), isFalse);
    expect(noDeadline.canRequestDetails(start), isFalse);
  });
  test(
    'Accepting PKR preserves the create contract and rejects stale manual writes',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('offers').doc('offerPKR123').set({
        'userId': 'client-1',
        'price': 75000,
        'currency': 'PKR',
        'status': 'pending',
        'serviceTitle': 'Design',
        'serviceId': 'design',
        'conversationId': 'chat-1',
        'deliveryDays': 7,
        'createdAt': Timestamp.now(),
      });
      final repo = FirestoreClientRepository(db, 'client-1');
      await repo.answerOffer((await repo.offers().first).single, accept: true);
      final ref = db.collection('orders').doc('offerPKR123');
      final legacy = (await repo.orders().first).single;
      expect(legacy.formattedPrice, 'Rs. 75,000');
      expect(
        (await ref.get()).data()!.keys,
        unorderedEquals([
          'userId',
          'offerId',
          'serviceId',
          'serviceTitle',
          'specialistName',
          'packageId',
          'packageName',
          'packageDetails',
          'price',
          'currency',
          'deliveryTime',
          'revisions',
          'requirements',
          'status',
          'paymentStatus',
          'conversationId',
          'createdAt',
          'updatedAt',
        ]),
      );
      await ref.update({'paymentFlowVersion': 1});
      await expectLater(
        repo.requestPayment(legacy),
        throwsA(isA<StateError>()),
      );
      expect((await ref.get()).data()!['paymentStatus'], 'unpaid');
    },
  );

  for (final dark in [false, true]) {
    for (final width in [360.0, 1440.0]) {
      testWidgets(
        'Production checkout unavailable, PKR and local deadline, dark $dark width $width',
        (tester) async {
          final o = fixtureOrder(
            paymentFixture(accepted: DateTime.now(), pkr: true),
          );
          await show(
            tester,
            DemoClientRepository(),
            o,
            dark: dark,
            size: Size(width, width == 360 ? 740 : 950),
          );
          expect(find.text('offerPKR123'), findsOneWidget);
          expect(find.text('Rs. 75,000'), findsOneWidget);
          expect(
            find.textContaining(formatOrderDate(o.paymentDueAt!)),
            findsOneWidget,
          );
          expect(key('checkout-unavailable'), findsOneWidget);
          expect(key('payment-by-team'), findsNothing);
          expect(
            tester.widget<FilledButton>(key('payment-submit')).onPressed,
            isNull,
          );
          expect(find.byType(TextField), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'A single attempt, redirect is not confirmation, verified success opens order',
    (tester) async {
      final bank = TestBank();
      final repo = DemoClientRepository();
      final data = paymentFixture(accepted: DateTime.now());
      await show(tester, repo, fixtureOrder(data), bank: bank);
      expect(find.text('Pay Now · \$500'), findsOneWidget);
      final submit = tester
          .widget<FilledButton>(key('payment-submit'))
          .onPressed!;
      submit();
      submit();
      await tester.pump();
      expect(bank.attempts, 1);
      expect(key('payment-submit'), findsNothing);
      bank.result.complete(PaymentOutcome.processing);
      await tester.pump();
      expect(find.text('Verifying your payment'), findsOneWidget);
      expect(find.text('Payment Successful'), findsNothing);
      repo.publishOrder(fixtureOrder({...data, 'paymentStatus': 'processing'}));
      await tester.pump();
      await tester.tap(key('payment-done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      repo.publishOrder(
        fixtureOrder({
          ...data,
          'paymentStatus': 'paid',
          'status': 'in_progress',
          'paidAt': DateTime.now(),
          'paymentTransactionId': 'TEST-4827-0102',
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment Successful'), findsOneWidget);
      expect(find.text('TEST-4827-0102'), findsOneWidget);
      expect(find.text('In Progress'), findsOneWidget);
      await tester.tap(find.text('View Order'));
      await tester.pumpAndSettle();
      expect(key('review-dialog'), findsOneWidget);
    },
  );
  testWidgets(
    'Interrupted checkout waits for a verified failure before retry',
    (tester) async {
      final bank = TestBank();
      final repo = DemoClientRepository();
      final data = paymentFixture(accepted: DateTime.now());
      await show(tester, repo, fixtureOrder(data), bank: bank);
      await tester.tap(key('payment-submit'));
      bank.result.completeError(Exception('offline'));
      await tester.pump();
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      repo.publishOrder(fixtureOrder({...data, 'paymentStatus': 'failed'}));
      await tester.pumpAndSettle();
      expect(find.text('Payment Failed'), findsOneWidget);
      expect(find.text('Retry Payment'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(key('payment-submit')).onPressed,
        isNotNull,
      );
      repo.publishOrder(
        fixtureOrder({
          ...data,
          'paymentStatus': 'failed',
          'paymentDueAt': DateTime.now().subtract(const Duration(seconds: 1)),
        }),
      );
      await tester.pumpAndSettle();
      expect(key('payment-expired'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
    },
  );
  testWidgets(
    'Review overrides the clock, cancellation reason, refund and unknown status',
    (tester) async {
      final repo = DemoClientRepository();
      final then = DateTime.now().subtract(const Duration(days: 7));
      final expired = paymentFixture(accepted: then, status: 'cancelled');
      await show(tester, repo, fixtureOrder(expired), bank: TestBank());
      expect(key('payment-expired'), findsOneWidget);
      expect(find.text('Payment deadline passed'), findsOneWidget);
      expect(find.text('Cancelled on'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      repo.publishOrder(
        fixtureOrder({
          ...expired,
          'paymentReviewRequired': true,
          'paymentStatus': 'paid',
        }),
      );
      await tester.pumpAndSettle();
      expect(key('payment-review'), findsOneWidget);
      expect(key('payment-expired'), findsNothing);
      expect(key('payment-confirmed'), findsNothing);
      expect(key('payment-submit'), findsNothing);
      repo.publishOrder(
        fixtureOrder(
          paymentFixture(
            accepted: then,
            status: 'in_progress',
            payment: 'refunded',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key('payment-refunded'), findsOneWidget);
      expect(find.text('Refunded on'), findsOneWidget);
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('\$500'), findsOneWidget);
      for (final value in ['unknown', null]) {
        repo.publishOrder(
          fixtureOrder(paymentFixture(accepted: then, payment: value)),
        );
        await tester.pumpAndSettle();
        expect(key('payment-unknown'), findsOneWidget);
        expect(key('payment-submit'), findsNothing);
      }
    },
  );
  testWidgets(
    'All order notices open the correct current summary, including stale reminders',
    (tester) async {
      final repo = DemoClientRepository();
      final now = DateTime.now();
      repo.publishOrder(fixtureOrder(paymentFixture(accepted: now)));
      repo.publishOrder(fixtureOrder(paymentFixture(accepted: now, pkr: true)));
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            user: const ClientUser(
              uid: 'client-1',
              name: 'Test',
              email: 'test@example.test',
            ),
            repository: repo,
            onLogOut: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final title in [
        'Payment reminder',
        'Final payment warning',
        'Payment expired',
        'Payment confirmed',
        'Refund issued',
      ]) {
        final payment = switch (title) {
          'Payment confirmed' => 'paid',
          'Refund issued' => 'refunded',
          _ => 'unpaid',
        };
        final status = title == 'Payment expired'
            ? 'cancelled'
            : payment == 'unpaid'
            ? 'awaiting_payment'
            : 'in_progress';
        repo.publishOrder(
          fixtureOrder(
            paymentFixture(
              accepted: now,
              pkr: true,
              payment: payment,
              status: status,
            ),
          ),
        );
        repo.addNotice(
          ClientNotice(
            id: title,
            type: 'order',
            orderId: 'offerPKR123',
            title: title,
            body: 'Order update',
            at: now,
            conversationId: 'chat-1',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(key('client-bell'));
        await tester.pumpAndSettle();
        await tester.tap(key('notice-$title'));
        await tester.pumpAndSettle();
        expect(find.text('offerPKR123'), findsOneWidget);
        expect(find.text('Rs. 75,000'), findsOneWidget);
        if (status == 'awaiting_payment') {
          expect(key('payment-deadline'), findsOneWidget);
        } else {
          expect(key('payment-submit'), findsNothing);
        }
        await tester.tap(find.byTooltip('Close summary'));
        await tester.pumpAndSettle();
      }
    },
  );
}
