import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/theme/app_colors.dart';
import '../../features/payments/order_payments.dart';
import '../../features/payments/payment_policy.dart';
import '../data/client_models.dart';
import '../data/client_repository.dart';
import 'client_widgets.dart';
import 'order_review_dialog.dart';
import 'payment_status.dart';

Future<void> showOrderPayment(
  BuildContext context, {
  required String orderId,
  required ClientRepository repository,
  ServiceOrder? initial,
  ChatOffer? offer,
  OrderPayments? payments,
  DateTime Function()? now,
}) async {
  final selected = await showDialog<ServiceOrder>(
    context: context,
    builder: (_) => PaymentDialog(
      orderId: orderId,
      repository: repository,
      initial: initial,
      payments: payments,
      now: now,
      offer: offer,
    ),
  );
  if (selected != null && context.mounted) {
    await showOrderReview(context, order: selected, repository: repository);
  }
}

/// Outcomes from a provider affect feedback only. Financial status always
/// comes from the signed-in customer's order stream, never the browser URL.
class PaymentDialog extends StatefulWidget {
  const PaymentDialog({
    required this.orderId,
    required this.repository,
    this.initial,
    this.payments,
    this.now,
    this.offer,
    super.key,
  });
  final String orderId;
  final ClientRepository repository;
  final ServiceOrder? initial;
  final OrderPayments? payments;
  final DateTime Function()? now;
  final ChatOffer? offer;

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  // An interrupted bank attempt can outlive this route. Keep the guard
  // scoped to this signed-in repository until the order stream advances.
  static final _attempts =
      Expando<Map<String, ({String status, Object token})>>();
  late final _pending = _attempts[widget.repository] ??= {};
  late final _legacy = AskTeamPayments(widget.repository.requestPayment);
  ServiceOrder? _current;
  // A UI wait limit only. It never sets a financial deadline or starts a retry.
  static const _responseWait = Duration(seconds: 30);
  late Stream<ServiceOrder?> _order = _watchOrder();
  Stream<ServiceOrder?> _watchOrder() {
    var received = false;
    return widget.repository
        .orders()
        .timeout(
          _responseWait,
          onTimeout: (sink) {
            if (!received) sink.addError(TimeoutException('Order unavailable'));
          },
        )
        .map((orders) {
          received = true;
          final current = orders
              .where((o) => o.id == widget.orderId)
              .firstOrNull;
          if (current != null &&
              !current.awaitingServer &&
              current.paymentStatus != _pending[current.id]?.status) {
            _pending.remove(current.id);
          }
          if (current != null &&
              !current.awaitingServer &&
              (_current?.paymentStatus != current.paymentStatus ||
                  _current?.awaitingServer == true)) {
            _active = null;
            _enquiry = null;
            _checkMessage = null;
            _outcome = null;
            _interrupted = false;
          }
          _current = current;
          return current;
        });
  }

  PaymentOutcome? _outcome;
  Object? _active;
  Object? _enquiry;
  String? _checkMessage;
  bool get _busy => _active != null;
  bool _interrupted = false;

  Future<void> _checkStatus(PaymentStatusEnquiry service) async {
    if (_enquiry != null) return;
    final token = Object();
    setState(() {
      _enquiry = token;
      _checkMessage = null;
    });
    String message;
    try {
      await service.requestStatusCheck(widget.orderId).timeout(_responseWait);
      message = 'Waiting for confirmation. Please don’t pay again.';
    } on Object {
      message =
          'Status unavailable. Reconnect and check again. Please don’t pay again.';
    }
    if (!mounted || _enquiry != token) return;
    setState(() {
      _enquiry = null;
      _checkMessage = message;
    });
  }

  bool _termsConflict(ServiceOrder order) {
    final offer = widget.offer;
    return offer != null &&
        (offer.id != order.offerId ||
            offer.price != order.price ||
            offer.currency != order.currency ||
            (offer.userId.isNotEmpty &&
                offer.userId != widget.repository.userId));
  }

