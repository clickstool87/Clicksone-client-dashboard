import 'package:flutter/foundation.dart';

import '../../orders/models/service_order.dart';

/// The client's loyalty points: one for every completed order. Ten points
/// make the next order free; after that order the points start again.
@immutable
class LoyaltyPoints {
  const LoyaltyPoints(this.completedOrders);

  LoyaltyPoints.of(Iterable<ServiceOrder> orders)
    : this(orders.where((o) => o.status == OrderStatus.completed).length);

  static const goal = 10;

  /// What the free order may cost at most.
  static const offer =
      'Complete 10 orders and your 11th order is free, up to \$10,000.';

  final int completedOrders;

  /// Points filled now, 0 to [goal].
  int get points => completedOrders % (goal + 1);

  bool get freeOrderReady => points == goal;

  String get message {
    if (freeOrderReady) {
      return 'Your next order is free, up to \$10,000. Message our team '
          'before you order to use it.';
    }
    final left = goal - points;
    return left == 1
        ? 'Complete 1 more order to get your next one free.'
        : 'Complete $left more orders to get your next one free.';
  }
}
