import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/orders/data/order_reviews.dart';
import '../../features/payments/payment_policy.dart';
import '../data/client_models.dart';
import '../data/client_repository.dart';
import 'payment_status.dart';

/// Opens the progress of a custom offer's order: review a delivery, or see
/// what was delivered and asked for.
Future<void> showOrderReview(
  BuildContext context, {
  required ServiceOrder order,
  required ClientRepository repository,
}) => showDialog<void>(
  context: context,
  builder: (_) => OrderReviewDialog(initial: order, repository: repository),
);

enum _Step { overview, accept, revise }

/// Follows the order live, so it always shows where the order is now.
class OrderReviewDialog extends StatefulWidget {
  const OrderReviewDialog({
    required this.initial,
    required this.repository,
    super.key,
  });

  final ServiceOrder initial;
  final ClientRepository repository;

  @override
  State<OrderReviewDialog> createState() => _OrderReviewDialogState();
}

class _OrderReviewDialogState extends State<OrderReviewDialog> {
  late final Stream<ServiceOrder?> _order = widget.repository.orders().map(
    (orders) => orders.where((o) => o.id == widget.initial.id).firstOrNull,
  );
  late final StreamSubscription<List<OrderRevision>> _subscription;
  List<OrderRevision> _revisions = const [];
  final _description = TextEditingController();
  _Step _step = _Step.overview;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository
        .revisions(widget.initial.id)
        .listen(
          (list) => setState(() => _revisions = list),
          // The order itself still shows how many were used.
          onError: (Object _) {},
        );
  }

  @override
  void dispose() {
    _subscription.cancel();
    _description.dispose();
    super.dispose();
  }

  void _go(_Step step) => setState(() {
    _step = step;
    _problem = null;
  });

  Future<void> _send(Future<void> Function() change) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      await change();
    } on OrderReviewException catch (error) {
      problem = error.message;
    } on Exception {
      problem = 'Could not reach the ClicksOne Team. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
      if (problem == null) {
        _step = _Step.overview;
        _description.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    key: const ValueKey('review-dialog'),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: StreamBuilder<ServiceOrder?>(
        stream: _order,
        initialData: widget.initial,
        builder: (context, snapshot) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _content(snapshot.data ?? widget.initial),
        ),
      ),
    ),
  );

  static String _message(ServiceOrder order) => switch (order.status) {
    OrderStatus.awaitingPayment => 'Waiting for your payment.',
    OrderStatus.pending => 'The ClicksOne Team has your order.',
    OrderStatus.inProgress =>
      order.revisionRequested
          ? 'You asked for changes. The ClicksOne Team is working on revision '
                '${order.revisionsUsed} and will deliver it again.'
          : 'The ClicksOne Team is working on it.',
    OrderStatus.delivered =>
      'Your order has been delivered. Look at the files in your chat, then '
          'accept the delivery or ask for changes.',
    OrderStatus.completed => 'This order is completed. Thank you!',
    OrderStatus.cancelled => 'This order was cancelled.',
  };

  static String _revisionsLine(ServiceOrder order) =>
      order.revisionsAllowed == 0
      ? 'Not included in this offer'
      : '${order.revisionsLeft} of ${order.revisionsAllowed} left';

  Widget _content(ServiceOrder order) {
    // The order moved on elsewhere: nothing left to answer here.
    final step = order.canReview ? _step : _Step.overview;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(switch (step) {
          _Step.overview => order.serviceTitle,
          _Step.accept => 'Accept the delivery?',
          _Step.revise => 'What should we change?',
        }, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        ...switch (step) {
          _Step.overview => _overview(order),
          _Step.accept => _accept(order),
          _Step.revise => _revise(order),
        },
      ],
    );
  }

  List<Widget> get _problemText => [
    if (_problem != null) ...[
      Text(
        _problem!,
        key: const ValueKey('review-problem'),
        style: TextStyle(color: context.colors.danger, height: 1.4),
      ),
      const SizedBox(height: 14),
    ],
  ];

  List<Widget> _overview(ServiceOrder order) => [
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: order.status.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: order.status.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            order.status.icon,
            color: context.colors.readableStatus(order.status.color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _message(order),
              key: const ValueKey('review-message'),
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    _Line('Order', order.number),
    _Line('Price', order.formattedPrice),
    PaymentClock(
      order: order,
      builder: (now, state) =>
          Align(alignment: Alignment.centerLeft, child: PaymentBadge(state)),
    ),
    if (order.paymentTransactionId case final ref?)
      _Line('Transaction ID', ref),
    if (order.refundedAt case final at?) _Line('Refunded', formatOrderDate(at)),
    if (order.status == OrderStatus.cancelled && order.reasonLabel.isNotEmpty)
      _Line('Reason', order.reasonLabel),
    if (order.cancelledAt case final at?)
      _Line('Cancelled on', formatOrderDate(at)),
    if (order.paidAt case final at?) _Line('Paid', formatOrderDate(at)),
    if (order.deliveredAt case final at?)
      _Line('Delivered', formatOrderDate(at)),
    if (order.completedAt case final at?)
      _Line('Completed', formatOrderDate(at)),
    _Line('Revisions', _revisionsLine(order)),
    if (order.revisionsUsed > 0) _History(_revisions),
    const SizedBox(height: 16),
    ..._problemText,
    if (order.canReview) ...[
      FilledButton(
        key: const ValueKey('review-accept'),
        onPressed: () => _go(_Step.accept),
        child: const Text('Accept delivery'),
      ),
      if (order.canRequestRevision) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          key: const ValueKey('review-revise'),
          onPressed: () => _go(_Step.revise),
          child: const Text('Request a revision'),
        ),
      ],
      const SizedBox(height: 6),
    ],
    TextButton(
      key: const ValueKey('review-close'),
      onPressed: () => Navigator.pop(context),
      child: Text(order.canReview ? 'Not now' : 'Close'),
    ),
  ];

  List<Widget> _accept(ServiceOrder order) => [
    const Text(
      'This completes the order. You cannot request revisions afterwards.',
      style: TextStyle(height: 1.45),
    ),
    const SizedBox(height: 18),
    ..._problemText,
    FilledButton(
      key: const ValueKey('review-accept-confirm'),
      onPressed: _busy
          ? null
          : () => _send(() => widget.repository.acceptDelivery(order)),
      child: Text(_busy ? 'Please wait...' : 'Accept and complete'),
    ),
    const SizedBox(height: 6),
    TextButton(
      onPressed: _busy ? null : () => _go(_Step.overview),
      child: const Text('Back'),
    ),
  ];

  List<Widget> _revise(ServiceOrder order) => [
    Text(
      'This uses 1 of your ${order.revisionsLeft} remaining '
      '${order.revisionsLeft == 1 ? 'revision' : 'revisions'}.',
      style: TextStyle(color: context.colors.mutedText, height: 1.4),
    ),
    const SizedBox(height: 12),
    TextField(
      key: const ValueKey('revision-description'),
      controller: _description,
      enabled: !_busy,
      autofocus: true,
      minLines: 3,
      maxLines: 7,
      maxLength: OrderRevision.maxLength,
      decoration: const InputDecoration(
        hintText: 'For example: make the logo darker and use a larger font.',
      ),
      onChanged: (_) => setState(() {}),
    ),
    const SizedBox(height: 8),
    ..._problemText,
    FilledButton(
      key: const ValueKey('revision-send'),
      onPressed: _busy || _description.text.trim().isEmpty
          ? null
          : () => _send(
              () => widget.repository.requestRevision(order, _description.text),
            ),
      child: Text(_busy ? 'Please wait...' : 'Send request'),
    ),
    const SizedBox(height: 6),
    TextButton(
      onPressed: _busy ? null : () => _go(_Step.overview),
      child: const Text('Back'),
    ),
  ];
}

/// Everything the client asked to change, newest first.
class _History extends StatelessWidget {
  const _History(this.revisions);

  final List<OrderRevision> revisions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final revision in revisions)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Revision ${revision.number}'
                '${revision.requestedAt == null ? '' : ' · ${formatOrderDate(revision.requestedAt!)}'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                revision.description,
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(label, style: TextStyle(color: context.colors.mutedText)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
