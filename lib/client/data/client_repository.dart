import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/messages/data/chat_attachments.dart';
import '../../features/orders/data/offer_orders.dart';
import '../../features/orders/data/order_reviews.dart';
import '../../features/orders/models/order_revision.dart' show watchRevisions;
import 'client_models.dart';

/// Everything the client dashboard reads and changes, on the same Firestore
/// data as the Clicksone app and the CSR dashboard.
abstract class ClientRepository {
  Stream<List<ServiceOrder>> orders();

  /// The client's chats with the ClicksOne Team, latest first.
  Stream<List<ClientChat>> chats();
  Stream<List<ClientMessage>> messages(String chatId);
  Stream<List<ChatOffer>> offers();
  Stream<List<ClientNotice>> notices();
  Stream<List<ClientService>> services();

  /// Sends [text] in [chatId], or starts the chat with the ClicksOne Team when
  /// there is none yet. Returns the chat's id.
  Future<String> send(String? chatId, String text);

  Future<String> sendAttachment(
    String? chatId, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
    AttachmentUpload? upload,
  });

  Future<Uint8List> attachmentBytes(String chatId, MessageAttachment file);

  /// The client's own reaction on a message (null removes it).
  Future<void> react(String chatId, String messageId, String? emoji);

  /// The client has read the chat.
  Future<void> markRead(String chatId);

  /// Shows "Typing..." to the team for a few seconds.
  Future<void> typing(String chatId);

  /// Accepts or declines an open offer. Accepting makes the order, awaiting
  /// payment.
  Future<void> answerOffer(ChatOffer offer, {required bool accept});

  /// Makes the order of an accepted offer that has none yet.
  Future<void> ensureOfferOrder(ChatOffer offer);

  /// Asks the team for payment details for an order awaiting payment.
  Future<void> requestPayment(ServiceOrder order);

  /// Asks for changes to a delivered custom order. Throws an
  /// [OrderReviewException] when that is not possible (any more).
  Future<void> requestRevision(ServiceOrder order, String description);

  /// Accepts the delivery of a custom order, which completes it. Throws an
  /// [OrderReviewException] when that is not possible (any more).
  Future<void> acceptDelivery(ServiceOrder order);

  /// The changes asked for on an order, newest first.
  Stream<List<OrderRevision>> revisions(String orderId);

  Future<void> markNoticeRead(ClientNotice notice);

  /// The signed-in client's id.
  String get userId;
}

class FirestoreClientRepository implements ClientRepository {
  FirestoreClientRepository(this.db, this.userId)
    : _files = FirestoreAttachmentStore(db);

  final FirebaseFirestore db;
  @override
  final String userId;
  final FirestoreAttachmentStore _files;
  late final _offerOrders = OfferOrders(db, userId);
  late final _reviews = OrderReviews(db, userId);
  DateTime? _lastTyping;

  CollectionReference<Map<String, dynamic>> get _chats =>
      db.collection('conversations');

