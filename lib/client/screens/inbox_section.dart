import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../features/messages/data/chat_attachments.dart';
import '../../features/messages/widgets/chat_attachment_widgets.dart';
import '../../features/messages/widgets/message_reactions.dart';
import '../../features/messages/widgets/offer_card.dart';
import '../data/client_models.dart';
import '../data/client_repository.dart';
import 'client_widgets.dart';
import 'emoji_picker.dart';
import 'order_details.dart';
import 'order_review_dialog.dart';
import 'payment_dialog.dart';

/// The inbox: the client's chat with the ClicksOne Team, with photos and
/// files, emoji, reactions and the team's custom offers.
class InboxSection extends StatefulWidget {
  const InboxSection({
    required this.chats,
    required this.selected,
    required this.offers,
    required this.orders,
    required this.repository,
    required this.onSelect,
    required this.draft,
    this.height,
    super.key,
  });

  /// A fixed height on small screens; null fills the space it is given.
  final double? height;

  final List<ClientChat> chats;

  /// The open chat; null opens the latest one.
  final String? selected;
  final Map<String, ChatOffer> offers;

  /// The client's orders by id; an accepted offer's order has the offer's
  /// id. Null while they load.
  final Map<String, ServiceOrder>? orders;
  final ClientRepository repository;
  final ValueChanged<String> onSelect;

  /// Text another part of the page puts in the reply box (e.g. "Ask about
  /// this service").
  final ValueNotifier<String?> draft;

  @override
  State<InboxSection> createState() => _InboxSectionState();
}

