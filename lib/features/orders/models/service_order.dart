import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';

/// Where an order is. Stored in Firestore as [value].
enum OrderStatus {
  pending('pending', 'Pending', AppIcons.pending, Color(0xFFFFA62B)),
  inProgress('in_progress', 'In Progress', AppIcons.clock, Color(0xFF6732FF)),
  delivered('delivered', 'Delivered', AppIcons.delivery, Color(0xFF2F9BFF)),
  completed('completed', 'Completed', AppIcons.verified, Color(0xFF37B980)),
  cancelled('cancelled', 'Cancelled', AppIcons.cancel, Color(0xFF9A93AE));

  const OrderStatus(this.value, this.label, this.icon, this.color);

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  /// The normal path an order takes, for the status timeline.
  static const steps = [pending, inProgress, delivered, completed];

  static OrderStatus fromValue(String? value) => OrderStatus.values.firstWhere(
    (status) => status.value == value,
    orElse: () => OrderStatus.pending,
  );
}

/// An order placed from a service's packages.
class ServiceOrder {
  const ServiceOrder({
    required this.id,
    required this.serviceId,
    required this.serviceTitle,
    required this.specialistName,
    required this.packageId,
    required this.packageName,
    required this.packageDetails,
    required this.price,
    required this.deliveryTime,
    required this.requirements,
    required this.status,
    required this.createdAt,
    this.conversationId,
    this.isDemo = false,
    this.paymentStatus,
  });

  /// Reads a Firestore `orders` document. A server timestamp that has not
  /// arrived yet counts as now.
  factory ServiceOrder.fromMap(String id, Map<String, dynamic> data) =>
      ServiceOrder(
        id: id,
        serviceId: data['serviceId'] as String? ?? '',
        serviceTitle: data['serviceTitle'] as String? ?? '',
        specialistName: data['specialistName'] as String? ?? '',
        packageId: data['packageId'] as String? ?? '',
        packageName: data['packageName'] as String? ?? '',
        packageDetails: data['packageDetails'] as String? ?? '',
        price: (data['price'] as num?)?.toInt() ?? 0,
        deliveryTime: data['deliveryTime'] as String? ?? '',
        requirements: data['requirements'] as String? ?? '',
        status: OrderStatus.fromValue(data['status'] as String?),
        createdAt: dateFrom(data['createdAt']) ?? DateTime.now(),
        conversationId: (data['conversationId'] as String?)?.isNotEmpty == true
            ? data['conversationId'] as String
            : null,
        paymentStatus: data['paymentStatus'] as String?,
      );

  final String id;
  final String serviceId;
  final String serviceTitle;
  final String specialistName;
  final String packageId;
  final String packageName;
  final String packageDetails;
  final int price;
  final String deliveryTime;
  final String requirements;
  final OrderStatus status;
  final DateTime createdAt;
  final String? conversationId;

  /// Kept on this phone only (Firebase sign-in is not on yet).
  final bool isDemo;

  /// In-app purchase: `paid` once the store confirmed it (the team may set
  /// `refunded`); `verifying` on orders from older app builds. Null when no
  /// payment was made.
  final String? paymentStatus;

  bool get isPaid => paymentStatus == 'paid';

  String get formattedPrice => '\$$price';

  /// Short number shown to the customer, e.g. "#A1B2C3".
  String get number =>
      '#${(id.length > 6 ? id.substring(id.length - 6) : id).toUpperCase()}';

  bool get canCancel => status == OrderStatus.pending;

  ServiceOrder copyWith({OrderStatus? status, String? conversationId}) =>
      ServiceOrder(
        id: id,
        serviceId: serviceId,
        serviceTitle: serviceTitle,
        specialistName: specialistName,
        packageId: packageId,
        packageName: packageName,
        packageDetails: packageDetails,
        price: price,
        deliveryTime: deliveryTime,
        requirements: requirements,
        status: status ?? this.status,
        createdAt: createdAt,
        conversationId: conversationId ?? this.conversationId,
        isDemo: isDemo,
        paymentStatus: paymentStatus,
      );
}

/// Firestore Timestamp, DateTime or ISO text to a local DateTime.
DateTime? dateFrom(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value.toLocal();
  if (value is String) return DateTime.tryParse(value)?.toLocal();
  try {
    // cloud_firestore Timestamp, without importing it here.
    return ((value as dynamic).toDate() as DateTime).toLocal();
  } on Object {
    return null;
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "16 Dec 2026, 3:05 PM"
String formatOrderDate(DateTime date) {
  final hour = date.hour == 0
      ? 12
      : (date.hour > 12 ? date.hour - 12 : date.hour);
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '${date.day} ${_months[date.month - 1]} ${date.year}, $hour:$minute $period';
}
