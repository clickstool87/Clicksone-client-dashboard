import 'package:cloud_firestore/cloud_firestore.dart';

import '../../messages/models/chat_offer.dart';
import '../../payments/payment_policy.dart';
import '../models/service_order.dart';

/// The client's side of orders made from custom offers, in Firestore. The
/// same file is in the app and the client dashboard, so an offer accepted in
/// either one makes the same order.
///
/// The order has the offer's id: one offer can only ever make one order.
class OfferOrders {
  const OfferOrders(this.db, this.uid);

  final FirebaseFirestore db;
  final String uid;

  /// Accepts or declines [offer]. Accepting also makes the order, waiting
  /// for payment, in the same write.
  Future<void> answer(ChatOffer offer, {required bool accept}) async {
    final ref = db.collection('offers').doc(offer.id);
    final change = {
      'status': accept ? 'accepted' : 'declined',
      'respondedAt': FieldValue.serverTimestamp(),
      'teamSeen': false,
    };
    if (!accept) return ref.update(change);
    if (!offer.hasValidTerms) throw StateError('Offer price unavailable');
    try {
      await (db.batch()
            ..update(ref, change)
            ..set(_order(offer.id), _data(offer)))
          .commit();
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      // The live rules do not know offer orders yet: keep the client's
      // answer. Their order is made when they open the payment ([ensure]).
      await ref.update(change);
    }
  }

  /// The order for an accepted offer. Offers accepted before orders were
  /// made automatically get theirs here.
  Future<void> ensure(ChatOffer offer) async {
    final mine = await db
        .collection('orders')
        .where('userId', isEqualTo: uid)
        .get();
    if (mine.docs.any((doc) => doc.id == offer.id)) return;
    if (!offer.hasValidTerms) throw StateError('Offer price unavailable');
    await _order(offer.id).set(_data(offer));
  }

  /// Recheck enrollment on the server to avoid racing a gateway rollout.
  /// Only the three existing legacy fields can be changed here.
  Future<void> requestPayment(ServiceOrder expected) =>
      db.runTransaction<void>((tx) async {
        final ref = _order(expected.id);
        final data = (await tx.get(ref)).data();
        if (data == null || data['userId'] != uid) {
          throw StateError('Order unavailable');
        }
        final order = ServiceOrder.fromMap(ref.id, data);
        if (!order.canRequestDetails(DateTime.now()) ||
            order.price != expected.price ||
            order.currency != expected.currency) {
          throw StateError('Payment details changed');
        }
        tx.update(ref, {
          'paymentStatus': 'requested',
          'paymentRequestedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  DocumentReference<Map<String, dynamic>> _order(String id) =>
      db.collection('orders').doc(id);

  /// The rules check these against the offer.
  Map<String, dynamic> _data(ChatOffer offer) => {
    'userId': uid,
    'offerId': offer.id,
    'serviceId': offer.serviceId,
    'serviceTitle': offer.serviceTitle,
    'specialistName': offer.specialistName,
    'packageId': 'custom',
    'packageName': 'Custom offer',
    'packageDetails': [
      if (offer.revisions > 0) offer.revisionsLabel,
      ...offer.includes,
    ].join(', '),
    'price': offer.price,
    'currency': offer.currency,
    'deliveryTime': offer.deliveryDays == 1
        ? '1 day'
        : '${offer.deliveryDays} days',
    'revisions': offer.revisions,
    'requirements': '',
    'status': OrderStatus.awaitingPayment.value,
    'paymentStatus': 'unpaid',
    'conversationId': offer.conversationId,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
