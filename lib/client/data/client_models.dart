import '../../features/messages/data/message_reactions.dart';
import '../../features/messages/models/conversation.dart'
    show MessageAttachment;
import '../../features/orders/models/service_order.dart';

export '../../features/messages/models/chat_offer.dart';
export '../../features/messages/models/conversation.dart'
    show MessageAttachment;
export '../../features/orders/models/order_revision.dart' show OrderRevision;
export '../../features/orders/models/service_order.dart'
    show OrderStatus, ServiceOrder, dateFrom, formatOrderDate;

/// The signed-in client.
class ClientUser {
  const ClientUser({
    required this.uid,
    required this.email,
    required this.name,
    this.joinedAt,
  });

  final String uid;
  final String email;
  final String name;
  final DateTime? joinedAt;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.first.isEmpty ? '?' : parts.first[0];
    final second = parts.length > 1 && parts[1].isNotEmpty ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }
}

/// The name clients see for the team.
const teamName = 'ClicksOne Team';

/// The team's name before it was corrected; still in saved chats and notices.
const _oldTeamName = 'Clicks Team';

/// A chat's title. Only the old default title is corrected; any other title
/// is shown as it was written.
String chatTitle(String? saved) =>
    saved == null || saved == _oldTeamName ? teamName : saved;

/// The client's chat with the ClicksOne Team (`conversations/{id}`).
class ClientChat {
  const ClientChat({
    required this.id,
    required this.title,
    this.orderId = '',
    this.lastMessage = '',
    this.lastMessageAt,
    this.unreadForUser = 0,
    this.teamTypingAt,
  });

  factory ClientChat.fromMap(String id, Map<String, dynamic> data) =>
      ClientChat(
        id: id,
        title: chatTitle(data['title'] as String?),
        orderId: data['orderId'] as String? ?? '',
        lastMessage: data['lastMessage'] as String? ?? '',
        lastMessageAt: dateFrom(data['lastMessageAt']),
        unreadForUser: (data['unreadForUser'] as num?)?.toInt() ?? 0,
        teamTypingAt: dateFrom(data['teamTypingAt']),
      );

  final String id;
  final String title;
  final String orderId;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unreadForUser;
  final DateTime? teamTypingAt;

  /// The team typed in the last few seconds. Sending clears [teamTypingAt].
  bool get teamTyping {
    final at = teamTypingAt;
    if (at == null) return false;
    // Allows a little clock difference between this computer and the server.
    final age = DateTime.now().difference(at);
    return age < const Duration(seconds: 6) &&
        age > const Duration(seconds: -30);
  }
}

/// One chat message.
class ClientMessage {
  const ClientMessage({
    required this.id,
    required this.text,
    required this.fromTeam,
    required this.at,
    this.attachment,
    this.reactions = const {},
    this.offerId,
    this.senderId = '',
    this.senderRole = '',
    this.replyTo,
    this.edited = false,
    this.deleted = false,
    this.system = false,
    this.editableShape = true,
  });

  factory ClientMessage.fromMap(String id, Map<String, dynamic> data) =>
      ClientMessage(
        id: id,
        text: data['text'] as String? ?? '',
        fromTeam: data['senderRole'] == 'team',
        senderId: data['senderId'] as String? ?? '',
        senderRole: data['senderRole'] as String? ?? '',
        replyTo: data['replyTo'] as String?,
        edited: data['editedAt'] != null,
        deleted: data['deletedAt'] != null,
        system: data.containsKey('type') || data.containsKey('system'),
        editableShape: data.keys.every(_editableTextKeys.contains),
        at: dateFrom(data['createdAt']) ?? DateTime.now(),
        attachment: MessageAttachment.fromMap(data['attachment']),
        reactions: reactionsFrom(data['reactions']),
        offerId: data['offerId'] as String?,
      );

  final String id;
  final String text;
  final bool fromTeam;
  final DateTime at;
  final MessageAttachment? attachment;
  final Map<String, String> reactions;
  final String? offerId;
  final String senderId;
  final String senderRole;
  final String? replyTo;
  final bool edited;
  final bool deleted;
  final bool system;
  final bool editableShape;

  static const _editableTextKeys = {
    'senderId',
    'senderRole',
    'text',
    'createdAt',
    'reactions',
    'replyTo',
    'editedAt',
  };

  bool get canReply =>
      !deleted &&
      !system &&
      offerId == null &&
      (senderRole == 'customer' || senderRole == 'team');

  bool canChange(String uid) =>
      canReply &&
      editableShape &&
      senderRole == 'customer' &&
      senderId == uid &&
      attachment == null &&
      text.trim().isNotEmpty;

  String get quoteText =>
      deleted ? 'This message was deleted' : attachment?.name ?? text;

  /// Clipboard text excludes attachment placeholders, preserving whitespace.
  String? get copyText {
    if (!canReply || visibleText.trim().isEmpty) return null;
    if (attachment case final file?) {
      if (text == 'Sent a photo' || text == 'Sent a file: ${file.name}') {
        return null;
      }
    }
    return text;
  }

  /// The text to show: none when it only names the attachment.
  String get visibleText => deleted
      ? 'This message was deleted'
      : attachment != null && text == attachment!.fallbackText
      ? ''
      : text;
}

