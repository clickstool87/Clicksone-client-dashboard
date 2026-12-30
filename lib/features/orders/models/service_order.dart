import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../payments/money.dart';

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

// Malformed settlement data must not look like absent optional fields.
bool _invalidPaymentData(Map<String, dynamic> data) {
  for (final key in const [
    'paymentMethod',
    'paymentProvider',
    'paymentTransactionId',
    'paymentConfirmedBy',
    'paymentStore',
    'paymentProductId',
    'cancellationReason',
    'cancelledBy',
  ]) {
    if (data[key] != null && _text(data[key]) == null) return true;
  }
  for (final key in const [
    'paidAt',
    'refundedAt',
    'cancelledAt',
    'paymentRequestedAt',
  ]) {
    if (data[key] != null && dateFrom(data[key]) == null) return true;
  }
  return false;
}

/// Where an order is. Stored in Firestore as [value].
enum OrderStatus {
  /// An accepted custom offer the client has not paid for yet.
  awaitingPayment(
    'awaiting_payment',
    'Awaiting payment',
    Icons.credit_card_outlined,
    Color(0xFFE07B00),
  ),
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

  /// The path of an order made from a custom offer: paid first, then made.
  static const offerSteps = [awaitingPayment, inProgress, delivered, completed];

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
    this.currency = 'USD',
    this.paymentReviewRequired = false,
    this.invalidDeadline = false,
    this.invalidPaymentData = false,
    this.awaitingServer = false,
    this.paymentFlowVersion,
    this.paymentMethod,
    this.paymentProvider,
    this.paymentTransactionId,
    this.paymentConfirmedBy,
    this.paymentStore,
    this.paymentProductId,
    this.refundedAt,
    this.firstReminderDueAt,
    this.finalReminderDueAt,
    this.firstReminderAt,
    this.finalReminderAt,
    this.cancelledAt,
    this.cancellationReason,
    this.cancelledBy,
    this.offerId,
    this.revisions,
    this.paidAt,
    this.paymentRequestedAt,
    this.revisionsUsed = 0,
    this.deliveredAt,
    this.completedAt,
    this.revisionRequestedAt,
    this.lastReminderAt,
    this.paymentDueAt,
    this.teamSeen = true,
  });

  /// Reads a Firestore `orders` document. A server timestamp that has not
  /// arrived yet counts as now.
  factory ServiceOrder.fromMap(
    String id,
    Map<String, dynamic> data, {
    bool awaitingServer = false,
  }) => ServiceOrder(
    id: id,
    awaitingServer: awaitingServer,
    serviceId: data['serviceId'] as String? ?? '',
    serviceTitle: data['serviceTitle'] as String? ?? '',
    specialistName: data['specialistName'] as String? ?? '',
    packageId: data['packageId'] as String? ?? '',
    packageName: data['packageName'] as String? ?? '',
    packageDetails: data['packageDetails'] as String? ?? '',
    price: wholeUnits(data['price']),
    deliveryTime: data['deliveryTime'] as String? ?? '',
    requirements: data['requirements'] as String? ?? '',
    status: OrderStatus.fromValue(data['status'] as String?),
    createdAt: dateFrom(data['createdAt']) ?? DateTime.now(),
    conversationId: (data['conversationId'] as String?)?.isNotEmpty == true
        ? data['conversationId'] as String
        : null,
    paymentStatus: _text(data['paymentStatus']),
    invalidPaymentData: _invalidPaymentData(data),
    currency:
        _text(data['currency'])?.toUpperCase() ??
        (data['offerId'] == null && data['currency'] == null ? 'USD' : ''),
    paymentReviewRequired:
        data['paymentReviewRequired'] != null &&
        data['paymentReviewRequired'] != false,
    invalidDeadline:
        data['paymentDueAt'] != null && dateFrom(data['paymentDueAt']) == null,
    paymentFlowVersion: switch (data['paymentFlowVersion']) {
      null => null,
      final int version => version,
      _ => -1,
    },

    paymentMethod: _text(data['paymentMethod']),
    paymentProvider: _text(data['paymentProvider']),
    paymentTransactionId: _text(data['paymentTransactionId']),
    paymentConfirmedBy: _text(data['paymentConfirmedBy']),
    paymentStore: _text(data['paymentStore']),
    paymentProductId: _text(data['paymentProductId']),
    refundedAt: dateFrom(data['refundedAt']),
    firstReminderDueAt: dateFrom(data['firstReminderDueAt']),
    finalReminderDueAt: dateFrom(data['finalReminderDueAt']),
    firstReminderAt: dateFrom(data['firstReminderAt']),
    finalReminderAt: dateFrom(data['finalReminderAt']),
    cancelledAt: dateFrom(data['cancelledAt']),
    cancellationReason: _text(data['cancellationReason']),
    cancelledBy: _text(data['cancelledBy']),
    offerId: data['offerId'] as String?,
    revisions: (data['revisions'] as num?)?.toInt(),
    paidAt: dateFrom(data['paidAt']),
    paymentRequestedAt: dateFrom(data['paymentRequestedAt']),
    revisionsUsed: ((data['revisionsUsed'] as num?)?.toInt() ?? 0).clamp(
      0,
      1 << 30,
    ),
    deliveredAt: dateFrom(data['deliveredAt']),
    completedAt: dateFrom(data['completedAt']),
    revisionRequestedAt: dateFrom(data['revisionRequestedAt']),
    lastReminderAt: dateFrom(data['lastReminderAt']),
    paymentDueAt: dateFrom(data['paymentDueAt']),
    teamSeen: data['teamSeen'] as bool? ?? true,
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

  final String currency;
  final bool paymentReviewRequired;
  final bool invalidDeadline;
  final bool invalidPaymentData;

  /// Local snapshot metadata only. Never part of the creation map.
  final bool awaitingServer;
  final int? paymentFlowVersion;
  final String? paymentMethod;
  final String? paymentProvider;
  final String? paymentTransactionId;
  final String? paymentConfirmedBy;
  final String? paymentStore;
  final String? paymentProductId;
  final DateTime? refundedAt;
  final DateTime? firstReminderDueAt;
  final DateTime? finalReminderDueAt;
  final DateTime? firstReminderAt;
  final DateTime? finalReminderAt;
  final DateTime? cancelledAt;
  final String? cancellationReason;
  final String? cancelledBy;

  /// Financial state is independent of work status.
  final String? paymentStatus;

  /// The custom offer this order was made from, if any.
  final String? offerId;

  /// Rounds of changes the custom offer included.
  final int? revisions;

  /// When the team confirmed the payment.
  final DateTime? paidAt;

  /// When the client asked for payment details.
  final DateTime? paymentRequestedAt;

  /// Rounds of changes the client has asked for so far.
  final int revisionsUsed;

  /// When the team last delivered the work.
  final DateTime? deliveredAt;

  /// When the client accepted the delivery (or the team completed the order).
  final DateTime? completedAt;

  /// When the client last asked for changes.
  final DateTime? revisionRequestedAt;

  /// When the team last reminded the client to pay.
  final DateTime? lastReminderAt;

  /// Server-assigned payment deadline, independent of delivery.
  final DateTime? paymentDueAt;

  /// False from the client accepting a delivery until the team has seen it.
  final bool teamSeen;

  /// Made from a custom offer. Only these have reviews and revisions.
  bool get isCustom => offerId != null;

  bool get isFinished =>
      status == OrderStatus.completed || status == OrderStatus.cancelled;

  /// Rounds of changes the accepted offer includes; none for packages.
  int get revisionsAllowed => isCustom && (revisions ?? 0) > 0 ? revisions! : 0;

  int get revisionsLeft =>
      revisionsAllowed > revisionsUsed ? revisionsAllowed - revisionsUsed : 0;

  /// Delivered and waiting for the client to accept it or ask for changes.
  bool get canReview =>
      isCustom &&
      isPaid &&
      !paymentReviewRequired &&
      status == OrderStatus.delivered;

  bool get canRequestRevision => canReview && revisionsLeft > 0;

  /// The client asked for changes that have not been delivered yet.
  bool get revisionRequested {
    final asked = revisionRequestedAt;
    if (!isCustom || status != OrderStatus.inProgress || asked == null) {
      return false;
    }
    return deliveredAt == null || !asked.isBefore(deliveredAt!);
  }

  // Earlier manual confirmations and package purchases predate gateway IDs.
  bool get hasBankConfirmation =>
      paymentTransactionId != null &&
      paidAt != null &&
      price > 0 &&
      offerId == id &&
      currency.isNotEmpty &&
      !invalidPaymentData;

  bool get isPaid =>
      paymentStatus == 'paid' &&
      (paymentFlowVersion == null ||
          (paymentFlowVersion == 1 &&
              hasBankConfirmation &&
              refundedAt == null &&
              (status == OrderStatus.inProgress ||
                  status == OrderStatus.delivered ||
                  status == OrderStatus.completed)));

  bool get awaitsPayment => status == OrderStatus.awaitingPayment;

  /// The client asked the team for payment details.
  bool get paymentRequested => awaitsPayment && paymentStatus == 'requested';

  List<OrderStatus> get steps =>
      offerId == null ? OrderStatus.steps : OrderStatus.offerSteps;

  String get formattedPrice =>
      price > 0 ? formatMoney(price, currency) : 'Price unavailable';

  /// Short number shown to the customer, e.g. "#A1B2C3".
  String get number =>
      '#${(id.length > 6 ? id.substring(id.length - 6) : id).toUpperCase()}';

  bool get canCancel =>
      (status == OrderStatus.pending || awaitsPayment) &&
      !awaitingServer &&
      !paymentReviewRequired &&
      (paymentFlowVersion == null ||
          (paymentFlowVersion == 1 &&
              !invalidPaymentData &&
              (paymentStatus == 'unpaid' || paymentStatus == 'failed') &&
              paymentTransactionId == null &&
              paidAt == null &&
              refundedAt == null)) &&
      paymentStatus != 'processing' &&
      paymentStatus != 'verifying' &&
      !isPaid &&
      paymentStatus != 'refunded';

  ServiceOrder copyWith({
    OrderStatus? status,
    String? conversationId,
    String? paymentStatus,
    DateTime? paidAt,
    int? revisionsUsed,
    DateTime? deliveredAt,
    DateTime? completedAt,
    DateTime? revisionRequestedAt,
    DateTime? lastReminderAt,
    bool? teamSeen,
  }) => ServiceOrder(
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
    paymentStatus: paymentStatus ?? this.paymentStatus,
    currency: currency,
    paymentReviewRequired: paymentReviewRequired,
    invalidDeadline: invalidDeadline,
    invalidPaymentData: invalidPaymentData,
    awaitingServer: awaitingServer,
    paymentFlowVersion: paymentFlowVersion,
    paymentMethod: paymentMethod,
    paymentProvider: paymentProvider,
    paymentTransactionId: paymentTransactionId,
    paymentConfirmedBy: paymentConfirmedBy,
    paymentStore: paymentStore,
    paymentProductId: paymentProductId,
    refundedAt: refundedAt,
    firstReminderDueAt: firstReminderDueAt,
    finalReminderDueAt: finalReminderDueAt,
    firstReminderAt: firstReminderAt,
    finalReminderAt: finalReminderAt,
    cancelledAt: cancelledAt,
    cancellationReason: cancellationReason,
    cancelledBy: cancelledBy,
    offerId: offerId,
    revisions: revisions,
    paidAt: paidAt ?? this.paidAt,
    paymentRequestedAt: paymentRequestedAt,
    revisionsUsed: revisionsUsed ?? this.revisionsUsed,
    deliveredAt: deliveredAt ?? this.deliveredAt,
    completedAt: completedAt ?? this.completedAt,
    revisionRequestedAt: revisionRequestedAt ?? this.revisionRequestedAt,
    lastReminderAt: lastReminderAt ?? this.lastReminderAt,
    paymentDueAt: paymentDueAt,
    teamSeen: teamSeen ?? this.teamSeen,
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
