import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/payments/payment_policy.dart';
import '../data/client_models.dart';
import 'client_widgets.dart';
import 'payment_status.dart';

/// Which orders "My orders" shows.
enum OrderFilter {
  active('Active'),
  all('All orders'),
  delivered('Delivered'),
  completed('Completed'),
  cancelled('Cancelled');

  const OrderFilter(this.label);

  final String label;

  bool shows(ServiceOrder order) => switch (this) {
    OrderFilter.all => true,
    OrderFilter.active =>
      order.awaitsPayment ||
          order.canReview ||
          order.status == OrderStatus.pending ||
          order.status == OrderStatus.inProgress,
    OrderFilter.delivered => order.status == OrderStatus.delivered,
    OrderFilter.completed => order.status == OrderStatus.completed,
    OrderFilter.cancelled => order.status == OrderStatus.cancelled,
  };
}

/// "My orders": a filter and the client's orders with their status, due date
/// and price.
class OrdersSection extends StatefulWidget {
  const OrdersSection({
    required this.orders,
    required this.loaded,
    required this.onAsk,
    required this.onPay,
    required this.onReview,
    super.key,
  });

  final List<ServiceOrder> orders;
  final bool loaded;

  /// Opens the chat about an order.
  final ValueChanged<ServiceOrder> onAsk;

  /// Opens the payment of an order awaiting payment.
  final ValueChanged<ServiceOrder> onPay;

  /// Opens the review and progress of a custom offer's order.
  final ValueChanged<ServiceOrder> onReview;

  @override
  State<OrdersSection> createState() => _OrdersSectionState();
}

class _OrdersSectionState extends State<OrdersSection> {
  OrderFilter _filter = OrderFilter.active;

  /// Closed: one line, so the inbox below has the room. Open: the list.
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final order in widget.orders)
        if (_filter.shows(order)) order,
    ];
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 840 && (width < 1100 || width >= 1230);
    final active = widget.orders.where(OrderFilter.active.shows).length;
    final summary = !widget.loaded
        ? 'Loading your orders...'
        : widget.orders.isEmpty
        ? 'No orders yet'
        : '$active active · ${widget.orders.length} in total';
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('orders-toggle'),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: context.colors.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: context.colors.border),
                    ),
                    child: Icon(
                      Icons.receipt_long_outlined,
                      color: context.colors.accentText,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My orders',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          summary,
                          key: const ValueKey('orders-summary'),
                          style: TextStyle(
                            color: context.colors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_open)
                    _FilterMenu(
                      value: _filter,
                      counts: {
                        for (final filter in OrderFilter.values)
                          filter: widget.orders.where(filter.shows).length,
                      },
                      onChanged: (filter) => setState(() => _filter = filter),
                    ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.expand_more),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: !widget.loaded
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : shown.isEmpty
                          ? _Empty(
                              text: widget.orders.isEmpty
                                  ? 'You have no orders yet. Ask the '
                                        'ClicksOne Team in the inbox about what you need.'
                                  : 'No ${_filter.label.toLowerCase()} orders.',
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (wide) const _HeaderRow(),
                                Flexible(
                                  child: ListView(
                                    shrinkWrap: true,
                                    children: [
                                      for (final order in shown)
                                        wide
                                            ? _OrderRow(
                                                order: order,
                                                onAsk: () =>
                                                    widget.onAsk(order),
                                                onPay: () =>
                                                    widget.onPay(order),
                                                onReview: () =>
                                                    widget.onReview(order),
                                              )
                                            : _OrderCard(
                                                order: order,
                                                onAsk: () =>
                                                    widget.onAsk(order),
                                                onPay: () =>
                                                    widget.onPay(order),
                                                onReview: () =>
                                                    widget.onReview(order),
                                              ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterMenu extends StatelessWidget {
  const _FilterMenu({
    required this.value,
    required this.counts,
    required this.onChanged,
  });

  final OrderFilter value;
  final Map<OrderFilter, int> counts;
  final ValueChanged<OrderFilter> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<OrderFilter>(
    key: const ValueKey('orders-filter'),
    tooltip: 'Show orders',
    position: PopupMenuPosition.under,
    onSelected: onChanged,
    itemBuilder: (context) => [
      for (final filter in OrderFilter.values)
        PopupMenuItem(
          value: filter,
          child: Row(
            children: [
              Expanded(child: Text('${filter.label} (${counts[filter]})')),
              if (filter == value) const Icon(Icons.check, size: 18),
            ],
          ),
        ),
    ],
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${value.label} (${counts[value]})',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    ),
  );
}

TextStyle _columnStyle(BuildContext context) => TextStyle(
  color: context.colors.mutedText,
  fontSize: 11,
  fontWeight: FontWeight.w800,
  letterSpacing: 0.6,
);

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: context.colors.surfaceMuted,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(flex: 5, child: Text('SERVICE', style: _columnStyle(context))),
        Expanded(flex: 3, child: Text('STATUS', style: _columnStyle(context))),
        Expanded(
          flex: 3,
          child: Text('DUE DATE', style: _columnStyle(context)),
        ),
        Expanded(flex: 2, child: Text('PRICE', style: _columnStyle(context))),
        SizedBox(width: 44),
      ],
    ),
  );
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.order,
    required this.onAsk,
    required this.onPay,
    required this.onReview,
  });

  final ServiceOrder order;
  final VoidCallback onAsk;
  final VoidCallback onPay;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('order-${order.id}'),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.colors.border)),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 5,
          child: Row(
            children: [
              ServiceThumb(
                serviceId: order.serviceId,
                label: order.serviceTitle,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.serviceTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${order.number} · ${order.packageName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                    if (order.isCustom || order.paymentStatus != null)
                      _PaymentLink(order: order, onOpen: onPay),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: Align(
            alignment: Alignment.centerLeft,
            child: StatusChip(order.status),
          ),
        ),
        Expanded(flex: 3, child: _Due(order: order)),
        Expanded(
          flex: 2,
          child: order.awaitsPayment && order.isCustom
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: _PayButton(order: order, onPay: onPay),
                )
              : order.isCustom
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: _ReviewButton(order: order, onReview: onReview),
                )
              : Text(
                  '${order.formattedPrice} · One payment',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
        ),
        SizedBox(
          width: 44,
          child: IconButton(
            tooltip: 'Ask about this order',
            onPressed: onAsk,
            icon: Icon(
              Icons.chat_bubble_outline,
              size: 20,
              color: context.colors.accentText,
            ),
          ),
        ),
      ],
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onAsk,
    required this.onPay,
    required this.onReview,
  });

  final ServiceOrder order;
  final VoidCallback onAsk;
  final VoidCallback onPay;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('order-${order.id}'),
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.colors.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.colors.border),
    ),
    child: Row(
      children: [
        ServiceThumb(
          serviceId: order.serviceId,
          label: order.serviceTitle,
          size: 48,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.serviceTitle,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(order.status),
                  if (order.isCustom || order.paymentStatus != null)
                    _PaymentLink(order: order, onOpen: onPay),
                  if (order.awaitsPayment && order.isCustom)
                    _PayButton(order: order, onPay: onPay)
                  else if (order.isCustom)
                    _ReviewButton(order: order, onReview: onReview)
                  else
                    Text(
                      order.formattedPrice,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  _Due(order: order),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Ask about this order',
          onPressed: onAsk,
          icon: Icon(
            Icons.chat_bubble_outline,
            color: context.colors.accentText,
          ),
        ),
      ],
    ),
  );
}