/// A notice in the client's bell (`users/{uid}/notifications`).
class ClientNotice {
  const ClientNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    this.silent = false,
    this.type = 'system',
    this.read = false,
    this.conversationId = '',
    this.orderId = '',
  });

  factory ClientNotice.fromMap(
    String id,
    Map<String, dynamic> data, {
    bool silent = false,
  }) => ClientNotice(
    id: id,
    // Titles, and the text of order notices, are written by the
    // dashboards. Other texts quote a chat message: leave those alone.
    silent: silent || dateFrom(data['createdAt']) == null,
    title: _corrected(data['title']),
    body: data['type'] == 'order'
        ? _corrected(data['body'])
        : data['body'] as String? ?? '',
    at: dateFrom(data['createdAt']) ?? DateTime.now(),
    type: data['type'] as String? ?? 'system',
    read: data['read'] == true,
    conversationId: data['conversationId'] as String? ?? '',
    orderId: data['orderId'] as String? ?? '',
  );

  static String _corrected(Object? text) =>
      (text as String? ?? '').replaceAll(_oldTeamName, teamName);

  final String id;
  final String title;
  final String body;
  final bool silent;
  final DateTime at;
  final String type;
  final bool read;
  final String conversationId;
  final String orderId;
}

/// One of Clicksone's services, for the Services menu.
class ClientService {
  const ClientService({
    required this.id,
    required this.title,
    this.specialistName = '',
  });

  final String id;
  final String title;
  final String specialistName;
}

/// When an order is due: the day it was placed plus its delivery days
/// (e.g. "3 days"); null when the delivery time has no number.
DateTime? dueDate(ServiceOrder order) {
  // The delivery days of a custom offer start once it is paid.
  if (order.awaitsPayment) return null;
  // The first date is past its use once the client asked for changes.
  if (order.revisionRequested) return null;
  final match = RegExp(r'(\d+)').firstMatch(order.deliveryTime);
  if (match == null) return null;
  return (order.paidAt ?? order.createdAt).add(
    Duration(days: int.parse(match.group(1)!)),
  );
}

/// "Just now", "5 min", "3 h", "2 d" or the date.
String timeAgo(DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final gap = (now ?? DateTime.now()).difference(at);
  if (gap.inMinutes < 1) return 'Just now';
  if (gap.inHours < 1) return '${gap.inMinutes} min';
  if (gap.inDays < 1) return '${gap.inHours} h';
  if (gap.inDays < 7) return '${gap.inDays} d';
  return formatOrderDate(at).split(',').first;
}

/// The specialist's picture for each service (from the app).
const _serviceImages = {
  'branding-identity': 'icon',
  'ui-ux-design': 'nexa',
  'website-design': 'aksel',
  'presentation-design': 'lyra',
  'print-publication': 'victor',
  'motion-graphics': 'ziva',
  'video-multimedia': 'jinpark',
  'graphic-design': 'nero',
  'illustration-art': 'blaze',
  'social-media-design': 'knox',
  'advertising-marketing': 'nova',
  'ecommerce-design': 'zora',
  'email-newsletter': 'jacks',
  'fashion-apparel': 'goldie',
};

/// The picture for a service id, e.g. `assets/characters/lyra.jpg`.
String? serviceImage(String serviceId) {
  final name = _serviceImages[serviceId];
  return name == null ? null : 'assets/characters/$name.jpg';
}

/// The services, in case the live list cannot load.
const fallbackServices = [
  ClientService(
    id: 'branding-identity',
    title: 'Branding & Brand Identity',
    specialistName: 'Icon',
  ),
  ClientService(
    id: 'ui-ux-design',
    title: 'UI/UX Design',
    specialistName: 'Nexa',
  ),
  ClientService(
    id: 'website-design',
    title: 'Website & Web Design',
    specialistName: 'Aksel',
  ),
  ClientService(
    id: 'presentation-design',
    title: 'Presentation Design',
    specialistName: 'Lyra',
  ),
  ClientService(
    id: 'print-publication',
    title: 'Print & Publication',
    specialistName: 'Victor',
  ),
  ClientService(
    id: 'motion-graphics',
    title: 'Motion Graphics',
    specialistName: 'Ziva',
  ),
  ClientService(
    id: 'video-multimedia',
    title: 'Video & Multimedia',
    specialistName: 'Jinpark',
  ),
  ClientService(
    id: 'graphic-design',
    title: 'Graphic Design',
    specialistName: 'Nero',
  ),
  ClientService(
    id: 'illustration-art',
    title: 'Illustration & Art',
    specialistName: 'Blaze',
  ),
  ClientService(
    id: 'social-media-design',
    title: 'Social Media Design',
    specialistName: 'Knox',
  ),
  ClientService(
    id: 'advertising-marketing',
    title: 'Advertising & Marketing',
    specialistName: 'Nova',
  ),
  ClientService(
    id: 'ecommerce-design',
    title: 'Ecommerce Design',
    specialistName: 'Zora',
  ),
  ClientService(
    id: 'email-newsletter',
    title: 'Email & Newsletter',
    specialistName: 'Jacks',
  ),
  ClientService(
    id: 'fashion-apparel',
    title: 'Fashion & Apparel',
    specialistName: 'Goldie',
  ),
];

/// Clicksone's links for the Growth & Marketing menu.
class CompanyLink {
  const CompanyLink(this.label, this.url, this.description);

  final String label;
  final String url;
  final String description;
}

const companyLinks = [
  CompanyLink('Website', 'https://clicksone.com/', 'Explore our services'),
  CompanyLink(
    'Instagram',
    'https://www.instagram.com/clicksone87/',
    'See recent work and studio updates',
  ),
  CompanyLink(
    'Behance',
    'https://www.behance.net/Makkin-sol',
    'Browse our design projects',
  ),
];
