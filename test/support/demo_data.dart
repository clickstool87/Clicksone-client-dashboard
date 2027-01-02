import 'dart:async';
import 'dart:typed_data';

import 'package:clicksone_client_dashboard/client/data/client_auth.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/features/messages/data/chat_attachments.dart';
import 'package:clicksone_client_dashboard/features/profile/models/business_card.dart';

/// Sample data for tests only (the dashboard itself always uses the live
/// Firestore data). Changes stay in memory.
class DemoClientRepository implements ClientRepository {
  DemoClientRepository({
    DateTime? now,
    this.textActionsEnabled = false,
    this.enrollInCheckout = false,
  }) : _now = now ?? DateTime.now() {
    _seed();
  }

  final DateTime _now;
  final bool enrollInCheckout;

  void publishOrder(ServiceOrder order) {
    _orders.removeWhere((old) => old.id == order.id);
    _orders.insert(0, order);
    _changed.add(null);
  }

  @override
  final bool textActionsEnabled;
  final _orders = <ServiceOrder>[];
  final _chats = <ClientChat>[];
  final _messages = <String, List<ClientMessage>>{};
  final _offers = <ChatOffer>[];
  final _notices = <ClientNotice>[];
  final _files = <String, Uint8List>{};
  final _changed = StreamController<void>.broadcast();
  final answered = <String, bool>{};

