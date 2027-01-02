import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../features/profile/widgets/profile_avatar.dart';
import '../data/client_models.dart';
import 'client_widgets.dart';

/// The bar at the top: the ClicksOne logo on the left, Dashboard, Services and
/// Growth & Marketing menus, and the bell and the client on the right.
class ClientHeader extends StatelessWidget {
  const ClientHeader({
    required this.user,
    required this.services,
    required this.notices,
    required this.onService,
    required this.onLink,
    required this.onNotice,
    required this.onClearNotices,
    required this.onLogOut,
    this.onToggleTheme,
    this.photo,
    this.onBusinessCard,
    super.key,
  });

  final ClientUser user;

  /// The profile picture, when the client has one.
  final Uint8List? photo;

  /// Opens the client's business card; null until it has loaded.
  final VoidCallback? onBusinessCard;
  final List<ClientService> services;
  final List<ClientNotice> notices;
  final ValueChanged<ClientService> onService;
  final ValueChanged<CompanyLink> onLink;
  final ValueChanged<ClientNotice> onNotice;
  final VoidCallback onClearNotices;
  final VoidCallback onLogOut;
  final VoidCallback? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 1190;
    final narrow = width < 410;
    final logoWidth = width < 350 ? 112.0 : 141.0;
    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(
        horizontal: narrow
            ? 4
            : compact
            ? 12
            : 28,
      ),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(bottom: BorderSide(color: context.colors.border)),
      ),
      child: Row(
        children: [
          // The official logo, at the size the website's own bar shows it.
          Image.asset(
            'assets/brand/clicksone-wordmark.png',
            key: const ValueKey('header-logo'),
            width: logoWidth,
            height: 36,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'ClicksOne',
            errorBuilder: (_, _, _) => SizedBox(width: logoWidth),
          ),
          SizedBox(
            width: narrow
                ? 0
                : compact
                ? 8
                : 36,
          ),
          Expanded(
            child: compact
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: _CompactMenu(
                      services: services,
                      onService: onService,
                      onLink: onLink,
                    ),
                  )
                : Row(
                    children: [
                      const _NavLabel('Dashboard', selected: true),
                      const SizedBox(width: 26),
                      _HoverMenu(
                        key: const ValueKey('nav-services'),
                        label: 'Services',
                        items: [
                          for (final service in services)
                            _MenuEntry(
                              key: ValueKey('menu-service-${service.id}'),
                              leading: ServiceThumb(
                                serviceId: service.id,
                                label: service.title,
                                size: 28,
                              ),
                              title: service.title,
                              subtitle: service.specialistName.isEmpty
                                  ? null
                                  : 'Specialist: ${service.specialistName}',
                              onTap: () => onService(service),
                            ),
                        ],
                      ),
                      const SizedBox(width: 26),
                      _HoverMenu(
                        key: const ValueKey('nav-growth'),
                        label: 'Growth & Marketing',
                        items: [
                          for (final link in companyLinks)
                            _MenuEntry(
                              leading: _CompanyIcon(link.label),
                              title: link.label,
                              subtitle: link.description,
                              onTap: () => onLink(link),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
          if (onToggleTheme case final toggle?)
            SizedBox(
              width: narrow ? 40 : 48,
              child: IconButton(
                key: const ValueKey('client-theme-toggle'),
                tooltip: context.colors.isDark
                    ? 'Switch to light mode'
                    : 'Switch to dark mode',
                onPressed: toggle,
                style: IconButton.styleFrom(
                  backgroundColor: context.colors.primarySoft,
                  foregroundColor: context.colors.isDark
                      ? const Color(0xFFFFD680)
                      : context.colors.accentText,
                  fixedSize: const Size.square(40),
                  padding: EdgeInsets.zero,
                ),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: context.colors.isDark
                      ? const Icon(
                          Icons.wb_sunny_rounded,
                          key: ValueKey('sun'),
                          size: 20,
                        )
                      : const Icon(
                          Icons.dark_mode_outlined,
                          key: ValueKey('moon'),
                          size: 20,
                        ),
                ),
              ),
            ),
          SizedBox(
            width: narrow ? 40 : 48,
            child: _Bell(
              notices: notices,
              onOpen: onNotice,
              onClear: onClearNotices,
            ),
          ),
          SizedBox(width: narrow ? 0 : 8),
          PopupMenuButton<String>(
            key: const ValueKey('client-menu'),
            tooltip: user.email,
            position: PopupMenuPosition.under,
            onSelected: (value) {
              if (value == 'logout') onLogOut();
              if (value == 'card') onBusinessCard?.call();
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.colors.text,
                      ),
                    ),
                    Text(
                      user.email,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              if (onBusinessCard != null)
                const PopupMenuItem<String>(
                  key: ValueKey('client-business-card'),
                  value: 'card',
                  child: Row(
                    children: [
                      Icon(AppIcons.businessCard, size: 18),
                      SizedBox(width: 10),
                      Text('Business card'),
                    ],
                  ),
                ),
              const PopupMenuItem<String>(
                key: ValueKey('client-log-out'),
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 18),
                    SizedBox(width: 10),
                    Text('Log out'),
                  ],
                ),
              ),
            ],
            child: Row(
              children: [
                if (photo == null)
                  InitialsAvatar(user.initials, size: 38)
                else
                  ProfileAvatar(name: user.name, photo: photo, size: 38),
                if (!compact) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 115),
                    child: Text(
                      user.firstName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavLabel extends StatelessWidget {
  const _NavLabel(this.text, {this.selected = false});

  final String text;
  final bool selected;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: selected ? context.colors.text : context.colors.mutedText,
          ),
        ),
      ),
      if (selected)
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 2,
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: brandGradient),
          ),
        ),
    ],
  );
}

