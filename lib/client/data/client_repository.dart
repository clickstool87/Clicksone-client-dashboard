import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/messages/data/chat_attachments.dart';
import '../../features/orders/data/offer_orders.dart';
import '../../features/orders/data/order_reviews.dart';
import '../../features/orders/models/order_revision.dart' show watchRevisions;
import '../../features/profile/models/business_card.dart';
import 'client_models.dart';

/// Everything the client dashboard reads and changes, on the same Firestore
/// data as the Clicksone app and the CSR dashboard.
const clientTextActionsApproved = bool.fromEnvironment('CLIENT_TEXT_ACTIONS');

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
  Future<String> send(String? chatId, String text, {String? replyTo});

  bool get textActionsEnabled;
  Future<void> editText(String chatId, String messageId, String text);
  Future<void> deleteText(String chatId, String messageId);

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

  /// The client's business card, or null when there is none yet. The mobile
  /// app uses the same card.
  Stream<BusinessCard?> businessCard();
  Future<void> saveBusinessCard(BusinessCard card);

  /// The client's profile picture (a small JPEG), or null.
  Stream<Uint8List?> profilePhoto();

  /// Null removes the picture.
  Future<void> saveProfilePhoto(Uint8List? photo);

  /// The signed-in client's id.
  String get userId;
}

class FirestoreClientRepository implements ClientRepository {
  FirestoreClientRepository(
    this.db,
    this.userId, {
    this.textActionsEnabled = clientTextActionsApproved,
  }) : _files = FirestoreAttachmentStore(db);

  final FirebaseFirestore db;
  @override
  final String userId;
  @override
  final bool textActionsEnabled;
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
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ServiceOrder.fromMap(
              doc.id,
              doc.data(),
              awaitingServer:
                  doc.metadata.isFromCache || doc.metadata.hasPendingWrites,
            ),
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
            ClientNotice.fromMap(
              doc.id,
              doc.data(),
              silent:
                  snapshot.metadata.isFromCache ||
                  doc.metadata.hasPendingWrites ||
                  doc.data()['senderId'] == userId,
            ),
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
    String? replyTo,
  }) async {
    final ref = _chats.doc(chatId);
    final messages = ref.collection('messages');
    final message = <String, dynamic>{
      'senderId': userId,
      'senderRole': 'customer',
      'text': text,
      'attachment': ?attachment?.toMap(),
      'replyTo': ?replyTo,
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
      final batch = db.batch()
        ..set(messages.doc(), message)
        ..update(ref, summary);
      await batch.commit();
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
  Future<String> send(String? chatId, String text, {String? replyTo}) async {
    final body = _checkedText(text);
    if (replyTo != null) {
      if (!textActionsEnabled ||
          chatId == null ||
          replyTo.isEmpty ||
          replyTo.contains('/')) {
        throw StateError('Reply is unavailable.');
      }
      final target = await _chats
          .doc(chatId)
          .collection('messages')
          .doc(replyTo)
          .get();
      final original = target.data();
      if (original == null ||
          !ClientMessage.fromMap(replyTo, original).canReply) {
        throw StateError('The original message is unavailable.');
      }
    }
    final id = await _chatFor(chatId, body);
    await _post(id, text: body, preview: body, replyTo: replyTo);
    return id;
  }

  String _checkedText(String text) {
    final body = text.trim();
    if (body.isEmpty || body.runes.length > 2000) {
      throw ArgumentError('Enter a message of 1 to 2,000 characters.');
    }
    return body;
  }

  @override
  Future<void> editText(String chatId, String messageId, String text) =>
      _changeText(chatId, messageId, _checkedText(text), deleting: false);

  @override
  Future<void> deleteText(String chatId, String messageId) =>
      _changeText(chatId, messageId, 'Message deleted', deleting: true);

  Future<void> _changeText(
    String chatId,
    String messageId,
    String body, {
    required bool deleting,
  }) async {
    if (!textActionsEnabled)
      throw StateError('Message actions are unavailable.');
    final chat = _chats.doc(chatId);
    final messages = chat.collection('messages');
    final message = messages.doc(messageId);
    final before = (await chat.get(
      const GetOptions(source: Source.server),
    )).data();
    if (before?['userId'] != userId)
      throw StateError('The chat is unavailable.');
    final latest = await messages
        .orderBy('createdAt', descending: true)
        .limit(1)
        .get(const GetOptions(source: Source.server));
    await db.runTransaction((transaction) async {
      final data = (await transaction.get(message)).data();
      final current = (await transaction.get(chat)).data();
      if (current?['userId'] != userId ||
          data == null ||
          !ClientMessage.fromMap(messageId, data).canChange(userId)) {
        throw StateError('This message cannot be changed.');
      }
      if (!deleting && body == data['text']) return;
      transaction.update(message, {
        'text': body,
        deleting ? 'deletedAt' : 'editedAt': FieldValue.serverTimestamp(),
      });
      if (latest.docs.firstOrNull?.id == messageId &&
          current?['lastMessageAt'] == before?['lastMessageAt'] &&
          current?['lastMessage'] == data['text'] &&
          current?['lastSenderRole'] == 'customer' &&
          current?['unreadForUser'] == 0) {
        transaction.update(chat, {'lastMessage': body});
      }
    });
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
      _offerOrders.requestPayment(order);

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

  /// `users/{uid}/profileCard/design` and `.../photo`, as in the mobile app.
  DocumentReference<Map<String, dynamic>> _profileCard(String part) =>
      db.collection('users').doc(userId).collection('profileCard').doc(part);

  static const _saveTime = Duration(seconds: 15);

  /// "Nothing there" only counts when the server says so: without internet
  /// the browser also reports a document it has not seen as missing.
  Stream<Map<String, dynamic>?> _watchProfileCard(String part) =>
      _profileCard(part)
          .snapshots(includeMetadataChanges: true)
          .where((doc) => doc.exists || !doc.metadata.isFromCache)
          .map((doc) => doc.data());

  @override
  Stream<BusinessCard?> businessCard() => _watchProfileCard(
    'design',
  ).map((data) => data == null ? null : BusinessCard.fromJson(data));

  @override
  Future<void> saveBusinessCard(BusinessCard card) => _profileCard('design')
      .set({...card.toJson(), 'updatedAt': FieldValue.serverTimestamp()})
      .timeout(_saveTime);

  @override
  Stream<Uint8List?> profilePhoto() => _watchProfileCard('photo').map((data) {
    final bytes = data?['data'];
    return bytes is Blob ? bytes.bytes : null;
  });

  @override
  Future<void> saveProfilePhoto(Uint8List? photo) {
    final doc = _profileCard('photo');
    final write = photo == null
        ? doc.delete()
        : doc.set({
            'data': Blob(photo),
            'updatedAt': FieldValue.serverTimestamp(),
          });
    return write.timeout(_saveTime);
  }
}
