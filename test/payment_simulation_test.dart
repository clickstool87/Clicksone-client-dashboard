import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/features/payments/order_payments.dart';
import 'package:clicksone_client_dashboard/features/payments/payment_policy.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payment_flow_test.dart' show key, show;
import 'support/demo_data.dart';
import 'support/payment_fixture.dart';
import 'support/payment_simulation.dart';

Future<PaymentSimulation> scenario({bool pkr = false, int hours = 96}) async {
  final sim = PaymentSimulation(pkr: pkr, expiryHours: hours);
  await sim.accept();
  await sim.enroll();
  return sim;
}

Future<void> open(
  WidgetTester tester,
  PaymentSimulation sim, {
  OrderPayments? bank,
}) async {
  await show(
    tester,
    sim.repository,
    await sim.order(),
    size: const Size(390, 844),
    dark: true,
    offer: sim.offer,
    bank: bank ?? sim,
    now: sim.now,
  );
}

void main() {
  for (final pkr in [false, true]) {
    final id = pkr ? 'offerPKR123' : 'offer123';
    final amount = pkr ? 75000 : 500;
    final currency = pkr ? 'PKR' : 'USD';
    test(
      '$id starts from the actual Firestore batch and becomes paid only after verified success',
      () async {
        final sim = PaymentSimulation(pkr: pkr);
        await sim.accept();
        final original = (await sim.orderRef.get()).data()!;
        expect(sim.orderRef.path, 'orders/$id');
        expect(original.length, 18);
        expect(original['paymentStatus'], 'unpaid');
        expect(original['status'], 'awaiting_payment');
        expect(original['price'], amount);
        expect(original['currency'], currency);
        expect(original.containsKey('paymentFlowVersion'), isFalse);
        expect(sim.offer.respondedAt!.toUtc(), PaymentSimulation.start);
        sim.advance(const Duration(minutes: 45));
        await sim.enroll();
        final initial = await sim.order();
        expect(
          initial.paymentDueAt!.toUtc(),
          PaymentSimulation.start.add(const Duration(hours: 96)),
        );
        expect(await sim.pay(initial), PaymentOutcome.processing);
        expect(sim.redirect(), PaymentOutcome.processing);
        expect(await sim.pay(initial), PaymentOutcome.processing);
        expect(sim.attempts, 1);
        final processing = await sim.order();
        expect(processing.paymentStatus, 'processing');
        expect(processing.canCancel, isFalse);
        expect(processing.canCheckout(sim.now()), isFalse);
        expect(processing.status, OrderStatus.awaitingPayment);
        sim.advance(const Duration(minutes: 15));
        await sim.verify(event: 'success-1', attempt: 1, paid: true);
        await sim.verify(event: 'success-1', attempt: 1, paid: true);
        await sim.verify(event: 'stale-failure', attempt: 1, paid: false);
        final paid = await sim.order();
        expect(paid.paymentStatus, 'paid');
        expect(paid.status, OrderStatus.inProgress);
        expect(paid.paymentTransactionId, 'TEST-$id-1');
        expect(paid.paidAt!.toUtc(), sim.now());
        final record = (await sim.orderRef.get()).data()!;
        expect(record.keys, isNot(contains('paymentReference')));
        expect(record.keys, isNot(contains('eventId')));
        expect((record['updatedAt'] as Timestamp).toDate().toUtc(), sim.now());
        expect((await sim.notices.get()).docs.single.id, '${id}_paid');
        await sim.refund();
        await sim.refund();
        final refunded = await sim.order();
        expect(refunded.status, OrderStatus.inProgress);
        expect(refunded.paymentStatus, 'refunded');
        expect(refunded.refundedAt!.toUtc(), sim.now());
        expect((await sim.notices.get()).docs.length, 2);
        expect(refunded.canCheckout(sim.now()), isFalse);
      },
    );
    testWidgets(
      '$id shows the accepted amount, failed retry and verified result using the real order stream',
      (tester) async {
        final sim = await scenario(pkr: pkr);
        await open(tester, sim);
        expect(find.text(pkr ? 'Rs. 75,000' : '\$500'), findsOneWidget);
        expect(find.text(sim.offer.description), findsOneWidget);
        await tester.tap(key('payment-submit'));
        await tester.pump();
        expect(key('payment-processing'), findsOneWidget);
        await sim.verify(event: 'failure', attempt: 1, paid: false);
        await tester.pumpAndSettle();
        expect((await sim.order()).status, OrderStatus.awaitingPayment);
        expect(find.text('Retry Payment'), findsOneWidget);
        await tester.tap(key('payment-submit'));
        await tester.pump();
        expect(sim.attempts, 2);
        await sim.verify(event: 'stale', attempt: 1, paid: false);
        expect((await sim.order()).paymentStatus, 'processing');
        await sim.verify(event: 'success', attempt: 2, paid: true);
        await tester.pumpAndSettle();
        expect(key('payment-confirmed'), findsOneWidget);
        expect(find.text('In Progress'), findsOneWidget);
        expect(key('payment-submit'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'Simultaneous checkout starts share a single open bank attempt',
    () async {
      final sim = await scenario();
      final snapshot = await sim.order();
      final outcomes = await Future.wait([
        sim.pay(snapshot),
        sim.pay(snapshot),
      ]);
      expect(outcomes, [PaymentOutcome.processing, PaymentOutcome.processing]);
      expect(sim.attempts, 1);
      await sim.verify(event: 'paid-once', attempt: 1, paid: true);
      expect((await sim.order()).isPaid, isTrue);
      await expectLater(sim.pay(snapshot), throwsStateError);
      expect((await sim.notices.get()).docs.length, 1);
    },
  );

  for (final hours in [96, 72]) {
    test(
      'UTC schedule $hours hours, one notice per stage and bank recheck',
      () async {
        final sim = await scenario(hours: hours);
        sim.advance(const Duration(hours: 23));
        await sim.tick();
        expect((await sim.notices.get()).docs, isEmpty);
        sim.advance(const Duration(hours: 1));
        await sim.tick();
        await sim.tick();
        final first = await sim.order();
        expect(first.firstReminderAt!.toUtc(), sim.now());
        expect(first.lastReminderAt, first.firstReminderAt);
        expect(first.finalReminderAt, isNull);
        sim.advance(Duration(hours: hours - 48));
        await sim.tick();
        await sim.tick();
        final last = await sim.order();
        expect(last.finalReminderAt!.toUtc(), sim.now());
        expect(last.lastReminderAt, last.finalReminderAt);
        final reminders = (await sim.notices.get()).docs;
        expect(
          reminders.map((n) => n.id),
          unorderedEquals(['offer123_first', 'offer123_final']),
        );
        for (final notice in reminders) {
          expect(
            notice.reference.path,
            'users/client-1/notifications/${notice.id}',
          );
          expect(
            notice.data().keys,
            unorderedEquals([
              'type',
              'title',
              'body',
              'orderId',
              'conversationId',
              'read',
              'createdAt',
            ]),
          );
          expect(notice['type'], 'order');
          expect(notice['title'], 'Payment reminder');
          expect(
            notice['body'],
            contains(last.paymentDueAt!.toUtc().toIso8601String()),
          );
          expect(notice['orderId'], 'offer123');
          expect(notice['conversationId'], 'chat-1');
          expect(notice['read'], false);
          expect(notice['createdAt'], isA<Timestamp>());
        }
        sim.advance(const Duration(hours: 24));
        await sim.tick(bankClear: false);
        expect(sim.bankChecks, 1);
        expect((await sim.order()).awaitsPayment, isTrue);
        await sim.tick();
        await sim.tick();
        final expired = await sim.order();
        expect(expired.status, OrderStatus.cancelled);
        expect(expired.paymentStatus, 'unpaid');
        expect(expired.cancellationReason, 'payment_expired');
        expect(expired.cancelledBy, 'system');
        expect(expired.cancelledAt!.toUtc(), sim.now());
        expect((await sim.notices.get()).docs.length, 3);
      },
    );
  }

  test(
    'Delayed final skips first, extends grace to 24 hours, failed expiry retains work history and a late charge goes to review',
    () async {
      final sim = await scenario();
      await sim.pay(await sim.order());
      await sim.verify(event: 'failed', attempt: 1, paid: false);
      sim.advance(const Duration(hours: 100));
      await sim.tick();
      await sim.tick();
      final extended = await sim.order();
      expect(extended.firstReminderAt, isNull);
      expect(extended.finalReminderAt!.toUtc(), sim.now());
      expect(
        extended.paymentDueAt!.difference(extended.finalReminderAt!),
        const Duration(hours: 24),
      );
      expect(
        extended.finalReminderDueAt!.toUtc(),
        PaymentSimulation.start.add(const Duration(hours: 72)),
      );
      expect((await sim.notices.get()).docs.single.id, 'offer123_final');
      sim.advance(const Duration(hours: 23, minutes: 59));
      await sim.tick();
      expect((await sim.order()).canCheckout(sim.now()), isTrue);
      sim.advance(const Duration(minutes: 1));
      await sim.tick();
      expect((await sim.order()).paymentStatus, 'failed');
      await sim.verify(event: 'late', attempt: 1, paid: true);
      final held = await sim.order();
      expect(held.paymentReviewRequired, isTrue);
      expect(held.paymentState(sim.now()), PaymentState.review);
      expect(held.status, OrderStatus.cancelled);
      expect(held.canCheckout(sim.now()), isFalse);
      expect((await sim.notices.get()).docs.length, 2);
    },
  );
  test(
    'Automation skips unknown, non-enrolled, processing, held and paid orders',
    () async {
      for (final patch in <Map<String, dynamic>>[
        {'paymentFlowVersion': null},
        {'offerId': 'other'},
        {'price': 501},
        {'currency': 'PKR'},
        {'paymentConfirmedBy': 'team'},
        {'cancelledBy': 'system'},
        {'paymentRequestedAt': Timestamp.fromDate(PaymentSimulation.start)},
        {'paymentStatus': 'requested'},
        {'paymentStatus': 'verifying'},
        {'paymentStatus': 'processing'},
        {'paymentStatus': 'paid'},
        {'paymentStatus': 'refunded'},
        {'paymentStatus': 'unknown'},
        {'paymentStatus': null},
        {'paymentDueAt': null},
        {'paymentReviewRequired': true},
        {'status': 'in_progress'},
      ]) {
        final sim = await scenario();
        await sim.orderRef.update(patch);
        sim.advance(const Duration(hours: 110));
        await sim.tick();
        expect(
          (await sim.notices.get()).docs,
          isEmpty,
          reason: patch.toString(),
        );
        expect(sim.bankChecks, 0);
      }
      expect(
        () => PaymentSimulation(expiryHours: 72, finalHours: 50),
        throwsArgumentError,
      );
    },
  );
  test(
    'Processing across expiry and a late success never start work',
    () async {
      final sim = await scenario();
      await sim.pay(await sim.order());
      sim.advance(const Duration(hours: 96));
      await sim.tick();
      expect((await sim.order()).paymentStatus, 'processing');
      await sim.verify(event: 'late', attempt: 1, paid: true);
      final held = await sim.order();
      expect(held.paymentState(sim.now()), PaymentState.review);
      expect(held.status, OrderStatus.awaitingPayment);
      expect(held.canCancel, isFalse);
      expect((await sim.notices.get()).docs, isEmpty);
    },
  );

  testWidgets(
    'Fake clock displays the final warning and stops retry at the absolute deadline',
    (tester) async {
      final sim = await scenario();
      sim.advance(const Duration(hours: 72));
      await sim.tick();
      sim.advance(const Duration(hours: 23, minutes: 59));
      await open(tester, sim);
      expect(find.text('Final payment reminder'), findsOneWidget);
      expect(find.text('0d 0h 1m remaining'), findsOneWidget);
      expect(
        find.textContaining(
          formatOrderDate((await sim.order()).paymentDueAt!.toLocal()),
        ),
        findsOneWidget,
      );
      sim.advance(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(key('payment-submit'), findsNothing);
      expect(key('payment-expired'), findsOneWidget);
      expect((await sim.order()).status, OrderStatus.awaitingPayment);
    },
  );
  testWidgets(
    'A lost checkout response cannot reopen a second attempt from stale unpaid data',
    (tester) async {
      final repo = DemoClientRepository();
      final bank = TestBank();
      final data = paymentFixture(accepted: DateTime.now());
      await show(tester, repo, fixtureOrder(data), bank: bank);
      await tester.tap(key('payment-submit'));
      bank.result.completeError(Exception('offline'));
      await tester.pump();
      await tester.tap(key('payment-done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      expect(bank.attempts, 1);
      repo.publishOrder(fixtureOrder({...data, 'paymentStatus': 'failed'}));
      await tester.pumpAndSettle();
      expect(find.text('Retry Payment'), findsOneWidget);
    },
  );
  testWidgets(
    'Legacy requested and verifying remain read-only, unknown cancelled shows both states',
    (tester) async {
      final sim = PaymentSimulation();
      await sim.accept();
      await sim.orderRef.update({'paymentStatus': 'requested'});
      await open(tester, sim);
      expect(key('payment-requested'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      await sim.orderRef.update({'paymentStatus': 'verifying'});
      await tester.pump();
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      await sim.orderRef.update({'status': 'cancelled', 'paymentStatus': null});
      await tester.pumpAndSettle();
      expect(key('payment-unknown'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
    },
  );
  testWidgets(
    'Bank currency or accepted offer mismatch pauses payment without relabeling',
    (tester) async {
      final sim = await scenario();
      await open(tester, sim, bank: TestBank(currencies: {'PKR'}));
      expect(key('payment-terms-conflict'), findsOneWidget);
      expect(find.text('\$500'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      await sim.orderRef.update({'price': 75000, 'currency': 'PKR'});
      await tester.pumpAndSettle();
      expect(
        find.textContaining('differ from the accepted offer'),
        findsOneWidget,
      );
      expect(key('payment-submit'), findsNothing);
    },
  );
  test(
    'Malformed terms and contradictory settlement metadata cannot charge',
    () async {
      final sim = await scenario();
      final invalid = ChatOffer.fromMap('bad', {
        'price': 500.75,
        'currency': 'USD',
      });
      expect(invalid.hasValidTerms, isFalse);
      expect(
        ChatOffer.fromMap('pk', {'price': 75000, 'currency': ' pkr '}).currency,
        'PKR',
      );
      await expectLater(
        sim.repository.answerOffer(invalid, accept: true),
        throwsStateError,
      );
      expect(
        (await sim.db.collection('orders').doc('bad').get()).exists,
        isFalse,
      );
      for (final field in [
        'paymentTransactionId',
        'paymentConfirmedBy',
        'cancelledBy',
        'cancellationReason',
      ]) {
        final o = fixtureOrder(
          paymentFixture(accepted: sim.now())..[field] = 'existing',
        );
        expect(o.canCheckout(sim.now()), isFalse);
      }
      await sim.orderRef.update({'userId': 'different-client'});
      await expectLater(sim.pay(await sim.order()), throwsStateError);
      expect(sim.attempts, 0);
    },
  );
}
