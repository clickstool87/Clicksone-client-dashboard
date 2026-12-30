import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/payments/payment_policy.dart';
import '../data/client_models.dart';

/// Recompute from the absolute deadline on every tick and browser resume.
/// Timers change presentation only. Expiry never writes to the order.
class PaymentClock extends StatefulWidget {
  const PaymentClock({
    required this.order,
    required this.builder,
    this.now,
    super.key,
  });
  final ServiceOrder order;
  final DateTime Function()? now;
  final Widget Function(DateTime now, PaymentState state) builder;
  @override
  State<PaymentClock> createState() => _PaymentClockState();
}

class _PaymentClockState extends State<PaymentClock>
    with WidgetsBindingObserver {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _timer?.cancel();
    final now = (widget.now?.call() ?? DateTime.now()).toUtc();
    final state = widget.order.paymentState(now);
    final due = widget.order.paymentDueAt;
    if (due != null &&
        widget.order.awaitsPayment &&
        (state == PaymentState.unpaid || state == PaymentState.failed) &&
        due.isAfter(now)) {
      final remaining = due.toUtc().difference(now).inMicroseconds;
      final next = remaining % Duration.microsecondsPerMinute;
      _timer = Timer(
        Duration(
          microseconds: next == 0 ? Duration.microsecondsPerMinute : next,
        ),
        () {
          if (mounted) setState(() {});
        },
      );
    }
    return widget.builder(now, state);
  }
}

String timeRemaining(Duration remaining) {
  if (remaining <= Duration.zero) return 'Payment expired';
  final minutes = (remaining.inMicroseconds / Duration.microsecondsPerMinute)
      .ceil();
  return '${minutes ~/ 1440}d ${minutes ~/ 60 % 24}h ${minutes % 60}m remaining';
}

Color paymentColor(BuildContext context, PaymentState state) {
  final c = context.colors;
  return switch (state) {
    PaymentState.paid => c.success,
    PaymentState.expired ||
    PaymentState.failed => c.isDark ? c.danger : const Color(0xFFB42B44),
    PaymentState.unpaid ||
    PaymentState.review => c.isDark ? c.warning : const Color(0xFF955301),
    PaymentState.cancelled || PaymentState.unknown => c.mutedText,
    _ => c.accentText,
  };
}

class PaymentBadge extends StatelessWidget {
  const PaymentBadge(this.state, {super.key});
  final PaymentState state;
  @override
  Widget build(BuildContext context) {
    final color = paymentColor(context, state);
    final label = switch (state) {
      PaymentState.paid => 'Paid',
      PaymentState.failed => 'Failed',
      PaymentState.processing => 'Verifying',
      PaymentState.requested => 'Details requested',
      _ => state.label,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          label,
          semanticsLabel: 'Payment status, $label',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class PaymentDeadline extends StatelessWidget {
  const PaymentDeadline(this.order, this.now, {super.key});
  final ServiceOrder order;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final due = order.paymentDueAt;
    if (due == null) return const SizedBox.shrink();
    final remaining = due.toUtc().difference(now.toUtc());
    final state = order.paymentState(now);
    final active =
        order.awaitsPayment &&
        (state == PaymentState.failed || state == PaymentState.unpaid);
    final finalWarning = active && order.finalReminderAt != null;
    final color = paymentColor(
      context,
      !active
          ? PaymentState.unknown
          : remaining <= const Duration(hours: 6)
          ? PaymentState.expired
          : finalWarning || remaining <= const Duration(hours: 24)
          ? PaymentState.unpaid
          : PaymentState.processing,
    );
    return Container(
      key: const ValueKey('payment-deadline'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule_rounded, color: color, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (finalWarning)
                  Text(
                    'Final payment reminder',
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                Text(
                  active ? timeRemaining(remaining) : 'Payment deadline',
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatOrderDate(due.toLocal())} · local time',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.colors.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
