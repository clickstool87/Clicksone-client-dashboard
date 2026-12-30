import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/features/payments/order_payments.dart';
import 'package:clicksone_client_dashboard/features/payments/payment_policy.dart';
import 'package:clock/clock.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

/// Test-only simulation. The database is always in memory. The simulated
/// provider, scheduler and client all observe the same UTC instant.
class PaymentSimulation implements OrderPayments {
  PaymentSimulation({
    this.pkr = false,
    this.expiryHours = 96,
    this.firstHours = 24,
    int? finalHours,
    this.currencies = const {'USD', 'PKR'},
  }) : finalHours = finalHours ?? expiryHours - 24 {
    if (firstHours < 0 ||
        firstHours >= this.finalHours ||
        this.finalHours + 24 > expiryHours) {
      throw ArgumentError('Allow at least 24 hours after the final warning');
    }
  }

  static const customer = 'client-1';
  static final start = DateTime.utc(2030, 1, 1, 12);
  final bool pkr;
  final int firstHours, finalHours, expiryHours;
  final Set<String> currencies;
  String get id => pkr ? 'offerPKR123' : 'offer123';
  DateTime _now = start;
  DateTime now() => _now;
  void advance(Duration elapsed) {
    if (elapsed.isNegative) throw ArgumentError('Time must move forward');
    _now = _now.add(elapsed);
  }

  late final db = FakeFirebaseFirestore(clock: Clock(now));
  late final repository = FirestoreClientRepository(db, customer);
  late final orderRef = db.collection('orders').doc(id);
  late final offerRef = db.collection('offers').doc(id);
  late final notices = db
      .collection('users')
      .doc(customer)
      .collection('notifications');
  late final ChatOffer offer;
  Future<ServiceOrder> order() async =>
      ServiceOrder.fromMap(id, (await orderRef.get()).data()!);

  Future<void> accept() async {
    await offerRef.set({
      'userId': customer,
      'conversationId': 'chat-1',
      'serviceId': 'website-design',
      'serviceTitle': 'Website & Web Design',
      'specialistName': 'ClicksOne Team',
      'description': 'Design a responsive website for desktop and mobile.',
      'price': pkr ? 75000 : 500,
      'currency': pkr ? 'PKR' : 'USD',
      'deliveryDays': 7,
      'revisions': 2,
      'includes': ['Responsive design', '5 pages'],
      'status': 'pending',
      'createdAt': Timestamp.fromDate(start.subtract(const Duration(hours: 6))),
    });
    final pending = (await repository.offers().first).single;
    await repository.answerOffer(pending, accept: true);
    offer = (await repository.offers().first).single;
  }

