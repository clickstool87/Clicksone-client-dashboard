import '../orders/models/service_order.dart';
import 'payment_policy.dart';

/// Only the order stream can confirm payment. Providers must reuse open
/// attempts and validate the customer, price, currency and deadline server-side.
enum PaymentOutcome {
  /// The gateway took the payment. The order turns "In progress" once the
  /// server has confirmed it.
  processing,

  /// Nothing was charged: the team was asked for payment details.
  requested,

  /// The adapter knows checkout closed before any charge could be made.
  /// A cancellation redirect alone is insufficient.
  cancelled,

  /// Definitively failed before handoff. Unknown results must stay processing.
  failed,
}

/// Takes the payment for an order made from a custom offer. A card gateway
/// plugs in here once the company has chosen one; the screens stay the same.
abstract interface class OrderPayments {
  /// True when the client can pay by card right away.
  bool get takesCards;

  /// Checkout must keep the exact order currency, with no implied conversion.
  bool supportsCurrency(String currency);

  Future<PaymentOutcome> pay(ServiceOrder order);
}

/// Optional, for gateways with a backend enquiry service. The service resolves
/// the current user's attempt by order ID. It may refresh the order stream.
/// This call cannot start checkout or return a payment verdict to Flutter.
abstract interface class PaymentStatusEnquiry {
  Future<void> requestStatusCheck(String orderId);
}

/// Used until a gateway is connected: asks the team to send payment details
/// in the chat. It never charges anything.
class AskTeamPayments implements OrderPayments {
  const AskTeamPayments(this.request);

  final Future<void> Function(ServiceOrder order) request;

  @override
  bool get takesCards => false;

  @override
  bool supportsCurrency(String currency) => false;

  @override
  Future<PaymentOutcome> pay(ServiceOrder order) async {
    if (!order.canRequestDetails(DateTime.now())) {
      return PaymentOutcome.cancelled;
    }
    await request(order);
    return PaymentOutcome.requested;
  }
}
