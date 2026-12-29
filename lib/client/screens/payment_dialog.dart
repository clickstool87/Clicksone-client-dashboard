import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/payments/order_payments.dart';
import '../data/client_models.dart';
import '../data/client_repository.dart';

/// Opens the payment of an order made from a custom offer.
Future<void> showOrderPayment(
  BuildContext context, {
  required String orderId,
  required ClientRepository repository,
  ServiceOrder? initial,
  OrderPayments? payments,
}) => showDialog<void>(
  context: context,
  builder: (_) => PaymentDialog(
    orderId: orderId,
    repository: repository,
    initial: initial,
    payments: payments,
  ),
);

/// The payment of one order: what it costs, then how it went. It follows the
/// order live, so it shows "Payment confirmed" as soon as it is paid.
class PaymentDialog extends StatefulWidget {
  const PaymentDialog({
    required this.orderId,
    required this.repository,
    this.initial,
    this.payments,
    super.key,
  });

  final String orderId;
  final ClientRepository repository;
  final ServiceOrder? initial;

  /// Null until a card gateway is connected: the team is asked instead.
  final OrderPayments? payments;

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  late final OrderPayments _payments =
      widget.payments ?? AskTeamPayments(widget.repository.requestPayment);
  late final Stream<ServiceOrder?> _order = widget.repository.orders().map(
    (orders) => orders.where((o) => o.id == widget.orderId).firstOrNull,
  );
  PaymentOutcome? _outcome;
  bool _busy = false;

  Future<void> _pay(ServiceOrder order) async {
    setState(() => _busy = true);
    PaymentOutcome outcome;
    try {
      outcome = await _payments.pay(order);
    } on Exception {
      outcome = PaymentOutcome.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    key: const ValueKey('payment-dialog'),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: StreamBuilder<ServiceOrder?>(
        stream: _order,
        initialData: widget.initial,
        builder: (context, snapshot) {
          final order = snapshot.data;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: order != null
                ? _content(order)
                : snapshot.connectionState == ConnectionState.waiting
                ? const SizedBox(
                    height: 160,
                    child: Center(child: CircularProgressIndicator()),
                  )
                : const _Result(
                    icon: Icons.search_off,
                    title: 'Order not found',
                    body: 'Please close this and try again.',
                  ),
          );
        },
      ),
    ),
  );

  Widget _content(ServiceOrder order) {
    if (order.isPaid) {
      return _Result(
        key: const ValueKey('payment-confirmed'),
        icon: Icons.check_circle,
        color: OrderStatus.completed.color,
        title: 'Payment confirmed',
        body:
            'We received ${order.formattedPrice} for ${order.serviceTitle}. '
            'Your order is now ${order.status.label.toLowerCase()}.',
      );
    }
    if (!order.awaitsPayment) {
      return _Result(
        key: const ValueKey('payment-closed'),
        icon: order.status.icon,
        title: 'Nothing to pay',
        body: 'This order is ${order.status.label.toLowerCase()}.',
      );
    }
    if (_outcome == PaymentOutcome.processing) {
      return const _Result(
        key: ValueKey('payment-processing'),
        icon: Icons.hourglass_top,
        title: 'Confirming your payment',
        body: 'This can take a moment. You can close this window.',
      );
    }
    if (order.paymentRequested && !_payments.takesCards) {
      return const _Result(
        key: ValueKey('payment-requested'),
        icon: Icons.forum_outlined,
        title: 'Payment details requested',
        body:
            'Nothing has been charged. The ClicksOne Team will send you the '
            'payment details in your inbox and start once your payment '
            'arrives.',
      );
    }
    final cards = _payments.takesCards;
    final notice = switch (_outcome) {
      PaymentOutcome.failed =>
        cards
            ? 'The payment did not go through. Please try again.'
            : 'Could not reach the ClicksOne Team. Please try again.',
      PaymentOutcome.cancelled =>
        'Payment cancelled. Nothing was charged; your order is still waiting.',
      _ => null,
    };
    return Column(
      key: const ValueKey('payment-summary'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Payment',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        _Line('Order', order.number),
        _Line('Service', order.serviceTitle),
        if (order.packageDetails.isNotEmpty)
          _Line('Includes', order.packageDetails),
        _Line('Delivery', '${order.deliveryTime} after payment'),
        if (order.lastReminderAt case final at?)
          _Line('Payment reminder', formatOrderDate(at)),
        Divider(height: 22, color: context.colors.border),
        _Line('Total', order.formattedPrice, strong: true),
        const SizedBox(height: 14),
        if (notice != null) ...[
          Text(
            notice,
            key: const ValueKey('payment-notice'),
            style: TextStyle(color: context.colors.danger, height: 1.4),
          ),
          const SizedBox(height: 14),
        ],
        if (!cards) ...[
          Text(
            'Card payment is not available yet. The ClicksOne Team will send you '
            'the payment details in your inbox. Nothing is charged now.',
            key: ValueKey('payment-by-team'),
            style: TextStyle(
              color: context.colors.mutedText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
        ],
        FilledButton(
          key: const ValueKey('payment-submit'),
          onPressed: _busy ? null : () => _pay(order),
          child: Text(
            _busy
                ? 'Please wait...'
                : cards
                ? 'Pay ${order.formattedPrice}'
                : 'Ask for payment details',
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Not now'),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: context.colors.mutedText)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: strong ? 18 : 14,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Result extends StatelessWidget {
  const _Result({
    required this.icon,
    required this.title,
    required this.body,
    this.color,
    super.key,
  });

  final IconData icon;
  final Color? color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 56,
        color: color == null
            ? context.colors.accentText
            : context.colors.readableStatus(color!),
      ),
      const SizedBox(height: 14),
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      Text(
        body,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.colors.mutedText, height: 1.45),
      ),
      const SizedBox(height: 20),
      FilledButton(
        key: const ValueKey('payment-done'),
        onPressed: () => Navigator.pop(context),
        child: const Text('Done'),
      ),
    ],
  );
}