  Future<void> enroll() async {
    final accepted = offer.respondedAt!.toUtc();
    Timestamp after(int hours) =>
        Timestamp.fromDate(accepted.add(Duration(hours: hours)));
    await orderRef.update({
      'paymentFlowVersion': 1,
      'paymentMethod': 'bank_gateway',
      'firstReminderDueAt': after(firstHours),
      'finalReminderDueAt': after(finalHours),
      'paymentDueAt': after(expiryHours),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  bool get takesCards => true;
  @override
  bool supportsCurrency(String currency) => currencies.contains(currency);

  int attempts = 0;
  int bankChecks = 0;
  int? _openAttempt;
  final _handled = <String>{};

  /// No event or attempt ID is written to an order or customer notification.
  @override
  Future<PaymentOutcome> pay(ServiceOrder requested) async {
    final record = (await orderRef.get()).data()!;
    final saved = ServiceOrder.fromMap(id, record);
    if (record['userId'] != customer ||
        requested.id != id ||
        saved.offerId != id ||
        requested.price != saved.price ||
        requested.currency != saved.currency ||
        saved.price != offer.price ||
        saved.currency != offer.currency ||
        !supportsCurrency(saved.currency) ||
        saved.paymentReviewRequired) {
      throw StateError('Order cannot be charged');
    }
    // Two reads can both see unpaid before the first update is visible.
    // Reserve the attempt before yielding to the database again.
    if (_openAttempt != null &&
        (saved.paymentStatus == 'processing' || saved.canCheckout(now()))) {
      return PaymentOutcome.processing;
    }
    if (!saved.canCheckout(now())) throw StateError('Checkout unavailable');
    _openAttempt = ++attempts;
    await orderRef.update({
      'paymentStatus': 'processing',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return PaymentOutcome.processing;
  }

  // A return from hosted checkout is only a prompt to wait for verification.
  PaymentOutcome redirect() => PaymentOutcome.processing;

  Future<void> _publish(
    String stage,
    String title,
    String body,
    Map<String, dynamic> change,
  ) async {
    final notice = notices.doc('${id}_$stage');
    if ((await notice.get()).exists) return;
    await (db.batch()
          ..update(orderRef, {
            ...change,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          ..set(notice, {
            'type': 'order',
            'orderId': id,
            'conversationId': offer.conversationId,
            'title': title,
            'body': body,
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          }))
        .commit();
  }

  /// Only the fake bank can return a verified result. A known settlement
  /// after the deadline needs review even if the expiry job already ran.
  Future<void> verify({
    required String event,
    required int attempt,
    required bool paid,
  }) async {
    if (_handled.contains(event) || attempt < 1 || attempt > attempts) return;
    final current = await order();
    if (current.isPaid ||
        current.paymentStatus == 'refunded' ||
        current.paymentReviewRequired) {
      return;
    }
    if (paid &&
        (current.status == OrderStatus.cancelled ||
            !now().isBefore(current.paymentDueAt!) ||
            attempt != _openAttempt)) {
      await orderRef.update({
        'paymentReviewRequired': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else if (attempt == _openAttempt &&
        current.paymentStatus == 'processing' &&
        current.awaitsPayment) {
      if (paid) {
        await _publish(
          'paid',
          'Payment confirmed',
          'Payment received for $id.',
          {
            'paymentStatus': 'paid',
            'status': 'in_progress',
            'paidAt': FieldValue.serverTimestamp(),
            'paymentTransactionId': 'TEST-$id-$attempt',
          },
        );
      } else {
        await orderRef.update({
          'paymentStatus': 'failed',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      _openAttempt = null;
    }
    _handled.add(event);
  }

  Future<void> refund() async {
    final current = await order();
    if (!current.isPaid || current.paymentReviewRequired) return;
    await _publish('refunded', 'Refund issued', 'Full refund for $id.', {
      'paymentStatus': 'refunded',
      'refundedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Skip obsolete stages. A missing final warning takes priority over
  /// expiry. Never consume a customer's last 24 hours during an outage.
  Future<void> tick({bool bankClear = true}) async {
    final o = await order();
    final due = o.paymentDueAt?.toUtc();
    final firstAt = o.firstReminderDueAt?.toUtc();
    final finalAt = o.finalReminderDueAt?.toUtc();
    if (o.paymentFlowVersion != 1 ||
        o.offerId != id ||
        o.price != offer.price ||
        o.currency != offer.currency ||
        o.paymentConfirmedBy != null ||
        o.paymentRequestedAt != null ||
        o.cancelledAt != null ||
        o.cancellationReason != null ||
        o.cancelledBy != null ||
        !o.awaitsPayment ||
        o.paymentReviewRequired ||
        (o.paymentStatus != 'unpaid' && o.paymentStatus != 'failed') ||
        due == null ||
        firstAt == null ||
        finalAt == null ||
        !firstAt.isBefore(finalAt) ||
        !finalAt.isBefore(due) ||
        o.paymentTransactionId != null ||
        o.paidAt != null ||
        o.refundedAt != null) {
      return;
    }
    final sent = o.finalReminderAt?.toUtc();
    if (sent != null) {
      final minimum = sent.add(const Duration(hours: 24));
      if (due.isBefore(minimum)) {
        await orderRef.update({
          'paymentDueAt': Timestamp.fromDate(minimum),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return;
      }
      if (now().isBefore(due)) return;
      bankChecks++;
      if (!bankClear || _openAttempt != null) return;
      await _publish(
        'expired',
        'Payment expired',
        'The payment deadline passed for $id.',
        {
          'status': 'cancelled',
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancelledBy': 'system',
          'cancellationReason': 'payment_expired',
        },
      );
      return;
    }
    final finalStage = !now().isBefore(finalAt);
    if (!finalStage && (now().isBefore(firstAt) || o.firstReminderAt != null)) {
      return;
    }
    final minimum = now().add(const Duration(hours: 24));
    final deadline = finalStage && due.isBefore(minimum) ? minimum : due;
    await _publish(
      finalStage ? 'final' : 'first',
      'Payment reminder',
      '${finalStage ? "Final warning" : "Reminder"} for $id. Payment due ${deadline.toIso8601String()}.',
      {
        if (deadline != due) 'paymentDueAt': Timestamp.fromDate(deadline),
        (finalStage ? 'finalReminderAt' : 'firstReminderAt'):
            FieldValue.serverTimestamp(),
        'lastReminderAt': FieldValue.serverTimestamp(),
      },
    );
  }
}
