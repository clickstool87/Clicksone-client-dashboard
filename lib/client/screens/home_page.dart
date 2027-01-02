import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/profile/data/profile_card_controller.dart';
import '../../features/profile/screens/business_card_dialog.dart';
import '../data/client_models.dart';
import '../data/client_repository.dart';
import '../data/notice_dismissals.dart';
import 'chime_button.dart';
import 'client_widgets.dart';
import 'header.dart';
import 'inbox_section.dart';
import 'open_link.dart';
import 'order_review_dialog.dart';
import 'orders_section.dart';
import 'payment_dialog.dart';
import 'side_panel.dart';

/// The client dashboard: header, My orders and the inbox on the left, the
/// client's numbers and help on the right.
class HomePage extends StatefulWidget {
  const HomePage({
    required this.user,
    required this.repository,
    required this.onLogOut,
    this.onToggleTheme,
    super.key,
  });

  final ClientUser user;
  final ClientRepository repository;
  final Future<void> Function() onLogOut;
  final VoidCallback? onToggleTheme;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<ServiceOrder> _orders = const [];
  List<ClientChat> _chats = const [];
  List<ChatOffer> _offers = const [];
  List<ClientNotice> _notices = const [];
  late final AutomaticChime _chime;
  final _opening = <String>{};
  final _dismissals = const NoticeDismissals();
  DateTime? _noticesClearedThrough;

  List<ClientNotice> get _visibleNotices {
    final cutoff = _noticesClearedThrough;
    return _notices
        .where(
          (n) =>
              !n.read &&
              !_opening.contains(n.id) &&
              (cutoff == null || n.at.isAfter(cutoff)),
        )
        .toList();
  }

  List<ClientService> _services = fallbackServices;
  bool _ordersLoaded = false;
  bool _ordersFailed = false;
  late final ProfileCardController _card;
  String? _chat;
  final _draft = ValueNotifier<String?>(null);
  final _inboxKey = GlobalKey();
  final _subscriptions = <StreamSubscription<Object?>>[];
  late final Timer _typingClock;
  bool _typingShown = false;

  @override
  void initState() {
    super.initState();
    _chime = AutomaticChime();
    final repository = widget.repository;
    _card = ProfileCardController(repository);
    try {
      _noticesClearedThrough = _dismissals.read(repository.userId);
    } on Object {
      // A browser that disables storage can still show the notification inbox.
    }
    void quiet(Object _) {}
    // Nothing arrives when someone stops typing: hide "Typing..." in time.
    _typingClock = Timer.periodic(const Duration(seconds: 1), (_) {
      final typing = _chats.any((chat) => chat.teamTyping);
      if (_typingShown && !typing) setState(() {});
      _typingShown = typing;
    });
    _subscriptions
      ..add(
        repository.orders().listen(
          (orders) => setState(() {
            _orders = orders;
            _ordersLoaded = true;
            _ordersFailed = false;
          }),
          onError: (Object _) => setState(() {
            // Orders already on screen stay, and so do their points.
            _ordersFailed = !_ordersLoaded;
            _ordersLoaded = true;
          }),
        ),
      )
      ..add(
        repository.chats().listen(
          (chats) => setState(() {
            _chats = chats;
            _typingShown = chats.any((chat) => chat.teamTyping);
          }),
          onError: quiet,
        ),
      )
      ..add(
        repository.offers().listen(
          (offers) => setState(() => _offers = offers),
          onError: quiet,
        ),
      )
      ..add(
        repository.notices().listen(
          (notices) => setState(() {
            // Keep the newest entry per document when batches overlap.
            final ids = <String>{};
            _notices = notices.where((n) => ids.add(n.id)).toList();
            _chime.update(_notices);
          }),
          onError: quiet,
        ),
      )
      ..add(
        repository.services().listen(
          (services) => setState(() {
            if (services.isNotEmpty) _services = services;
          }),
          onError: quiet,
        ),
      );
  }

  @override
  void dispose() {
    _chime.dispose();
    _card.dispose();
    _typingClock.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _draft.dispose();
    super.dispose();
  }