  @override
  Stream<List<ServiceOrder>> orders() => db
      .collection('orders')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ServiceOrder.fromMap(doc.id, doc.data()),
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  @override
  Stream<List<ClientChat>> chats() => _chats
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (snapshot) =>
            [
              for (final doc in snapshot.docs)
                ClientChat.fromMap(doc.id, doc.data()),
            ]..sort(
              (a, b) => (b.lastMessageAt ?? DateTime(2000)).compareTo(
                a.lastMessageAt ?? DateTime(2000),
              ),
            ),
      );

  @override
  Stream<List<ClientMessage>> messages(String chatId) => _chats
      .doc(chatId)
      .collection('messages')
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ClientMessage.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<List<ChatOffer>> offers() => db
      .collection('offers')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ChatOffer.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<List<ClientNotice>> notices() => db
      .collection('users')
      .doc(userId)
      .collection('notifications')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ClientNotice.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<List<ClientService>> services() =>
      db.collection('services').snapshots().map((snapshot) {
        final list = [
          for (final doc in snapshot.docs)
            if (doc.data()['active'] != false)
              (
                order: (doc.data()['sortOrder'] as num?)?.toInt() ?? 999,
                service: ClientService(
                  id: doc.id,
                  title: doc.data()['title'] as String? ?? doc.id,
                  specialistName: doc.data()['specialistName'] as String? ?? '',
                ),
              ),
        ]..sort((a, b) => a.order.compareTo(b.order));
        return [for (final item in list) item.service];
      });

  /// The chat to write in: [chatId], or a new chat with the ClicksOne Team.
  Future<String> _chatFor(String? chatId, String firstText) async {
    if (chatId != null) return chatId;
    final ref = _chats.doc();
    await ref.set({
      'userId': userId,
      'title': teamName,
      'lastMessage': firstText,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderRole': 'customer',
      'unreadForUser': 0,
      'unreadForTeam': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> _post(
    String chatId, {
    required String text,
    required String preview,
    MessageAttachment? attachment,
  }) async {
    final ref = _chats.doc(chatId);
    final messages = ref.collection('messages');
    final message = <String, dynamic>{
      'senderId': userId,
      'senderRole': 'customer',
      'text': text,
      'attachment': ?attachment?.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    };
    final summary = <String, dynamic>{
      'lastMessage': preview,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderRole': 'customer',
      'unreadForUser': 0,
      'unreadForTeam': FieldValue.increment(1),
    };
    if (attachment == null) {
      await messages.add(message);
      await ref.update(summary);
      return;
    }

    // The uploaded file also identifies the message. Commit both the message
    // and its unread count once, even if the first reply from Firestore is lost.
    final attachmentMessage = messages.doc(attachment.id);
    await db.runTransaction((transaction) async {
      if ((await transaction.get(attachmentMessage)).exists) return;
      transaction.set(attachmentMessage, message);
      transaction.update(ref, summary);
    });
  }

  @override
  Future<String> send(String? chatId, String text) async {
    final body = text.trim();
    final id = await _chatFor(chatId, body);
    await _post(id, text: body, preview: body);
    return id;
  }

  @override
  Future<String> sendAttachment(
    String? chatId, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
    AttachmentUpload? upload,
  }) async {
    if (bytes.length > maxAttachmentBytes) throw const AttachmentTooBig();
    final preview = isImage ? 'Sent a photo' : 'Sent a file: $name';
    final id = await _chatFor(upload?.conversationId ?? chatId, preview);
    final (fileId, parts) = await _files.save(
      id,
      userId,
      bytes,
      upload: upload,
    );
    final attachment = MessageAttachment(
      id: fileId,
      name: name.length > 120 ? name.substring(name.length - 120) : name,
      mime: mime,
      size: bytes.length,
      parts: parts,
      isImage: isImage,
    );
    await _post(
      id,
      text: attachment.fallbackText,
      preview: preview,
      attachment: attachment,
    ).timeout(const Duration(seconds: 60));
    return id;
  }

  @override
  Future<Uint8List> attachmentBytes(String chatId, MessageAttachment file) =>
      _files.load(chatId, file);

  @override
  Future<void> react(String chatId, String messageId, String? emoji) => _chats
      .doc(chatId)
      .collection('messages')
      .doc(messageId)
      .update({'reactions.$userId': emoji ?? FieldValue.delete()});

  @override
  Future<void> markRead(String chatId) =>
      _chats.doc(chatId).update({'unreadForUser': 0});

  @override
  Future<void> typing(String chatId) async {
    final last = _lastTyping;
    if (last != null && DateTime.now().difference(last).inSeconds < 3) return;
    _lastTyping = DateTime.now();
    try {
      await _chats.doc(chatId).update({
        'customerTypingAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException {
      // Typing is only a nicety.
    }
  }

  @override
  Future<void> answerOffer(ChatOffer offer, {required bool accept}) =>
      _offerOrders.answer(offer, accept: accept);

  @override
  Future<void> ensureOfferOrder(ChatOffer offer) => _offerOrders.ensure(offer);

  @override
  Future<void> requestPayment(ServiceOrder order) =>
      _offerOrders.requestPayment(order.id);

  @override
  Future<void> requestRevision(ServiceOrder order, String description) async =>
      _reviews.requestRevision(order.id, description);

  @override
  Future<void> acceptDelivery(ServiceOrder order) => _reviews.accept(order.id);

  @override
  Stream<List<OrderRevision>> revisions(String orderId) =>
      watchRevisions(db, orderId);

  @override
  Future<void> markNoticeRead(ClientNotice notice) => db
      .collection('users')
      .doc(userId)
      .collection('notifications')
      .doc(notice.id)
      .update({'read': true});
}
