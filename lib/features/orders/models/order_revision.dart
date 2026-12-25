import 'package:cloud_firestore/cloud_firestore.dart';

import 'service_order.dart' show dateFrom;

/// One round of changes a client asked for on a custom offer's order, from
/// `orders/{orderId}/revisions/{number}`.
class OrderRevision {
  const OrderRevision({
    required this.number,
    required this.description,
    this.requestedAt,
  });

  factory OrderRevision.fromMap(Map<String, dynamic> data) => OrderRevision(
    number: (data['number'] as num?)?.toInt() ?? 0,
    description: data['description'] as String? ?? '',
    requestedAt: dateFrom(data['requestedAt']),
  );

  /// The longest description the database accepts.
  static const maxLength = 2000;

  /// 1 for the first request, 2 for the second...
  final int number;
  final String description;
  final DateTime? requestedAt;
}

/// The revision requests of an order, newest first.
Stream<List<OrderRevision>> watchRevisions(
  FirebaseFirestore db,
  String orderId,
) => db
    .collection('orders')
    .doc(orderId)
    .collection('revisions')
    .orderBy('number', descending: true)
    .snapshots()
    .map(
      (snapshot) => [
        for (final doc in snapshot.docs) OrderRevision.fromMap(doc.data()),
      ],
    );
