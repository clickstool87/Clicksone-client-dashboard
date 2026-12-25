import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/order_revision.dart';
import '../models/service_order.dart';

/// The delivery can no longer be reviewed this way: the order changed in the
/// meantime, or no revisions are left. Nothing was changed.
class OrderReviewException implements Exception {
  const OrderReviewException(this.message);

  final String message;
}

/// The client's answer to a delivery of a custom offer's order, in
/// Firestore: accept it, or ask for changes. The same file is in the app and
/// the client dashboard. The database rules check the same limits.
class OrderReviews {
  const OrderReviews(this.db, this.uid);

  final FirebaseFirestore db;
  final String uid;

  static const _changed = OrderReviewException(
    'This order has just changed. Please check its status.',
  );

  /// Reads the order again inside [transaction]; it must still be waiting
  /// for the client's review.
  Future<ServiceOrder> _fresh(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    final data = (await transaction.get(ref)).data();
    if (data == null) throw _changed;
    final order = ServiceOrder.fromMap(ref.id, data);
    if (!order.canReview) throw _changed;
    return order;
  }

  /// Sends the order back to the team with what to change. Counts as one of
  /// the revisions the offer included.
  Future<void> requestRevision(String orderId, String description) async {
    final text = description.trim();
    if (text.isEmpty || text.length > OrderRevision.maxLength) {
      throw const OrderReviewException('Please describe what to change.');
    }
    return runOrderTransaction(db, (transaction) async {
      final ref = db.collection('orders').doc(orderId);
      final order = await _fresh(transaction, ref);
      if (!order.canRequestRevision) {
        throw const OrderReviewException(
          'All revisions of this order have been used.',
        );
      }
      final number = order.revisionsUsed + 1;
      transaction
        ..update(ref, {
          'status': OrderStatus.inProgress.value,
          'revisionsUsed': number,
          'revisionRequestedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        })
        ..set(ref.collection('revisions').doc('$number'), {
          'userId': uid,
          'number': number,
          'description': text,
          'requestedAt': FieldValue.serverTimestamp(),
        });
    });
  }

  /// Accepts the delivery: the order is completed.
  Future<void> accept(String orderId) => runOrderTransaction(db, (
    transaction,
  ) async {
    final ref = db.collection('orders').doc(orderId);
    final order = await _fresh(transaction, ref);
    transaction
      ..update(ref, {
        'status': OrderStatus.completed.value,
        'completedAt': FieldValue.serverTimestamp(),
        'teamSeen': false,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(db.collection('users').doc(uid).collection('notifications').doc(), {
        'type': 'order',
        'title': 'Order completed',
        'body':
            'You accepted the delivery of your ${order.serviceTitle} '
            'order ${order.number}. Thank you!',
        'orderId': orderId,
        'conversationId': order.conversationId ?? '',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
  });
}

/// Runs [change] as a Firestore transaction and lets its own exceptions
/// through. In the browser, Firestore hands an exception thrown inside a
/// transaction back as a JavaScript error, which no `on Exception` catches.
Future<void> runOrderTransaction(
  FirebaseFirestore db,
  Future<void> Function(Transaction transaction) change,
) async {
  Exception? thrown;
  try {
    await db.runTransaction((transaction) async {
      thrown = null;
      try {
        await change(transaction);
      } on Exception catch (error) {
        thrown = error;
        rethrow;
      }
    });
  } catch (_) {
    final original = thrown;
    if (original != null) throw original;
    rethrow;
  }
}