  void _openInbox({String? chat, String? draft}) {
    if (chat != null && chat.isNotEmpty) setState(() => _chat = chat);
    if (draft != null) _draft.value = draft;
    final target = _inboxKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        alignment: 0.1,
      );
    }
  }

  Future<void> _clearNotices() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear notifications'),
        content: const Text(
          'Are you sure you want to clear all notifications?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final notices = _visibleNotices;
    if (notices.isEmpty) return;
    // The repository streams newest first. A cutoff also hides records
    // beyond the fetch limit, while notifications arriving later stay visible.
    final cutoff = notices
        .map((notice) => notice.at)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    try {
      _dismissals.clearThrough(widget.repository.userId, cutoff);
      final saved = _dismissals.read(widget.repository.userId);
      setState(() => _noticesClearedThrough = saved);
    } on Object {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not clear notifications on this browser.'),
        ),
      );
    }
  }

  Future<void> _saveRead(ClientNotice notice) async {
    try {
      await widget.repository.markNoticeRead(notice);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not mark notification as read. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _opening.remove(notice.id));
    }
  }

  Future<void> _openNotice(ClientNotice notice) async {
    if (!_visibleNotices.any((n) => n.id == notice.id)) return;
    setState(() => _opening.add(notice.id));
    unawaited(_saveRead(notice));
    // Payment milestones always resolve the current user's live order,
    // even if a reminder is stale or the initial list hasn't arrived yet.
    final title = notice.title.trim().toLowerCase();
    if (notice.orderId.isNotEmpty &&
        (title.contains('payment') ||
            title.contains('refund') ||
            title == 'final warning' ||
            title == 'order expired' ||
            title == 'order cancelled' ||
            notice.type.startsWith('payment') ||
            notice.type.startsWith('refund'))) {
      await showOrderPayment(
        context,
        orderId: notice.orderId,
        repository: widget.repository,
        offer: _offers.where((o) => o.id == notice.orderId).firstOrNull,
      );
      return;
    }
    if (notice.conversationId.isNotEmpty) {
      _openInbox(chat: notice.conversationId);
    }
    // Deliveries still open the existing review flow.
    final order = _orders.where((o) => o.id == notice.orderId).firstOrNull;
    if (order == null) return;
    if (order.canReview && notice.title == 'Order delivered') {
      await _review(order);
    }
  }

  Future<void> _review(ServiceOrder order) =>
      showOrderReview(context, order: order, repository: widget.repository);

  Future<void> _pay(ServiceOrder order) => showOrderPayment(
    context,
    orderId: order.id,
    repository: widget.repository,
    initial: order,
    offer: _offers.where((o) => o.id == order.offerId).firstOrNull,
  );

  void _askAboutOrder(ServiceOrder order) {
    final chat = _chats
        .where((c) => c.id == order.conversationId || c.orderId == order.id)
        .firstOrNull;
    _openInbox(
      chat: chat?.id,
      draft:
          'Hi! A question about my ${order.serviceTitle} order '
          '(${order.number}): ',
    );
  }

  Future<void> _showService(ClientService service) async {
    final ask = await showDialog<bool>(
      context: context,
      builder: (_) => _ServiceDialog(service: service),
    );
    if (ask == true) {
      _openInbox(draft: "Hi! I'd like to know more about ${service.title}. ");
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1100;
    final offers = {for (final offer in _offers) offer.id: offer};
    final orders = OrdersSection(
      orders: _orders,
      loaded: _ordersLoaded,
      onAsk: _askAboutOrder,
      onPay: _pay,
      onReview: _review,
    );
    Widget inbox({double? height}) => KeyedSubtree(
      key: _inboxKey,
      child: InboxSection(
        height: height,
        chats: _chats,
        selected: _chat,
        offers: offers,
        orders: _ordersLoaded
            ? {for (final order in _orders) order.id: order}
            : null,
        repository: widget.repository,
        onSelect: (id) => setState(() => _chat = id),
        draft: _draft,
      ),
    );
    final side = SidePanel(
      user: widget.user,
      orders: _orders,
      card: _card,
      ordersLoaded: _ordersLoaded,
      ordersFailed: _ordersFailed,
    );
    return Scaffold(
      body: Column(
        children: [
          ListenableBuilder(
            listenable: _card,
            builder: (context, _) => ClientHeader(
              user: widget.user,
              photo: _card.photo,
              onBusinessCard: _card.ready
                  ? () => showBusinessCard(
                      context,
                      controller: _card,
                      user: widget.user,
                    )
                  : null,
              services: _services,
              notices: _visibleNotices,
              onClearNotices: _clearNotices,
              onService: _showService,
              onLink: (link) => openLink(link.url),
              onNotice: _openNotice,
              onLogOut: widget.onLogOut,
              onToggleTheme: widget.onToggleTheme,
            ),
          ),
          Expanded(
            child: wide
                // One page: no scrolling. Orders fold into one line and the
                // inbox takes the rest of the height.
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  orders,
                                  const SizedBox(height: 14),
                                  Expanded(child: inbox()),
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),
                            SizedBox(
                              width: width >= 1280 ? 316 : 296,
                              child: SingleChildScrollView(child: side),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.symmetric(
                      horizontal: width >= 700 ? 28 : 12,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        orders,
                        const SizedBox(height: 16),
                        inbox(height: 560),
                        const SizedBox(height: 16),
                        side,
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ServiceDialog extends StatelessWidget {
  const _ServiceDialog({required this.service});

  final ClientService service;

  @override
  Widget build(BuildContext context) => Dialog(
    key: ValueKey('service-dialog-${service.id}'),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ServiceThumb(
              serviceId: service.id,
              label: service.title,
              size: 120,
            ),
            const SizedBox(height: 16),
            Text(
              service.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            if (service.specialistName.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Your specialist: ${service.specialistName}',
                style: TextStyle(color: context.colors.mutedText),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Tell the ClicksOne Team what you need. They will reply in your '
              'inbox and can send you a custom offer.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('service-ask'),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Ask about it'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