class _PaymentLink extends StatelessWidget {
  const _PaymentLink({required this.order, required this.onOpen});
  final ServiceOrder order;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => PaymentClock(
    order: order,
    builder: (now, state) => TextButton(
      key: ValueKey('payment-details-${order.id}'),
      onPressed: onOpen,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 38),
        alignment: Alignment.centerLeft,
      ),
      child: Semantics(
        label: 'Open payment summary for ${order.number}',
        child: PaymentBadge(state),
      ),
    ),
  );
}

class _PayButton extends StatelessWidget {
  const _PayButton({required this.order, required this.onPay});
  final ServiceOrder order;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) => PaymentClock(
    order: order,
    builder: (now, state) {
      final canPay = order.canRequestDetails(now) || order.canCheckout(now);
      if (!canPay) {
        return Text(
          order.formattedPrice,
          style: const TextStyle(fontWeight: FontWeight.w700),
        );
      }
      return FilledButton(
        key: ValueKey('pay-order-${order.id}'),
        onPressed: onPay,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: Text(
          'Pay ${order.formattedPrice}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      );
    },
  );
}

/// "Review" on a delivery that waits for the client's answer, else the price
/// with the order's progress behind it.
class _ReviewButton extends StatelessWidget {
  const _ReviewButton({required this.order, required this.onReview});

  final ServiceOrder order;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final key = ValueKey('review-order-${order.id}');
    const text = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700);
    return order.canReview
        ? FilledButton(
            key: key,
            onPressed: onReview,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('Review', style: text),
          )
        : TextButton(
            key: key,
            onPressed: onReview,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: EdgeInsets.zero,
            ),
            child: Text('${order.formattedPrice} · Details', style: text),
          );
  }
}

/// The due date, red when it has passed on an order still being made.
class _Due extends StatelessWidget {
  const _Due({required this.order});

  final ServiceOrder order;

  @override
  Widget build(BuildContext context) {
    if (order.awaitsPayment && order.paymentDueAt != null) {
      return PaymentClock(
        order: order,
        builder: (now, state) {
          final due = order.paymentDueAt!;
          final active =
              state == PaymentState.unpaid || state == PaymentState.failed;
          return Text(
            active ? timeRemaining(due.difference(now)) : _day(due),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: paymentColor(context, state),
            ),
          );
        },
      );
    }
    final due = order.status == OrderStatus.cancelled ? null : dueDate(order);
    if (due == null) {
      return Text('—', style: TextStyle(color: context.colors.mutedText));
    }
    final open =
        order.status == OrderStatus.pending ||
        order.status == OrderStatus.inProgress;
    final late = open && DateTime.now().isAfter(due);
    return Text(
      late ? 'Late · ${_day(due)}' : _day(due),
      style: TextStyle(
        fontSize: 13,
        color: late ? context.colors.danger : context.colors.text,
        fontWeight: late ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
    decoration: BoxDecoration(
      color: context.colors.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Icon(Icons.receipt_long_outlined, color: context.colors.accentText),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.mutedText),
        ),
      ],
    ),
  );
}

/// "29 Dec 2026" (the date only).
String _day(DateTime date) => formatOrderDate(date).split(',').first;
