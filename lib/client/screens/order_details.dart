import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../data/client_models.dart';
import 'client_widgets.dart';

/// Opens the details of an order the client made by accepting an offer.
Future<void> showOfferOrder(
  BuildContext context,
  ChatOffer offer, {
  ServiceOrder? order,
}) => showDialog<void>(
  context: context,
  builder: (_) => _OfferOrder(offer: offer, order: order),
);

/// "#A1B2C3" from an id.
String _number(String id) =>
    '#${(id.length > 6 ? id.substring(id.length - 6) : id).toUpperCase()}';

/// "29 Dec 2026".
String _day(DateTime date) => formatOrderDate(date).split(',').first;

class _OfferOrder extends StatelessWidget {
  const _OfferOrder({required this.offer, this.order});

  final ChatOffer offer;

  /// Null for an offer accepted before orders were made automatically.
  final ServiceOrder? order;

  OrderStatus get _status => order?.status ?? OrderStatus.awaitingPayment;

  String get _message => switch (_status) {
    OrderStatus.awaitingPayment =>
      order?.paymentRequested == true
          ? 'You asked for payment details. The ClicksOne Team will send them '
                'in the chat.'
          : 'Waiting for your payment. The ClicksOne Team starts once it is '
                'confirmed.',
    OrderStatus.inProgress when order?.revisionRequested == true =>
      'The ClicksOne Team is working on your revision.',
    OrderStatus.pending ||
    OrderStatus.inProgress => 'Paid. The ClicksOne Team is working on it.',
    OrderStatus.delivered =>
      order?.canReview == true
          ? 'Your order has been delivered. Use "Review delivery" to accept '
                'it or ask for changes.'
          : 'Your order has been delivered.',
    OrderStatus.completed => 'This order is completed.',
    OrderStatus.cancelled => 'This order was cancelled.',
  };

  @override
  Widget build(BuildContext context) {
    final started = offer.respondedAt ?? offer.createdAt;
    // Delivery days count from the payment, not from accepting.
    final due = order?.paidAt?.add(Duration(days: offer.deliveryDays));
    return Dialog(
      key: ValueKey('order-details-${offer.id}'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 16),
              child: Row(
                children: [
                  ServiceThumb(
                    serviceId: offer.serviceId,
                    label: offer.serviceTitle,
                    size: 56,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          offer.serviceTitle,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Order ${_number(offer.id)}'
                          '${offer.specialistName.isEmpty ? '' : ' · with ${offer.specialistName}'}',
                          style: TextStyle(
                            color: context.colors.mutedText,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: context.colors.border),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _status.color.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _status.color.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _status.icon,
                          color: context.colors.readableStatus(_status.color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _message,
                            key: const ValueKey('order-message'),
                            style: const TextStyle(fontSize: 13, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _Heading('What you get'),
                  if (offer.description.isNotEmpty)
                    Text(
                      offer.description,
                      style: const TextStyle(fontSize: 14, height: 1.45),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final item in [
                        offer.deliveryLabel,
                        if (offer.revisions > 0) offer.revisionsLabel,
                        ...offer.includes,
                      ])
                        Chip(
                          avatar: Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: context.colors.accentText,
                          ),
                          label: Text(item),
                          backgroundColor: context.colors.primarySoft,
                          side: BorderSide.none,
                          labelStyle: const TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _Heading('Timeline'),
                  _Line(label: 'Offer sent', value: _day(offer.createdAt)),
                  _Line(label: 'Accepted', value: _day(started)),
                  if (order?.paidAt case final paid?)
                    _Line(label: 'Paid', value: _day(paid)),
                  _Line(
                    key: const ValueKey('order-due'),
                    label: 'Expected delivery',
                    value: due == null
                        ? '${offer.deliveryDays} ${offer.deliveryDays == 1 ? 'day' : 'days'} after payment'
                        : _day(due),
                    strong: true,
                  ),
                  if (order?.deliveredAt case final delivered?)
                    _Line(label: 'Delivered', value: _day(delivered)),
                  if (order != null && order!.revisionsUsed > 0)
                    _Line(
                      label: 'Revisions used',
                      value:
                          '${order!.revisionsUsed} of '
                          '${order!.revisionsAllowed}',
                    ),
                  if (order?.completedAt case final completed?)
                    _Line(label: 'Completed', value: _day(completed)),
                  if (offer.askRequirements)
                    Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'The team will ask you for your project details in '
                        'the chat.',
                        style: TextStyle(
                          color: context.colors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  const _Heading('Price'),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.colors.surfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.colors.border),
                    ),
                    child: Column(
                      children: [
                        _Line(
                          label: offer.serviceTitle,
                          value: offer.priceLabel,
                        ),
                        Divider(height: 20, color: context.colors.border),
                        _Line(
                          key: const ValueKey('order-total'),
                          label: 'Total · one payment',
                          value: offer.priceLabel,
                          strong: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    this.strong = false,
    super.key,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: strong ? context.colors.text : context.colors.mutedText,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
              fontSize: 13.5,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
            fontSize: strong ? 16 : 13.5,
          ),
        ),
      ],
    ),
  );
}