class _InboxSectionState extends State<InboxSection> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _staged = <PickedAttachment>[];
  final _uploading = <PickedAttachment>[];
  final _uploads = Expando<AttachmentUpload>();

  AttachmentUpload _uploadOf(PickedAttachment file) =>
      _uploads[file] ??= AttachmentUpload();
  bool _sending = false;
  String? _streamFor;
  Stream<List<ClientMessage>>? _messages;
  final _answering = <String>{};
  (String, ClientMessage)? _reply;
  final _messageAnchors = <String, GlobalKey>{};
  int _lastMessageCount = 0;

  ClientChat? get _chat {
    final chats = widget.chats;
    if (chats.isEmpty) return null;
    return chats.where((c) => c.id == widget.selected).firstOrNull ??
        chats.first;
  }

  @override
  void initState() {
    super.initState();
    widget.draft.addListener(_takeDraft);
  }

  @override
  void didUpdateWidget(InboxSection old) {
    super.didUpdateWidget(old);
    if (_reply?.$1 != _chat?.id) _reply = null;
    if (old.draft != widget.draft) {
      old.draft.removeListener(_takeDraft);
      widget.draft.addListener(_takeDraft);
    }
  }

  @override
  void dispose() {
    widget.draft.removeListener(_takeDraft);
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _takeDraft() {
    final text = widget.draft.value;
    if (text == null) return;
    widget.draft.value = null;
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _focus.requestFocus();
  }

  /// The messages of the open chat; marks it read when it has unread ones.
  Stream<List<ClientMessage>>? _messagesFor(ClientChat? chat) {
    if (chat == null) return null;
    if (_streamFor != chat.id) {
      _streamFor = chat.id;
      _messageAnchors.clear();
      _lastMessageCount = 0;
      _pinned = true;
      _messages = widget.repository.messages(chat.id);
    }
    if (chat.unreadForUser > 0) {
      unawaited(widget.repository.markRead(chat.id).catchError((_) {}));
    }
    return _messages;
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if ((text.isEmpty && _staged.isEmpty) || _sending) return;
    final files = [..._staged];
    final reply = _reply;
    setState(() {
      _sending = true;
      _staged.clear();
      _uploading.addAll(files);
    });
    var chatId = _chat?.id;
    final failed = <PickedAttachment>[];
    for (final file in files) {
      try {
        chatId = await widget.repository.sendAttachment(
          chatId,
          name: file.name,
          mime: file.mime,
          bytes: file.bytes,
          isImage: file.isImage,
          upload: _uploadOf(file),
        );
      } on Exception {
        failed.add(file);
      }
      if (mounted) setState(() => _uploading.remove(file));
    }
    var textFailed = false;
    if (text.isNotEmpty) {
      try {
        chatId = await widget.repository.send(
          chatId,
          text,
          replyTo: reply?.$1 == chatId ? reply?.$2.id : null,
        );
        if (_text.text.trim() == text) _text.clear();
        if (identical(_reply, reply)) _reply = null;
      } on Object {
        textFailed = true;
      }
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _staged.insertAll(0, failed);
    });
    if (chatId != null && chatId != widget.selected) widget.onSelect(chatId);
    if (failed.isNotEmpty || textFailed) {
      _say('Could not send. Please try again.');
    }
  }

  List<ReactionMenuAction> _textActions(
    ClientChat chat,
    ClientMessage message,
  ) {
    if (!message.canReply) return const [];
    final canWrite = widget.repository.textActionsEnabled;
    return [
      if (canWrite)
        ReactionMenuAction(
          label: 'Reply',
          icon: Icons.reply_rounded,
          onTap: () {
            if (!mounted || _chat?.id != chat.id) return;
            setState(() => _reply = (chat.id, message));
            _focus.requestFocus();
          },
        ),
      if (message.copyText case final text?)
        ReactionMenuAction(
          label: 'Copy',
          icon: Icons.content_copy_rounded,
          onTap: () => _copyMessage(text),
        ),
      if (canWrite && message.canChange(widget.repository.userId)) ...[
        ReactionMenuAction(
          label: 'Edit',
          icon: Icons.edit_outlined,
          onTap: () => _editMessage(chat, message),
        ),
        ReactionMenuAction(
          label: 'Delete',
          icon: Icons.delete_outline,
          onTap: () => _deleteMessage(chat, message),
        ),
      ],
    ];
  }

  Future<void> _copyMessage(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      _say('Message copied');
    } on Object {
      _say('Could not copy the message. Check your clipboard permissions.');
    }
  }

  Future<void> _editMessage(ClientChat chat, ClientMessage message) async {
    final edited = await showDialog<String>(
      context: context,
      builder: (_) => _EditTextDialog(text: message.text),
    );
    if (!mounted || edited == null) return;
    try {
      await widget.repository.editText(chat.id, message.id, edited);
    } on Object {
      _say('Could not save the edit. Please try again.');
    }
  }

  Future<void> _deleteMessage(ClientChat chat, ClientMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text(
          'This message will appear as deleted in the conversation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await widget.repository.deleteText(chat.id, message.id);
    } on Object {
      _say('Could not delete the message. Please try again.');
    }
  }

  Future<void> _jumpToOriginal(List<ClientMessage> history, String id) async {
    final index = history.indexWhere((message) => message.id == id);
    if (index < 0 || !_scroll.hasClients) return;
    _pinned = false;
    if (_messageAnchors[id]?.currentContext == null) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent * index / history.length);
      await WidgetsBinding.instance.endOfFrame;
    }
    // The chat list renders only nearby rows. Approach an offscreen target
    // via the currently mounted rows instead of assuming an item height.
    for (
      var attempt = 0;
      attempt < 24 && mounted && _scroll.hasClients;
      attempt++
    ) {
      final target = _messageAnchors[id]?.currentContext;
      if (target != null) {
        await Scrollable.ensureVisible(
          target,
          alignment: 0.25,
          duration: const Duration(milliseconds: 220),
        );
        return;
      }
      final nearest = history.indexWhere(
        (message) => _messageAnchors[message.id]?.currentContext != null,
      );
      if (nearest < 0) break;
      final position = _scroll.position;
      final next =
          (position.pixels +
                  position.viewportDimension * 0.8 * (nearest > index ? -1 : 1))
              .clamp(0.0, position.maxScrollExtent);
      if (next == position.pixels) break;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted) _say('The original message is farther up in this chat.');
  }

  Future<void> _attach() async {
    final room = maxPickedAttachments - _staged.length;
    if (room <= 0 || _sending) return;
    final PickedFiles picked;
    try {
      picked = await pickChatAttachments(context, limit: room);
    } on Exception {
      _say('Could not open your files. Please try again.');
      return;
    }
    if (!mounted) return;
    final tooBig = picked.tooBigMessage;
    if (tooBig != null) _say(tooBig);
    if (picked.files.isNotEmpty) {
      setState(() => _staged.addAll(picked.files.take(room)));
    }
  }

  Future<void> _emoji(BuildContext anchor) async {
    final emoji = await showEmojiPicker(anchor);
    if (emoji == null) return;
    final value = _text.value;
    final start = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid ? value.selection.end : start;
    _text.value = TextEditingValue(
      text: value.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    _focus.requestFocus();
  }

  /// The accepted offer is still to be paid. Offers accepted before orders
  /// were made automatically have no order yet.
  bool _awaitsPayment(ChatOffer offer) {
    final orders = widget.orders;
    return offer.status == OfferStatus.accepted &&
        orders != null &&
        (orders[offer.id]?.awaitsPayment ?? true);
  }

  Future<void> _pay(ChatOffer offer) async {
    final order = widget.orders?[offer.id];
    setState(() => _answering.add(offer.id));
    try {
      if (order == null) await widget.repository.ensureOfferOrder(offer);
      if (!mounted) return;
      await showOrderPayment(
        context,
        orderId: offer.id,
        repository: widget.repository,
        initial: order,
      );
    } on Exception {
      _say('Could not open the payment. Please try again.');
    } finally {
      if (mounted) setState(() => _answering.remove(offer.id));
    }
  }

  Future<void> _answer(ChatOffer offer, {required bool accept}) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(accept ? 'Accept this offer?' : 'Decline this offer?'),
        content: Text(
          accept
              ? '${offer.serviceTitle} for ${offer.priceLabel}, '
                    '${offer.deliveryLabel.toLowerCase()}. The ClicksOne Team '
                    'starts once your payment is confirmed.'
              : 'The ClicksOne Team will see that you declined '
                    '${offer.serviceTitle}. You can still chat with them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            key: const ValueKey('offer-answer-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(accept ? 'Accept offer' : 'Decline offer'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    setState(() => _answering.add(offer.id));
    try {
      await widget.repository.answerOffer(offer, accept: accept);
      _say(
        accept
            ? 'Offer accepted. Your order is waiting for payment.'
            : 'Offer declined.',
      );
    } on Exception {
      _say('Could not send your answer. Please try again.');
    } finally {
      if (mounted) setState(() => _answering.remove(offer.id));
    }
  }

  Future<void> _react(String chatId, String messageId, String? emoji) async {
    try {
      await widget.repository.react(chatId, messageId, emoji);
    } on Exception {
      _say('Could not add the reaction. Please try again.');
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Stays at the newest message while photos load and take their space,
  /// unless the reader has scrolled up.
  bool _pinned = true;

  bool _onScroll(ScrollNotification scroll) {
    if (scroll is UserScrollNotification &&
        scroll.direction == ScrollDirection.forward) {
      _pinned = false;
    } else if (scroll.metrics.extentAfter < 40) {
      _pinned = true;
    }
    return false;
  }

  bool _onGrow(ScrollMetricsNotification change) {
    if (_pinned && change.metrics.extentAfter > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pinned && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
    return false;
  }

  void _toBottom() {
    _pinned = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    final stream = _messagesFor(chat);
    return Panel(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: widget.height ?? double.infinity,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 14),
              child: Row(
                children: [
                  const TeamAvatar(size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Inbox · ClicksOne Team',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          chat?.teamTyping == true
                              ? 'Typing...'
                              : 'We usually reply within a few hours',
                          style: TextStyle(
                            color: chat?.teamTyping == true
                                ? ClicksoneColors.purple
                                : ClicksoneColors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.chats.length > 1)
                    PopupMenuButton<String>(
                      key: const ValueKey('chat-switcher'),
                      tooltip: 'Your chats',
                      position: PopupMenuPosition.under,
                      onSelected: widget.onSelect,
                      itemBuilder: (context) => [
                        for (final c in widget.chats)
                          PopupMenuItem(
                            value: c.id,
                            child: Row(
                              children: [
                                Expanded(child: Text(c.title)),
                                if (c.unreadForUser > 0)
                                  Badge(label: Text('${c.unreadForUser}')),
                                if (c.id == chat?.id)
                                  const Icon(Icons.check, size: 18),
                              ],
                            ),
                          ),
                      ],
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 260),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFDCD3F2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                chat?.title ?? 'ClicksOne Team',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const Icon(Icons.expand_more, size: 18),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEDE8F8)),
            Expanded(
              child: ColoredBox(
                color: const Color(0xFFFAF8FF),
                child: stream == null
                    ? const _Hello()
                    : StreamBuilder<List<ClientMessage>>(
                        stream: stream,
                        builder: (context, snapshot) {
                          final messages = snapshot.data;
                          if (messages == null) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (messages.length != _lastMessageCount) {
                            _lastMessageCount = messages.length;
                            if (_pinned) _toBottom();
                          }
                          return _messageList(chat!, messages);
                        },
                      ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEDE8F8)),
            _composer(),
          ],
        ),
      ),
    );
  }

  Widget _messageList(ClientChat chat, List<ClientMessage> messages) {
    final byId = {for (final message in messages) message.id: message};
    final arrived = messages
        .map((message) => message.attachment?.id)
        .whereType<String>()
        .toSet();
    final uploading = _uploading
        .where((file) => !arrived.contains(_uploads[file]?.id))
        .toList();
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onGrow,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.all(20),
          itemCount:
              messages.length + uploading.length + (chat.teamTyping ? 1 : 0),
          itemBuilder: (context, i) {
            if (i >= messages.length &&
                i < messages.length + uploading.length) {
              final file = uploading[i - messages.length];
              return _Bubble(
                text: '',
                mine: true,
                time: 'Sending',
                attachment: MessageAttachment(
                  id: 'local-${file.hashCode}',
                  name: file.name,
                  mime: file.mime,
                  size: file.bytes.length,
                  parts: 1,
                  isImage: file.isImage,
                ),
                load: () async => file.bytes,
                pending: true,
                progress: _uploadOf(file).progress,
              );
            }
            if (i == messages.length + uploading.length) {
              return const _Bubble(
                text: 'Typing...',
                mine: false,
                time: '',
                faded: true,
              );
            }
            final message = messages[i];
            final offerId = message.offerId;
            if (offerId != null) {
              final offer = widget.offers[offerId];
              return Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "ClicksOne Team · Here's your custom offer",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ClicksoneColors.mutedText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (offer == null)
                        _Bubble(
                          text: message.text,
                          mine: false,
                          time: timeAgo(message.at),
                        )
                      else
                        OfferCard(
                          offer: offer,
                          maxWidth: 420,
                          pendingLabel: 'Waiting for your answer',
                          busy: _answering.contains(offer.id),
                          doneActions: [
                            if (_awaitsPayment(offer))
                              FilledButton(
                                key: ValueKey('pay-${offer.id}'),
                                onPressed: () => _pay(offer),
                                child: Text('Pay ${offer.priceLabel}'),
                              ),
                            if (widget.orders?[offer.id] case final order?
                                when order.canReview)
                              FilledButton(
                                key: ValueKey('review-${offer.id}'),
                                onPressed: () => showOrderReview(
                                  context,
                                  order: order,
                                  repository: widget.repository,
                                ),
                                child: const Text('Review delivery'),
                              ),
                            if (offer.status == OfferStatus.accepted)
                              TextButton.icon(
                                key: ValueKey('view-order-${offer.id}'),
                                onPressed: () => showOfferOrder(
                                  context,
                                  offer,
                                  order: widget.orders?[offer.id],
                                ),
                                icon: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 18,
                                ),
                                label: const Text('View order'),
                              ),
                          ],
                          actions: [
                            OutlinedButton(
                              key: ValueKey('decline-${offer.id}'),
                              onPressed: () => _answer(offer, accept: false),
                              child: const Text('Decline'),
                            ),
                            FilledButton(
                              key: ValueKey('accept-${offer.id}'),
                              onPressed: () => _answer(offer, accept: true),
                              child: const Text('Accept offer'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 4),
                      Text(
                        timeAgo(message.at),
                        style: const TextStyle(
                          fontSize: 10,
                          color: ClicksoneColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            final attachment = message.deleted ? null : message.attachment;
            final original = byId[message.replyTo];
            final bubble = _Bubble(
              key: ValueKey('message-${message.id}'),
              text: message.visibleText,
              mine: !message.fromTeam,
              time:
                  '${timeAgo(message.at)}${message.edited && !message.deleted ? " · Edited" : ""}',
              faded: message.deleted,
              reactions: message.deleted ? const {} : message.reactions,
              myId: widget.repository.userId,
              onReact: message.deleted
                  ? null
                  : (emoji) => _react(chat.id, message.id, emoji),
              actions: _textActions(chat, message),
              quote: message.deleted || message.replyTo == null
                  ? null
                  : _Quote(
                      message: original,
                      mine: !message.fromTeam,
                      onOpen: original == null
                          ? null
                          : () => _jumpToOriginal(messages, original.id),
                    ),
              attachment: attachment,
              load: attachment == null
                  ? null
                  : () =>
                        widget.repository.attachmentBytes(chat.id, attachment),
            );
            return widget.repository.textActionsEnabled
                ? KeyedSubtree(
                    key: _messageAnchors.putIfAbsent(message.id, GlobalKey.new),
                    child: bubble,
                  )
                : bubble;
          },
        ),
      ),
    );
  }

  Widget _composer() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_reply case (_, final quoted)) ...[
          Row(
            children: [
              Expanded(child: _Quote(message: quoted)),
              IconButton(
                tooltip: 'Cancel reply',
                onPressed: () => setState(() => _reply = null),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        if (_staged.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: AttachmentTray(
              files: _staged,
              onRemove: (i) => setState(() => _staged.removeAt(i)),
              onAdd: _staged.length < maxPickedAttachments && !_sending
                  ? _attach
                  : null,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            IconButton(
              key: const ValueKey('inbox-attach'),
              tooltip: 'Attach photos or files',
              onPressed: _sending ? null : _attach,
              icon: const Icon(
                Icons.attach_file,
                color: ClicksoneColors.purple,
              ),
            ),
            Builder(
              builder: (anchor) => IconButton(
                key: const ValueKey('inbox-emoji'),
                tooltip: 'Emoji',
                onPressed: () => _emoji(anchor),
                icon: const Icon(
                  Icons.emoji_emotions_outlined,
                  color: ClicksoneColors.purple,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                key: const ValueKey('inbox-field'),
                controller: _text,
                focusNode: _focus,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onChanged: (text) {
                  final chat = _chat;
                  if (chat != null && text.trim().isNotEmpty) {
                    unawaited(widget.repository.typing(chat.id));
                  }
                },
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: _staged.isEmpty
                      ? 'Write to the ClicksOne Team…'
                      : 'Add a message or click Send',
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filled(
              key: const ValueKey('inbox-send'),
              tooltip: 'Send',
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ],
    ),
  );
}

/// No chat yet: a friendly start.
class _Hello extends StatelessWidget {
  const _Hello();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TeamAvatar(size: 64),
          SizedBox(height: 14),
          Text(
            'Say hello to the ClicksOne Team',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 6),
          Text(
            'Tell us about your project, share files or ask about any '
            'service. We reply right here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ClicksoneColors.mutedText),
          ),
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.mine,
    required this.time,
    this.faded = false,
    this.attachment,
    this.load,
    this.pending = false,
    this.progress,
    this.reactions = const {},
    this.myId,
    this.onReact,
    this.actions = const [],
    this.quote,
    super.key,
  });

  final String text;

  /// Sent by the client (on the right).
  final bool mine;
  final String time;
  final bool faded;
  final MessageAttachment? attachment;
  final AttachmentLoader? load;
  final bool pending;
  final ValueListenable<double>? progress;
  final Map<String, String> reactions;
  final String? myId;
  final ValueChanged<String?>? onReact;
  final List<ReactionMenuAction> actions;
  final Widget? quote;

  void _openMenu(BuildContext anchor) {
    final react = onReact;
    if (react == null) return;
    final file = attachment;
    final loader = load;
    showReactionMenu(
      anchor,
      current: reactions[myId],
      onPick: react,
      actions: [
        ...actions,
        if (file != null && loader != null)
          ...attachmentMenuActions(anchor, file, loader),
      ],
    );
  }

  Widget? _file(VoidCallback? onLongPress) {
    final file = attachment;
    final loader = load;
    if (file == null) return null;
    if (loader == null) {
      return Text(
        file.fallbackText,
        style: TextStyle(color: mine ? Colors.white : ClicksoneColors.text),
      );
    }
    return file.isImage
        ? ChatPhoto(
            attachment: file,
            load: loader,
            pending: pending,
            progress: progress,
            onLongPress: onLongPress,
          )
        : ChatFileCard(
            attachment: file,
            load: loader,
            mine: mine,
            pending: pending,
            progress: progress,
            onLongPress: onLongPress,
          );
  }

  /// A photo stands on its own: no bubble color, frame or padding.
  bool get _isPhoto =>
      attachment != null && attachment!.isImage && load != null;

  Widget _photoMessage(BuildContext anchor) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: chatPhotoMaxWidth),
    child: Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        ?_file(onReact == null ? null : () => _openMenu(anchor)),
        if (text.isNotEmpty) ...[const SizedBox(height: 4), _box(anchor)],
        if (time.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Text(
              mine ? time : 'ClicksOne Team · $time',
              style: const TextStyle(
                fontSize: 11,
                color: ClicksoneColors.mutedText,
              ),
            ),
          ),
      ],
    ),
  );

  /// The colored bubble around text and files.
  Widget _box(BuildContext anchor) => Container(
    constraints: const BoxConstraints(maxWidth: 480),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
    decoration: BoxDecoration(
      color: mine ? ClicksoneColors.purple : Colors.white,
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(16),
        topRight: const Radius.circular(16),
        bottomLeft: Radius.circular(mine ? 16 : 4),
        bottomRight: Radius.circular(mine ? 4 : 16),
      ),
      border: mine ? null : Border.all(color: const Color(0xFFEDE8F8)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (quote case final quote?) ...[quote, const SizedBox(height: 7)],
        if (!_isPhoto) ...[
          ?_file(onReact == null ? null : () => _openMenu(anchor)),
          if (attachment != null && text.isNotEmpty) const SizedBox(height: 6),
        ],
        if (text.isNotEmpty || attachment == null)
          Text(
            text,
            style: TextStyle(
              color: mine
                  ? Colors.white
                  : (faded ? ClicksoneColors.mutedText : ClicksoneColors.text),
              fontStyle: faded ? FontStyle.italic : null,
            ),
          ),
        if (time.isNotEmpty && !_isPhoto)
          Text(
            mine ? time : 'ClicksOne Team · $time',
            style: TextStyle(
              fontSize: 10,
              color: mine
                  ? Colors.white.withValues(alpha: 0.7)
                  : ClicksoneColors.mutedText,
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bubble = Builder(
      builder: (anchor) => GestureDetector(
        onLongPress: onReact == null ? null : () => _openMenu(anchor),
        child: _isPhoto ? _photoMessage(anchor) : _box(anchor),
      ),
    );
    final reactButton = onReact == null
        ? null
        : Builder(
            builder: (anchor) => IconButton(
              tooltip: actions.isNotEmpty || attachment != null
                  ? 'Message actions'
                  : 'React',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: ClicksoneColors.mutedText,
              onPressed: () => _openMenu(anchor),
              icon: Icon(
                actions.isNotEmpty || attachment != null
                    ? Icons.more_horiz
                    : Icons.add_reaction_outlined,
              ),
            ),
          );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            _MessageActionRow(
              mine: mine,
              onHoverOnly: actions.isNotEmpty || attachment != null,
              bubble: bubble,
              button: reactButton,
            ),
            if (reactions.isNotEmpty)
              Transform.translate(
                offset: const Offset(0, -4),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: mine ? 0 : 10,
                    right: mine ? 10 : 0,
                  ),
                  child: Builder(
                    builder: (anchor) => ReactionChips(
                      reactions: reactions,
                      myId: myId,
                      onTap: onReact == null ? null : () => _openMenu(anchor),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageActionRow extends StatefulWidget {
  const _MessageActionRow({
    required this.mine,
    required this.onHoverOnly,
    required this.bubble,
    required this.button,
  });

  final bool mine;
  final bool onHoverOnly;
  final Widget bubble;
  final Widget? button;

  @override
  State<_MessageActionRow> createState() => _MessageActionRowState();
}

class _MessageActionRowState extends State<_MessageActionRow> {
  bool _hovering = false;
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final button = widget.button;
    final show =
        !widget.onHoverOnly ||
        MediaQuery.sizeOf(context).width < 900 ||
        _hovering ||
        _hasFocus;
    final action = button == null
        ? null
        : AnimatedOpacity(
            opacity: show ? 1 : 0,
            duration: const Duration(milliseconds: 120),
            alwaysIncludeSemantics: true,
            child: button,
          );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: Focus(
        canRequestFocus: false,
        onFocusChange: (value) => setState(() => _hasFocus = value),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.mine) ?action,
            Flexible(child: widget.bubble),
            if (!widget.mine) ?action,
          ],
        ),
      ),
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote({required this.message, this.mine = false, this.onOpen});
  final ClientMessage? message;
  final bool mine;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final record = message;
    final color = mine ? Colors.white : ClicksoneColors.text;
    return Material(
      color: mine
          ? Colors.white.withValues(alpha: 0.15)
          : const Color(0xFFF0EAFD),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                record == null
                    ? 'Reply'
                    : record.fromTeam
                    ? teamName
                    : 'You',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              Text(
                record?.quoteText ?? 'Original message unavailable',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditTextDialog extends StatefulWidget {
  const _EditTextDialog({required this.text});
  final String text;

  @override
  State<_EditTextDialog> createState() => _EditTextDialogState();
}

class _EditTextDialogState extends State<_EditTextDialog> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit message'),
    content: TextField(
      key: const ValueKey('edit-text-field'),
      controller: _controller,
      autofocus: true,
      minLines: 2,
      maxLines: 5,
      maxLength: 2000,
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _controller.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _controller.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}
