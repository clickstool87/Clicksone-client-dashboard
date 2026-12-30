import '../orders/models/service_order.dart';
import 'money.dart';

/// Presentation only. No clock or provider result can settle/cancel an order.
enum PaymentState {
  unpaid('Unpaid'),
  failed('Payment Failed'),
  processing('Verifying payment'),
  requested('Payment details requested'),
  paid('Payment Successful'),
  refunded('Refunded'),
  review('Under review'),
  expired('Payment expired'),
  cancelled('Cancelled'),
  unknown('Unconfirmed');

  const PaymentState(this.label);
  final String label;
}

extension OrderPaymentPolicy on ServiceOrder {
  bool get hasBankFlow =>
      paymentFlowVersion != null ||
      paymentMethod == 'bank_gateway' ||
      paymentProvider != null ||
      paymentTransactionId != null;

  PaymentState paymentState(DateTime now) {
    if (paymentReviewRequired) return PaymentState.review;
    if (paymentFlowVersion != null &&
        (paymentFlowVersion != 1 ||
            invalidPaymentData ||
            (awaitingServer &&
                (paymentStatus == 'paid' || paymentStatus == 'refunded')) ||
            (paymentStatus == 'paid' && !isPaid) ||
            (paymentStatus == 'refunded' &&
                (!hasBankConfirmation || refundedAt == null)))) {
      return PaymentState.unknown;
    }
    if (!const {
      'unpaid',
      'failed',
      'paid',
      'refunded',
      'processing',
      'verifying',
      'requested',
    }.contains(paymentStatus)) {
      return PaymentState.unknown;
    }
    if (paymentStatus == 'refunded') return PaymentState.refunded;
    if (status == OrderStatus.cancelled) {
      return cancellationReason == 'payment_expired'
          ? PaymentState.expired
          : PaymentState.cancelled;
    }
    if (paymentStatus == 'paid') return PaymentState.paid;
    if (paymentStatus == 'processing' || paymentStatus == 'verifying') {
      return PaymentState.processing;
    }
    if (paymentStatus == 'requested') return PaymentState.requested;
    if (awaitsPayment && paymentDueAt != null && !now.isBefore(paymentDueAt!)) {
      return PaymentState.expired;
    }
    return paymentStatus == 'failed'
        ? PaymentState.failed
        : PaymentState.unpaid;
  }

  bool _available(DateTime now) =>
      isCustom &&
      offerId == id &&
      id.isNotEmpty &&
      awaitsPayment &&
      !awaitingServer &&
      !paymentReviewRequired &&
      !invalidDeadline &&
      !invalidPaymentData &&
      price > 0 &&
      (currency == 'USD' || currency == 'PKR') &&
      paidAt == null &&
      paymentTransactionId == null &&
      paymentConfirmedBy == null &&
      refundedAt == null &&
      cancelledAt == null &&
      cancellationReason == null &&
      cancelledBy == null &&
      paymentRequestedAt == null &&
      paymentStore == null &&
      paymentProductId == null &&
      (paymentDueAt == null || now.isBefore(paymentDueAt!));

  bool canRequestDetails(DateTime now) =>
      _available(now) &&
      !hasBankFlow &&
      paymentStatus == 'unpaid' &&
      paymentMethod == null;

  bool canCheckout(DateTime now) =>
      _available(now) &&
      paymentFlowVersion == 1 &&
      (paymentMethod == null || paymentMethod == 'bank_gateway') &&
      paymentDueAt != null &&
      (paymentStatus == 'unpaid' || paymentStatus == 'failed');

  String get paymentMethodLabel => switch (paymentMethod) {
    'bank_gateway' => 'Bank card',
    null => paymentStore ?? (paymentFlowVersion == 1 ? 'Bank card' : ''),
    final method => method.replaceAll('_', ' '),
  };

  String get reasonLabel => cancellationReason == 'payment_expired'
      ? 'Payment deadline passed'
      : (cancellationReason ?? '').replaceAll('_', ' ');
}

/// Keep the historical package total when payment metadata predates tracking.
String investedTotals(Iterable<ServiceOrder> orders) {
  final totals = <String, int>{};
  for (final o in orders) {
    if (o.status == OrderStatus.cancelled ||
        o.awaitsPayment ||
        o.paymentReviewRequired ||
        (!o.isPaid && (o.isCustom || o.paymentStatus != null)) ||
        o.currency.isEmpty ||
        o.price <= 0) {
      continue;
    }
    totals.update(
      o.currency,
      (value) => value + o.price,
      ifAbsent: () => o.price,
    );
  }
  if (totals.isEmpty) return '—';
  return totals.entries.map((e) => formatMoney(e.value, e.key)).join('\n');
}