class _MenuEntry {
  const _MenuEntry({
    required this.leading,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.key,
  });

  final Key? key;
  final Widget leading;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
}

/// A menu that opens when the mouse is over its label (or on a click) and
/// closes a moment after the mouse leaves both the label and the menu.
class _HoverMenu extends StatefulWidget {
  const _HoverMenu({required this.label, required this.items, super.key});

  final String label;
  final List<_MenuEntry> items;

  @override
  State<_HoverMenu> createState() => _HoverMenuState();
}

class _HoverMenuState extends State<_HoverMenu> {
  final _controller = MenuController();
  Timer? _close;

  void _enter() {
    _close?.cancel();
    if (!_controller.isOpen) _controller.open();
    setState(() {});
  }

  void _leave() {
    _close?.cancel();
    _close = Timer(const Duration(milliseconds: 220), () {
      if (mounted && _controller.isOpen) {
        _controller.close();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: _controller,
    alignmentOffset: const Offset(-12, 10),
    style: MenuStyle(
      backgroundColor: WidgetStatePropertyAll(context.colors.surface),
      elevation: WidgetStatePropertyAll(8),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 8)),
    ),
    menuChildren: [
      MouseRegion(
        onEnter: (_) => _enter(),
        onExit: (_) => _leave(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 520),
          child: SingleChildScrollView(
            primary: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in widget.items)
                  SizedBox(
                    width: 330,
                    child: MenuItemButton(
                      key: item.key,
                      onPressed: item.onTap,
                      leadingIcon: item.leading,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (item.subtitle != null)
                              Text(
                                item.subtitle!,
                                style: TextStyle(
                                  color: context.colors.mutedText,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
    builder: (context, controller, _) => MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _enter(),
      onExit: (_) => _leave(),
      child: GestureDetector(
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        child: Row(
          children: [
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: controller.isOpen
                    ? context.colors.accentText
                    : context.colors.text,
              ),
            ),
            Icon(
              controller.isOpen ? Icons.expand_less : Icons.expand_more,
              size: 20,
              color: controller.isOpen
                  ? context.colors.accentText
                  : context.colors.text,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Small screens: one Menu button with both lists.
class _CompactMenu extends StatelessWidget {
  const _CompactMenu({
    required this.services,
    required this.onService,
    required this.onLink,
  });

  final List<ClientService> services;
  final ValueChanged<ClientService> onService;
  final ValueChanged<CompanyLink> onLink;

  @override
  Widget build(BuildContext context) => PopupMenuButton<Object>(
    tooltip: 'Menu',
    position: PopupMenuPosition.under,
    onSelected: (value) => switch (value) {
      ClientService() => onService(value),
      CompanyLink() => onLink(value),
      _ => null,
    },
    itemBuilder: (context) => [
      const PopupMenuItem<Object>(
        enabled: false,
        child: Text('Services', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      for (final service in services)
        PopupMenuItem<Object>(value: service, child: Text(service.title)),
      const PopupMenuDivider(),
      const PopupMenuItem<Object>(
        enabled: false,
        child: Text(
          'Growth & Marketing',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      for (final link in companyLinks)
        PopupMenuItem<Object>(
          value: link,
          child: Row(
            children: [
              _CompanyIcon(link.label),
              const SizedBox(width: 10),
              Text(link.label),
            ],
          ),
        ),
    ],
    child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.menu)),
  );
}

class _CompanyIcon extends StatelessWidget {
  const _CompanyIcon(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    child: Center(
      child: switch (label) {
        'Instagram' => Icon(
          Icons.camera_alt_outlined,
          size: 19,
          color: context.colors.accentText,
        ),
        'Behance' => Text(
          'Bē',
          style: TextStyle(
            fontSize: 15,
            color: context.colors.accentText,
            fontWeight: FontWeight.w900,
          ),
        ),
        _ => Icon(
          Icons.language_rounded,
          size: 20,
          color: context.colors.accentText,
        ),
      },
    ),
  );
}

class _Bell extends StatefulWidget {
  const _Bell({
    required this.notices,
    required this.onOpen,
    required this.onClear,
  });

  final List<ClientNotice> notices;
  final ValueChanged<ClientNotice> onOpen;
  final VoidCallback onClear;

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> {
  final _controller = MenuController();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final unread = widget.notices.length;
    final width = (size.width - 32).clamp(200.0, 392.0);
    final notices = widget.notices;
    return MenuAnchor(
      controller: _controller,
      alignmentOffset: const Offset(0, 8),
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        backgroundColor: WidgetStatePropertyAll(context.colors.surface),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      ),
      menuChildren: [
        SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Notifications',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton(
                      onPressed: notices.isEmpty
                          ? null
                          : () {
                              _controller.close();
                              widget.onClear();
                            },
                      child: const Text('Clear All'),
                    ),
                  ],
                ),
              ),
              Divider(height: 1),
              if (notices.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Column(
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        color: context.colors.accentText,
                        size: 28,
                      ),
                      SizedBox(height: 10),
                      Text(
                        "You're all caught up!",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: (size.height - 170).clamp(90.0, 372.0),
                  ),
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final notice in notices)
                          SizedBox(
                            width: width,
                            child: MenuItemButton(
                              style: MenuItemButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                              ),
                              key: ValueKey('notice-${notice.id}'),
                              onPressed: () => widget.onOpen(notice),
                              child: _NoticeRow(notice: notice),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => IconButton(
        key: const ValueKey('client-bell'),
        tooltip: 'Notifications',
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: Badge(
          key: const ValueKey('notice-badge'),
          backgroundColor: const Color(0xFFD42750),
          textColor: Colors.white,
          isLabelVisible: unread > 0,
          label: Text(unread > 99 ? '99+' : '$unread'),
          child: const Icon(Icons.notifications_none_rounded, size: 26),
        ),
      ),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.notice});
  final ClientNotice notice;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final description = '${notice.type} ${notice.title}'.toLowerCase();
    final (category, icon) = switch (description) {
      _
          when description.contains('payment') ||
              description.contains('refund') =>
        ('Payment', Icons.payments_outlined),
      _ when description.contains('revision') => (
        'Revision',
        Icons.edit_note_rounded,
      ),
      _ when description.contains('deliver') => (
        'Delivery',
        Icons.inventory_2_outlined,
      ),
      _ when description.contains('offer') => (
        'Custom offer',
        Icons.local_offer_outlined,
      ),
      _ when notice.orderId.isNotEmpty || description.contains('order') => (
        'Order',
        Icons.receipt_long_outlined,
      ),
      _
          when notice.conversationId.isNotEmpty ||
              description.contains('message') =>
        ('Message', Icons.chat_bubble_outline_rounded),
      _ => ('Update', Icons.notifications_none_rounded),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: colors.accentText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.accentText,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      timeAgo(notice.at),
                      style: TextStyle(color: colors.mutedText, fontSize: 11),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.circle, size: 7, color: colors.accentText),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  notice.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if (notice.body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    notice.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.mutedText, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