  @override
  String get userId => 'client-1';

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changed.stream.map((_) => read());
  }

  @override
  Stream<List<ServiceOrder>> orders() => _watch(() => List.of(_orders));

  @override
  Stream<List<ClientChat>> chats() => _watch(() => List.of(_chats));

  @override
  Stream<List<ClientMessage>> messages(String chatId) =>
      _watch(() => List.of(_messages[chatId] ?? const <ClientMessage>[]));

  @override
  Stream<List<ChatOffer>> offers() => _watch(() => List.of(_offers));

  @override
  Stream<List<ClientNotice>> notices() => _watch(() => List.of(_notices));

  @override
  Stream<List<ClientService>> services() => _watch(() => fallbackServices);

  String _ensureChat(String? chatId) {
    if (chatId != null) return chatId;
    const id = 'new-chat';
    _chats.insert(
      0,
      ClientChat(
        id: id,
        title: 'ClicksOne Team',
        lastMessageAt: DateTime.now(),
      ),
    );
    return id;
  }

  @override
  Future<String> send(String? chatId, String text, {String? replyTo}) async {
    final id = _ensureChat(chatId);
    final list = _messages.putIfAbsent(id, () => []);
    list.add(
      ClientMessage(
        id: 'm${list.length}',
        text: text.trim(),
        senderId: userId,
        senderRole: 'customer',
        replyTo: replyTo,
        fromTeam: false,
        at: DateTime.now(),
      ),
    );
    _changed.add(null);
    return id;
  }

  @override
  Future<void> editText(String chatId, String messageId, String text) async {
    if (text.trim().isEmpty) throw ArgumentError('Empty message');
    _changeText(chatId, messageId, text.trim(), deleting: false);
  }

  @override
  Future<void> deleteText(String chatId, String messageId) async =>
      _changeText(chatId, messageId, 'Message deleted', deleting: true);

  void _changeText(
    String chatId,
    String messageId,
    String text, {
    required bool deleting,
  }) {
    final list = _messages[chatId]!;
    final index = list.indexWhere((message) => message.id == messageId);
    final original = list[index];
    if (!textActionsEnabled || !original.canChange(userId)) {
      throw StateError('Message cannot be changed.');
    }
    list[index] = ClientMessage(
      id: original.id,
      text: text,
      fromTeam: false,
      at: original.at,
      senderId: original.senderId,
      senderRole: original.senderRole,
      replyTo: original.replyTo,
      edited: !deleting,
      deleted: deleting,
      reactions: original.reactions,
    );
    _changed.add(null);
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
    final id = _ensureChat(upload?.conversationId ?? chatId);
    final fileId = upload?.id ?? 'f${_files.length}';
    upload?.conversationId = id;
    upload?.id = fileId;
    upload?.progress.value = 1;
    if (_files.containsKey(fileId)) return id;
    _files[fileId] = bytes;
    final list = _messages.putIfAbsent(id, () => []);
    final file = MessageAttachment(
      id: fileId,
      name: name,
      mime: mime,
      size: bytes.length,
      parts: 1,
      isImage: isImage,
    );
    list.add(
      ClientMessage(
        id: 'm${list.length}',
        text: file.fallbackText,
        fromTeam: false,
        at: DateTime.now(),
        attachment: file,
      ),
    );
    _changed.add(null);
    return id;
  }

  @override
  Future<Uint8List> attachmentBytes(
    String chatId,
    MessageAttachment file,
  ) async => _files[file.id] ?? Uint8List(0);

  @override
  Future<void> react(String chatId, String messageId, String? emoji) async {}

  @override
  Future<void> markRead(String chatId) async {
    final i = _chats.indexWhere((c) => c.id == chatId);
    if (i < 0 || _chats[i].unreadForUser == 0) return;
    final old = _chats[i];
    _chats[i] = ClientChat(
      id: old.id,
      title: old.title,
      orderId: old.orderId,
      lastMessage: old.lastMessage,
      lastMessageAt: old.lastMessageAt,
    );
    _changed.add(null);
  }

  @override
  Future<void> typing(String chatId) async => typingSent.add(chatId);

  /// Typing signals sent, for tests.
  final typingSent = <String>[];

  @override
  Future<void> answerOffer(ChatOffer offer, {required bool accept}) async {
    answered[offer.id] = accept;
    final i = _offers.indexWhere((o) => o.id == offer.id);
    _offers[i] = offer.copyWith(
      status: accept ? OfferStatus.accepted : OfferStatus.declined,
      teamSeen: false,
      at: DateTime.now(),
    );
    if (accept) await ensureOfferOrder(offer);
    _changed.add(null);
  }

  @override
  Future<void> ensureOfferOrder(ChatOffer offer) async {
    _orders.insert(
      0,
      ServiceOrder(
        id: offer.id,
        offerId: offer.id,
        serviceId: offer.serviceId,
        serviceTitle: offer.serviceTitle,
        specialistName: offer.specialistName,
        packageId: 'custom',
        packageName: 'Custom offer',
        packageDetails: offer.includes.join(', '),
        price: offer.price,
        currency: offer.currency,
        paymentFlowVersion: enrollInCheckout ? 1 : null,
        paymentDueAt: enrollInCheckout
            ? _now.add(const Duration(days: 4))
            : null,
        deliveryTime: '${offer.deliveryDays} days',
        requirements: '',
        revisions: offer.revisions,
        status: OrderStatus.awaitingPayment,
        paymentStatus: 'unpaid',
        createdAt: DateTime.now(),
        conversationId: offer.conversationId,
      ),
    );
    _changed.add(null);
  }

  void _change(String id, ServiceOrder Function(ServiceOrder) change) {
    final i = _orders.indexWhere((o) => o.id == id);
    _orders[i] = change(_orders[i]);
    _changed.add(null);
  }

  @override
  Future<void> requestPayment(ServiceOrder order) async =>
      _change(order.id, (o) => o.copyWith(paymentStatus: 'requested'));

  /// What the team does in the CSR dashboard once the money has arrived.
  void teamMarksPaid(String id) => _change(
    id,
    (o) => o.copyWith(
      status: OrderStatus.inProgress,
      paymentStatus: 'paid',
      paidAt: DateTime.now(),
    ),
  );

  void teamDelivers(String id) => _change(
    id,
    (o) =>
        o.copyWith(status: OrderStatus.delivered, deliveredAt: DateTime.now()),
  );

  void addNotice(ClientNotice notice) {
    _notices.insert(0, notice);
    _changed.add(null);
  }

  final _revisions = <String, List<OrderRevision>>{};

  /// What the next review answer fails with, for tests.
  Exception? reviewError;

  void _failIfAsked() {
    final error = reviewError;
    reviewError = null;
    if (error != null) throw error;
  }

  @override
  Stream<List<OrderRevision>> revisions(String orderId) =>
      _watch(() => List.of(_revisions[orderId] ?? const []));

  @override
  Future<void> requestRevision(ServiceOrder order, String description) async {
    _failIfAsked();
    _change(order.id, (o) {
      (_revisions[o.id] ??= []).insert(
        0,
        OrderRevision(
          number: o.revisionsUsed + 1,
          description: description,
          requestedAt: DateTime.now(),
        ),
      );
      return o.copyWith(
        status: OrderStatus.inProgress,
        revisionsUsed: o.revisionsUsed + 1,
        revisionRequestedAt: DateTime.now(),
      );
    });
  }

  @override
  Future<void> acceptDelivery(ServiceOrder order) async {
    _failIfAsked();
    _change(
      order.id,
      (o) => o.copyWith(
        status: OrderStatus.completed,
        completedAt: DateTime.now(),
        teamSeen: false,
      ),
    );
  }

  @override
  Future<void> markNoticeRead(ClientNotice notice) async {
    final i = _notices.indexWhere((n) => n.id == notice.id);
    _notices[i] = ClientNotice(
      id: notice.id,
      title: notice.title,
      body: notice.body,
      at: notice.at,
      type: notice.type,
      read: true,
      conversationId: notice.conversationId,
      orderId: notice.orderId,
    );
    _changed.add(null);
  }

  final _card = StreamController<void>.broadcast();
  BusinessCard? savedCard;
  Uint8List? savedPhoto;

  /// What saving the card or picture fails with, for tests.
  Exception? profileError;

  Stream<T> _watchCard<T>(T Function() read) async* {
    yield read();
    yield* _card.stream.map((_) => read());
  }

  @override
  Stream<BusinessCard?> businessCard() => _watchCard(() => savedCard);

  @override
  Stream<Uint8List?> profilePhoto() => _watchCard(() => savedPhoto);

  @override
  Future<void> saveBusinessCard(BusinessCard card) async {
    if (profileError case final error?) throw error;
    savedCard = card;
    _card.add(null);
  }

  @override
  Future<void> saveProfilePhoto(Uint8List? photo) async {
    if (profileError case final error?) throw error;
    savedPhoto = photo;
    _card.add(null);
  }

  void _seed() {
    _orders.addAll([
      ServiceOrder(
        id: 'order-a1b2c3',
        serviceId: 'website-design',
        serviceTitle: 'Website & Web Design',
        specialistName: 'Aksel',
        packageId: 'standard',
        packageName: 'Standard',
        packageDetails: '5 pages',
        price: 300,
        deliveryTime: '7 days',
        requirements: '',
        status: OrderStatus.inProgress,
        createdAt: _now.subtract(const Duration(days: 2)),
        conversationId: 'chat-1',
      ),
      ServiceOrder(
        id: 'order-d4e5f6',
        serviceId: 'branding-identity',
        serviceTitle: 'Branding & Brand Identity',
        specialistName: 'Icon',
        packageId: 'basic',
        packageName: 'Basic',
        packageDetails: 'Logo',
        price: 80,
        deliveryTime: '3 days',
        requirements: '',
        status: OrderStatus.completed,
        createdAt: _now.subtract(const Duration(days: 20)),
      ),
    ]);
    _chats.add(
      ClientChat(
        id: 'chat-1',
        title: 'Website & Web Design: Standard',
        orderId: 'order-a1b2c3',
        lastMessage: 'Sent you a custom offer',
        lastMessageAt: _now.subtract(const Duration(minutes: 5)),
        unreadForUser: 2,
      ),
    );
    _messages['chat-1'] = [
      ClientMessage(
        id: 'm0',
        text: 'Hi! I need a website for my bakery.',
        fromTeam: false,
        at: _now.subtract(const Duration(hours: 2)),
      ),
      ClientMessage(
        id: 'm1',
        text: 'Lovely! Aksel will start on your homepage today.',
        fromTeam: true,
        senderRole: 'team',
        at: _now.subtract(const Duration(hours: 1)),
      ),
      ClientMessage(
        id: 'm2',
        text: 'Custom offer: Presentation Design (\$15)',
        fromTeam: true,
        senderRole: 'team',
        at: _now.subtract(const Duration(minutes: 5)),
        offerId: 'offer-1',
      ),
    ];
    _offers.add(
      ChatOffer(
        id: 'offer-1',
        userId: userId,
        conversationId: 'chat-1',
        serviceId: 'presentation-design',
        serviceTitle: 'Presentation Design',
        description: 'A 10-slide pitch deck with animations.',
        price: 15,
        deliveryDays: 2,
        includes: const ['Source file'],
        status: OfferStatus.pending,
        createdAt: _now.subtract(const Duration(minutes: 5)),
      ),
    );
    _notices.add(
      ClientNotice(
        id: 'n1',
        title: 'New custom offer from ClicksOne Team',
        body: 'Sent you a custom offer',
        at: _now.subtract(const Duration(minutes: 5)),
        type: 'message',
        conversationId: 'chat-1',
      ),
    );
  }
}

/// For tests: logs in anyone as a sample client.
class DemoClientAuth implements ClientAuth {
  DemoClientAuth({this.loggedIn = false});

  bool loggedIn;

  static const user = ClientUser(
    uid: 'client-1',
    email: 'sara@example.com',
    name: 'Sara Malik',
  );

  @override
  Future<ClientUser?> current() async => loggedIn ? user : null;

  @override
  Future<ClientUser> logIn(String email, String password) async {
    loggedIn = true;
    return user;
  }

  @override
  Future<ClientUser> logInWithGoogle() async {
    loggedIn = true;
    return user;
  }

  @override
  Future<void> resetPassword(String email) async {}

  @override
  Future<void> logOut() async => loggedIn = false;
}
