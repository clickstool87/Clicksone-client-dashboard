import 'dart:async';

import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/features/payments/order_payments.dart';

/// Test-only schedule. Production only consumes backend timestamps.
Map<String, dynamic> paymentFixture({
  required DateTime accepted,
  int expiryHours = 96,
  bool pkr = false,
  String? payment = 'unpaid',
  String status = 'awaiting_payment',
  bool review = false,
}) {
  final start = accepted.toUtc();
  final confirmed = payment == 'paid' || payment == 'refunded';
  final id = pkr ? 'offerPKR123' : 'offer123';
  return {
    'userId': 'client-1',
    'offerId': id,
    'conversationId': 'chat-1',
    'serviceId': 'website-design',
    'serviceTitle': 'Website & Web Design',
    'packageId': 'custom',
    'packageName': 'Custom offer',
    'packageDetails': '2 revisions, responsive design, 5 pages',
    'revisions': 2,
    'deliveryTime': '7 days',
    'price': pkr ? 75000 : 500,
    'currency': pkr ? 'PKR' : 'USD',
    'createdAt': start,
    'status': status,
    'paymentStatus': payment,
    'paymentFlowVersion': 1,
    'paymentMethod': 'bank_gateway',
    'firstReminderDueAt': start.add(const Duration(hours: 24)),
    'finalReminderDueAt': start.add(Duration(hours: expiryHours - 24)),
    'paymentDueAt': start.add(Duration(hours: expiryHours)),
    'paymentReviewRequired': review,
    if (confirmed) ...{
      'paymentTransactionId': 'TEST-4827-0102',
      'paidAt': start.add(const Duration(hours: 2)),
    },
    if (payment == 'refunded')
      'refundedAt': start.add(const Duration(hours: 4)),
    if (status == 'cancelled') ...{
      'cancelledAt': start.add(Duration(hours: expiryHours)),
      'cancellationReason': 'payment_expired',
      'cancelledBy': 'system',
    },
  };
}

ServiceOrder fixtureOrder(Map<String, dynamic> data) =>
    ServiceOrder.fromMap(data['offerId'] as String, data);

class TestBank implements OrderPayments {
  TestBank({this.currencies = const {'USD', 'PKR'}});
  final Set<String> currencies;
  @override
  bool supportsCurrency(String currency) => currencies.contains(currency);

  final result = Completer<PaymentOutcome>();
  int attempts = 0;
  @override
  bool get takesCards => true;
  @override
  Future<PaymentOutcome> pay(ServiceOrder order) {
    attempts++;
    return result.future;
  }
}
