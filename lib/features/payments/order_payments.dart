import '../orders/models/service_order.dart';

/// How a try to pay for an order ended.
enum PaymentOutcome {
  /// The gateway took the payment. The order turns "In progress" once the
  /// server has confirmed it.
  processing,

  /// Nothing was charged: the team was asked for payment details.
  requested,

  /// The client closed the payment.
  cancelled,

  /// The payment did not go through.
  failed,
}

/// Takes the payment for an order made from a custom offer. A card gateway
/// plugs in here once the company has chosen one; the screens stay the same.
abstract interface class OrderPayments {
  /// True when the client can pay by card right away.
  bool get takesCards;

  Future<PaymentOutcome> pay(ServiceOrder order);
}

/// Used until a gateway is connected: asks the team to send payment details
/// in the chat. It never charges anything.
class AskTeamPayments implements OrderPayments {
  const AskTeamPayments(this.request);

  final Future<void> Function(ServiceOrder order) request;

  @override
  bool get takesCards => false;

  @override
  Future<PaymentOutcome> pay(ServiceOrder order) async {
    await request(order);
    return PaymentOutcome.requested;
  }
}
