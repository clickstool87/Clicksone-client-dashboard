import 'dart:async';

import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/features/payments/order_payments.dart';
import 'package:clicksone_client_dashboard/features/payments/payment_policy.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payment_flow_test.dart' show key, show;
import 'support/demo_data.dart';
import 'support/payment_fixture.dart';

class _DelayedBank extends TestBank implements PaymentStatusEnquiry {
  final checks = <String>[];
  final enquiry = Completer<void>();
  @override
  Future<void> requestStatusCheck(String orderId) {
    checks.add(orderId);
    return enquiry.future;
  }
}

class _OfflineRepository extends DemoClientRepository {
  final disconnected = StreamController<List<ServiceOrder>>.broadcast();
  int subscriptions = 0;

  @override
  Stream<List<ServiceOrder>> orders() =>
      subscriptions++ == 0 ? disconnected.stream : super.orders();
}

void main() {
  testWidgets(
    'Cached orders wait for the server and cannot clear a pending charge',
    (tester) async {
      final bank = TestBank();
      final repo = DemoClientRepository();
      final data = paymentFixture(accepted: DateTime.now());
      ServiceOrder cached(Map<String, dynamic> d) =>
          ServiceOrder.fromMap('offer123', d, awaitingServer: true);
      final offline = cached(data);
      expect(offline.copyWith().canCheckout(DateTime.now()), isFalse);
      expect(offline.canCancel, isFalse);
      final old = cached(
        {...data}
          ..remove('paymentFlowVersion')
          ..remove('paymentMethod'),
      );
      expect(old.canRequestDetails(DateTime.now()), isFalse);
      await show(tester, repo, offline, bank: bank);
      expect(key('payment-awaiting-server'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      repo.publishOrder(fixtureOrder(data));
      await tester.pumpAndSettle();
      expect(key('payment-awaiting-server'), findsNothing);
      await tester.tap(key('payment-submit'));
      bank.result.completeError(Exception('offline'));
      await tester.pump();
      repo.publishOrder(cached({...data, 'paymentStatus': 'failed'}));
      await tester.pump();
      expect(key('payment-submit'), findsNothing);
      repo.publishOrder(fixtureOrder(data));
      await tester.pump();
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      final paid = paymentFixture(
        accepted: DateTime.now(),
        payment: 'paid',
        status: 'in_progress',
      );
      repo.publishOrder(cached(paid));
      await tester.pump();
      expect(key('payment-confirmed'), findsNothing);
      repo.publishOrder(fixtureOrder(paid));
      await tester.pumpAndSettle();
      expect(key('payment-confirmed'), findsOneWidget);
      expect(bank.attempts, 1);
    },
  );

  testWidgets(
    'Missing response and concurrent status enquiries cannot restart checkout',
    (tester) async {
      final bank = _DelayedBank();
      final repo = DemoClientRepository();
      final data = paymentFixture(accepted: DateTime.now(), pkr: true);
      await show(
        tester,
        repo,
        fixtureOrder(data),
        bank: bank,
        size: const Size(320, 640),
        dark: true,
      );
      await tester.tap(key('payment-submit'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 31));
      await tester.pump();
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-submit'), findsNothing);
      expect(find.textContaining('interrupted'), findsOneWidget);
      final check = key('payment-check-status');
      await tester.ensureVisible(check);
      await tester.tap(check);
      await tester.tap(check);
      await tester.pump();
      expect(bank.checks, ['offerPKR123']);
      bank.result.complete(PaymentOutcome.cancelled);
      bank.enquiry.complete();
      await tester.pump();
      expect(key('payment-confirmed'), findsNothing);
      expect(key('payment-submit'), findsNothing);
      expect(find.textContaining('Waiting for confirmation'), findsOneWidget);
      expect(bank.attempts, 1);
      repo.publishOrder(fixtureOrder({...data, 'paymentStatus': 'failed'}));
      await tester.pumpAndSettle();
      expect(find.text('Retry Payment'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A verified failure takes priority over a hung checkout and a stale cancellation',
    (tester) async {
      final repo = DemoClientRepository();
      final first = Completer<PaymentOutcome>();
      final second = Completer<PaymentOutcome>();
      final bank = _TwoAttempts([first, second]);
      final data = paymentFixture(accepted: DateTime.now());
      await show(tester, repo, fixtureOrder(data), bank: bank);
      await tester.tap(key('payment-submit'));
      await tester.pump();
      repo.publishOrder(fixtureOrder({...data, 'paymentStatus': 'failed'}));
      await tester.pump();
      expect(find.text('Retry Payment'), findsOneWidget);
      await tester.tap(key('payment-submit'));
      await tester.pump();
      first.complete(PaymentOutcome.cancelled);
      await tester.pump();
      expect(bank.attempts, 2);
      expect(key('payment-submit'), findsNothing);
      expect(key('payment-processing'), findsOneWidget);
      second.complete(PaymentOutcome.processing);
      await tester.pump();
      expect(key('payment-confirmed'), findsNothing);
      expect(key('payment-submit'), findsNothing);
    },
  );

  testWidgets(
    'Invalid card response never becomes a legacy request or a charge confirmation',
    (tester) async {
      final bank = TestBank();
      await show(
        tester,
        DemoClientRepository(),
        fixtureOrder(paymentFixture(accepted: DateTime.now())),
        bank: bank,
      );
      await tester.tap(key('payment-submit'));
      bank.result.complete(PaymentOutcome.requested);
      await tester.pump();
      expect(key('payment-processing'), findsOneWidget);
      expect(key('payment-requested'), findsNothing);
      expect(key('payment-confirmed'), findsNothing);
      expect(key('payment-submit'), findsNothing);
      expect(bank.attempts, 1);
    },
  );

  testWidgets(
    'An offline status check and late callback leave review held without starting work',
    (tester) async {
      final repo = DemoClientRepository();
      final bank = _DelayedBank();
      final data = paymentFixture(
        accepted: DateTime.now(),
        payment: 'processing',
      );
      await show(tester, repo, fixtureOrder(data), bank: bank);
      await tester.tap(key('payment-check-status'));
      bank.enquiry.completeError(Exception('offline'));
      await tester.pump();
      expect(find.textContaining('Status unavailable'), findsOneWidget);
      repo.publishOrder(fixtureOrder({...data, 'paymentReviewRequired': true}));
      await tester.pumpAndSettle();
      expect(key('payment-review'), findsOneWidget);
      expect(key('payment-check-status'), findsNothing);
      expect(key('payment-submit'), findsNothing);
      expect(find.text('Awaiting payment'), findsOneWidget);
      expect(bank.attempts, 0);
    },
  );

  for (final silent in [false, true]) {
    testWidgets(
      'Reload order after ${silent ? "a silent stream" : "disconnect"} never charges stale input',
      (tester) async {
        final repo = _OfflineRepository();
        final bank = TestBank();
        final data = paymentFixture(accepted: DateTime.now());
        await show(tester, repo, fixtureOrder(data), bank: bank);
        expect(key('payment-submit'), findsNothing);
        if (silent) {
          await tester.pump(const Duration(seconds: 31));
        } else {
          repo.disconnected.addError(Exception('offline'));
        }
        await tester.pump();
        expect(key('payment-reconnect'), findsOneWidget);
        repo.publishOrder(
          fixtureOrder({...data, 'paymentStatus': 'processing'}),
        );
        await tester.tap(key('payment-reconnect'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(key('payment-processing'), findsOneWidget);
        expect(key('payment-submit'), findsNothing);
        expect(bank.attempts, 0);
        unawaited(repo.disconnected.close());
        await tester.pump();
      },
    );
  }

  test(
    'Malformed enrollment and settlement markers cannot enable bank or legacy actions',
    () {
      final now = DateTime.now();
      for (final field in <String, dynamic>{
        'paymentMethod': 42,
        'paymentTransactionId': false,
        'paymentProvider': <String>[],
        'paymentConfirmedBy': ' ',
        'paidAt': 'bogus',
        'refundedAt': 123,
        'cancelledAt': 'yesterday',
        'paymentRequestedAt': false,
      }.entries) {
        final data = paymentFixture(accepted: now)..[field.key] = field.value;
        final order = fixtureOrder(data);
        expect(order.copyWith().canCheckout(now), isFalse, reason: field.key);
        expect(order.paymentState(now), PaymentState.unknown);
        data.remove('paymentFlowVersion');
        if (field.key != 'paymentMethod') data.remove('paymentMethod');
        expect(fixtureOrder(data).canRequestDetails(now), isFalse);
      }
    },
  );

  test(
    'Incomplete v1 success or refund is unconfirmed and old manual confirmations still work',
    () {
      final now = DateTime.now();
      for (final key in ['paidAt', 'paymentTransactionId', 'refundedAt']) {
        final data = paymentFixture(
          accepted: now,
          payment: key == 'refundedAt' ? 'refunded' : 'paid',
          status: 'delivered',
        )..remove(key);
        final o = fixtureOrder(data);
        expect(o.paymentState(now), PaymentState.unknown);
        expect(o.isPaid, isFalse);
        expect(o.canReview, isFalse);
        expect(o.canCancel, isFalse);
        expect(o.canCheckout(now), isFalse);
      }
      final early = fixtureOrder(
        paymentFixture(accepted: now, payment: 'paid'),
      );
      expect(early.paymentState(now), PaymentState.unknown);
      expect(early.canCancel, isFalse);
      final legacy = ServiceOrder.fromMap('historic', {
        'offerId': 'historic',
        'price': 500,
        'currency': 'USD',
        'status': 'delivered',
        'paymentStatus': 'paid',
        'paymentConfirmedBy': 'team',
      });
      expect(legacy.isPaid, isTrue);
      expect(legacy.canReview, isTrue);
      expect(legacy.paymentState(now), PaymentState.paid);
    },
  );
}

class _TwoAttempts extends TestBank {
  _TwoAttempts(this.responses);
  final List<Completer<PaymentOutcome>> responses;
  @override
  Future<PaymentOutcome> pay(ServiceOrder order) =>
      responses[attempts++].future;
}