  OrderPayments? _provider(ServiceOrder order, DateTime now) {
    if (_termsConflict(order) || _pending.containsKey(order.id)) return null;
    if (order.canRequestDetails(now)) return _legacy;
    if (order.canCheckout(now) &&
        widget.payments?.takesCards == true &&
        widget.payments!.supportsCurrency(order.currency)) {
      return widget.payments;
    }
    return null;
  }

  Future<void> _pay(ServiceOrder order) async {
    if (!identical(order, _current) ||
        _busy ||
        _outcome == PaymentOutcome.processing ||
        _outcome == PaymentOutcome.requested) {
      return;
    }
    final provider = _provider(
      order,
      (widget.now?.call() ?? DateTime.now()).toUtc(),
    );
    if (provider == null) return;
    final token = Object();
    if (provider.takesCards) {
      _pending[order.id] = (status: order.paymentStatus!, token: token);
    }
    setState(() {
      _active = token;
      _outcome = null;
      _interrupted = false;
    });
    try {
      final result = await provider.pay(order).timeout(_responseWait);
      if (provider.takesCards && _pending[order.id]?.token != token) return;
      if (provider.takesCards && result == PaymentOutcome.requested) {
        throw const FormatException('Unexpected checkout result');
      }
      if (provider.takesCards &&
          (result == PaymentOutcome.failed ||
              result == PaymentOutcome.cancelled)) {
        _pending.remove(order.id);
      }
      if (mounted &&
          _active == token &&
          _current?.paymentStatus == order.paymentStatus) {
        setState(() => _outcome = result);
      }
    } on Object {
      if (provider.takesCards && _pending[order.id]?.token != token) return;
      // Lost contact may mean an open bank attempt. Do not assume failure.
      if (mounted &&
          _active == token &&
          _current?.paymentStatus == order.paymentStatus) {
        setState(() {
          _interrupted = true;
          _outcome = provider.takesCards
              ? PaymentOutcome.processing
              : PaymentOutcome.failed;
        });
      }
    } finally {
      if (mounted && _active == token) setState(() => _active = null);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    key: const ValueKey('payment-dialog'),
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
    backgroundColor: context.colors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 488, maxHeight: 800),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            height: 5,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: brandGradient),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
            child: Row(
              children: [
                Icon(
                  Icons.receipt_long_rounded,
                  color: context.colors.accentText,
                  size: 22,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Payment summary',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Close summary',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Flexible(
            child: StreamBuilder<ServiceOrder?>(
              stream: _order,
              builder: (context, snapshot) {
                final o = snapshot.data;
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 140,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError || o == null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          snapshot.hasError
                              ? 'We couldn’t refresh this order. Check your connection.'
                              : 'Order not found',
                        ),
                        if (snapshot.hasError)
                          TextButton(
                            key: const ValueKey('payment-reconnect'),
                            onPressed: () =>
                                setState(() => _order = _watchOrder()),
                            child: const Text('Reload order'),
                          ),
                      ],
                    ),
                  );
                }
                return PaymentClock(
                  order: o,
                  now: widget.now,
                  builder: (now, state) => _content(o, now, state),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _content(ServiceOrder o, DateTime now, PaymentState state) {
    final c = context.colors;
    final open = state == PaymentState.unpaid || state == PaymentState.failed;
    final waiting =
        _busy ||
        _pending.containsKey(o.id) ||
        _outcome == PaymentOutcome.processing;
    final conflict = _termsConflict(o);
    final currencyBlocked =
        o.canCheckout(now) &&
        widget.payments?.takesCards == true &&
        !widget.payments!.supportsCurrency(o.currency);
    final legacy = o.canRequestDetails(now);
    final provider = _provider(o, now);
    if ((open || (state == PaymentState.expired && o.awaitsPayment)) &&
        waiting &&
        !legacy) {
      state = PaymentState.processing;
    }
    if (open && _outcome == PaymentOutcome.requested) {
      state = PaymentState.requested;
    }
    final payable =
        (state == PaymentState.unpaid || state == PaymentState.failed) &&
        !conflict &&
        !currencyBlocked &&
        (legacy || o.canCheckout(now));
    final offer = widget.offer;
    final description = !conflict && offer?.id == o.offerId
        ? offer?.description.trim()
        : null;
    final paid = state == PaymentState.paid;
    final refund = state == PaymentState.refunded;
    final isCancelled = o.status == OrderStatus.cancelled;
    final retry =
        state == PaymentState.failed || _outcome == PaymentOutcome.failed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            key: const ValueKey('payment-summary'),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surfaceMuted,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ServiceThumb(
                            serviceId: o.serviceId,
                            label: o.serviceTitle,
                            size: 46,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.serviceTitle,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (o.packageName.isNotEmpty)
                                  Text(
                                    o.packageName,
                                    style: TextStyle(
                                      color: c.mutedText,
                                      fontSize: 13,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Divider(color: c.border, height: 24),
                      Text(
                        refund
                            ? 'Refund amount'
                            : paid
                            ? 'Confirmed amount'
                            : 'Order amount',
                        style: TextStyle(color: c.mutedText, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: 6,
                        spacing: 8,
                        children: [
                          Text(
                            o.price > 0 ? o.formattedPrice : 'Unavailable',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 24,
                            ),
                          ),
                          PaymentBadge(state),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (o.awaitingServer)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Waiting for an up-to-date order. Check your connection before paying.',
                      key: ValueKey('payment-awaiting-server'),
                    ),
                  ),
                if (conflict || currencyBlocked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      conflict
                          ? 'Order details differ from the accepted offer. Please contact the ClicksOne Team before paying.'
                          : 'Checkout is unavailable in ${o.currency}. No currency conversion has been applied.',
                      key: const ValueKey('payment-terms-conflict'),
                      style: TextStyle(
                        color: c.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (state != PaymentState.unpaid) ...[
                  _Notice(
                    state,
                    interrupted: _interrupted,
                    cancelled: isCancelled,
                  ),
                  const SizedBox(height: 12),
                ],
                if (state == PaymentState.processing &&
                    !o.awaitingServer &&
                    o.paymentFlowVersion == 1 &&
                    !_busy)
                  if (widget.payments case final PaymentStatusEnquiry service)
                    Column(
                      children: [
                        TextButton(
                          key: const ValueKey('payment-check-status'),
                          onPressed: _enquiry == null
                              ? () => _checkStatus(service)
                              : null,
                          child: Text(
                            _enquiry == null ? 'Check status' : 'Checking…',
                          ),
                        ),
                        if (_checkMessage case final message?) Text(message),
                      ],
                    ),
                if (o.paymentDueAt != null && !paid && !refund) ...[
                  PaymentDeadline(o, now),
                  const SizedBox(height: 10),
                ],
                _Line('Order ID', o.id),
                _Line('Order status', o.status.label),
                if (o.paymentMethodLabel.isNotEmpty)
                  _Line('Method', o.paymentMethodLabel),
                if (o.paymentProvider case final provider?)
                  _Line('Provider', provider),
                if (o.paymentTransactionId case final ref?)
                  _Line('Transaction ID', ref),
                if (o.paidAt case final at?)
                  _Line('Paid on', formatOrderDate(at.toLocal())),
                if (o.refundedAt case final at?)
                  _Line('Refunded on', formatOrderDate(at.toLocal())),
                if (o.paymentRequestedAt case final at?)
                  _Line('Requested on', formatOrderDate(at.toLocal())),
                if (o.lastReminderAt case final at?)
                  _Line('Last reminder', formatOrderDate(at.toLocal())),
                if (isCancelled && o.reasonLabel.isNotEmpty)
                  _Line('Reason', o.reasonLabel),
                if (o.cancelledAt case final at?)
                  _Line('Cancelled on', formatOrderDate(at.toLocal())),
                if (o.isCustom) ...[
                  Divider(height: 22, color: c.border),
                  const Text(
                    'Original offer',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (description != null && description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(description),
                    ),
                  if (o.packageDetails.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        o.packageDetails,
                        style: TextStyle(color: c.mutedText, height: 1.35),
                      ),
                    ),
                  if (o.deliveryTime.isNotEmpty)
                    _Line('Delivery', '${o.deliveryTime} after payment'),
                ],
                if (payable && _outcome == PaymentOutcome.cancelled)
                  const Text(
                    'Payment cancelled. Your order is still awaiting payment.',
                    key: ValueKey('payment-notice'),
                  ),
                if (payable && _outcome == PaymentOutcome.failed)
                  Text(
                    legacy
                        ? 'Could not send the request. Check your connection and try again.'
                        : 'The payment did not go through. Please try again.',
                    key: const ValueKey('payment-notice'),
                    style: TextStyle(color: c.danger),
                  ),
                if (payable && legacy)
                  Text(
                    'The ClicksOne Team will send payment details in your inbox. No charge is made here.',
                    key: const ValueKey('payment-by-team'),
                    style: TextStyle(
                      color: c.mutedText,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  )
                else if (!conflict &&
                    !o.awaitingServer &&
                    !currencyBlocked &&
                    open &&
                    state != PaymentState.processing &&
                    state != PaymentState.requested &&
                    provider == null &&
                    o.awaitsPayment)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      o.hasBankFlow
                          ? 'Online card checkout is unavailable. No card details are needed.'
                          : 'Payment is unavailable for this order. Contact the ClicksOne Team if you need help.',
                      key: const ValueKey('checkout-unavailable'),
                      style: TextStyle(
                        color: c.mutedText,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: c.border),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: payable
              ? FilledButton(
                  key: const ValueKey('payment-submit'),
                  onPressed: _busy || provider == null ? null : () => _pay(o),
                  child: Text(
                    _busy
                        ? 'Please wait…'
                        : legacy
                        ? 'Ask for payment details'
                        : retry
                        ? 'Retry Payment'
                        : 'Pay Now · ${o.formattedPrice}',
                  ),
                )
              : FilledButton.tonal(
                  key: const ValueKey('payment-done'),
                  onPressed: () =>
                      Navigator.pop(context, paid && o.isCustom ? o : null),
                  child: Text(paid && o.isCustom ? 'View Order' : 'Close'),
                ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(
    this.state, {
    required this.interrupted,
    required this.cancelled,
  });
  final PaymentState state;
  final bool interrupted;
  final bool cancelled;
  @override
  Widget build(BuildContext context) {
    final color = paymentColor(context, state);
    final (key, icon, body) = switch (state) {
      PaymentState.paid => (
        'confirmed',
        Icons.check_circle_rounded,
        'Your payment has been confirmed.',
      ),
      PaymentState.refunded => (
        'refunded',
        Icons.currency_exchange_rounded,
        'A full refund was issued. Your work status is shown separately below.',
      ),
      PaymentState.failed => (
        'failed',
        Icons.error_outline,
        'Your payment did not go through. Check the details before trying again.',
      ),
      PaymentState.requested => (
        'requested',
        Icons.forum_outlined,
        'The team will send payment details to your inbox. No further request is needed.',
      ),
      PaymentState.review => (
        'review',
        Icons.policy_outlined,
        'The team is checking this payment. Please don’t pay again.',
      ),
      PaymentState.processing => (
        'processing',
        Icons.schedule,
        interrupted
            ? 'Checkout was interrupted. Please wait for confirmation before trying again.'
            : 'Please don’t pay again. You can close this window and check back later.',
      ),
      PaymentState.expired => (
        'expired',
        Icons.timer_off_outlined,
        cancelled
            ? 'The order was cancelled after its deadline.'
            : 'The payment deadline has passed. Checkout is closed.',
      ),
      PaymentState.cancelled => (
        'closed',
        Icons.cancel_outlined,
        'This order has been cancelled.',
      ),
      PaymentState.unknown || PaymentState.unpaid => (
        'unknown',
        Icons.help_outline,
        'Payment has not been confirmed. Please contact the ClicksOne Team.',
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey('payment-$key'),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            if (state == PaymentState.processing)
              SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: color,
                  semanticsLabel: 'Verifying payment',
                ),
              )
            else
              Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state == PaymentState.processing
                        ? 'Verifying your payment'
                        : state.label,
                    style: TextStyle(fontWeight: FontWeight.w800, color: color),
                  ),
                  const SizedBox(height: 3),
                  Text(body, style: const TextStyle(fontSize: 13, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          flex: 2,
          fit: FlexFit.tight,
          child: Text(
            label,
            style: TextStyle(color: context.colors.mutedText, fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
