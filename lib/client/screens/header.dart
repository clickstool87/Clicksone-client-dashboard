import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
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
    required this.onLogOut,
    super.key,
  });

  final ClientUser user;
  final List<ClientService> services;
  final List<ClientNotice> notices;
  final ValueChanged<ClientService> onService;
  final ValueChanged<CompanyLink> onLink;
  final ValueChanged<ClientNotice> onNotice;
  final VoidCallback onLogOut;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 900;
    return Container(
      height: 72,
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFEDE8F8))),
      ),
      child: Row(
        children: [
          // The official logo, at the size the website's own bar shows it.
          Image.asset(
            'assets/brand/clicksone-wordmark.png',
            key: const ValueKey('header-logo'),
            width: 141,
            height: 36,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'ClicksOne',
            errorBuilder: (_, _, _) => const SizedBox(width: 141),
          ),
          SizedBox(width: compact ? 8 : 36),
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
                              leading: const Icon(
                                Icons.open_in_new,
                                size: 18,
                                color: ClicksoneColors.purple,
                              ),
                              title: link.label,
                              subtitle: link.description,
                              onTap: () => onLink(link),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
          _Bell(notices: notices, onOpen: onNotice),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            key: const ValueKey('client-menu'),
            tooltip: user.email,
            position: PopupMenuPosition.under,
            onSelected: (value) {
              if (value == 'logout') onLogOut();
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: ClicksoneColors.text,
                      ),
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(
                        color: ClicksoneColors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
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
                InitialsAvatar(user.initials, size: 38),
                if (!compact) ...[
                  const SizedBox(width: 8),
                  Text(
                    user.firstName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: selected ? ClicksoneColors.purple : Colors.transparent,
          width: 2,
        ),
      ),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: selected ? ClicksoneColors.text : ClicksoneColors.mutedText,
      ),
    ),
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
      backgroundColor: const WidgetStatePropertyAll(Colors.white),
      elevation: const WidgetStatePropertyAll(8),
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
                                style: const TextStyle(
                                  color: ClicksoneColors.mutedText,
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
                    ? ClicksoneColors.purple
                    : ClicksoneColors.text,
              ),
            ),
            Icon(
              controller.isOpen ? Icons.expand_less : Icons.expand_more,
              size: 20,
              color: controller.isOpen
                  ? ClicksoneColors.purple
                  : ClicksoneColors.text,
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
        PopupMenuItem<Object>(value: link, child: Text(link.label)),
    ],
    child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.menu)),
  );
}

class _Bell extends StatelessWidget {
  const _Bell({required this.notices, required this.onOpen});

  final List<ClientNotice> notices;
  final ValueChanged<ClientNotice> onOpen;

  @override
  Widget build(BuildContext context) {
    final unread = notices.where((n) => !n.read).length;
    return PopupMenuButton<ClientNotice>(
      key: const ValueKey('client-bell'),
      tooltip: 'Notifications',
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 340, maxWidth: 380),
      onSelected: onOpen,
      itemBuilder: (context) => [
        PopupMenuItem<ClientNotice>(
          enabled: false,
          child: Text(
            notices.isEmpty ? 'No notifications yet' : 'Notifications',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: ClicksoneColors.text,
            ),
          ),
        ),
        for (final notice in notices.take(20))
          PopupMenuItem<ClientNotice>(
            key: ValueKey('notice-${notice.id}'),
            value: notice,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 6, right: 10),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: notice.read
                        ? Colors.transparent
                        : ClicksoneColors.purple,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notice.title,
                        style: TextStyle(
                          fontWeight: notice.read
                              ? FontWeight.w500
                              : FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        notice.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ClicksoneColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        timeAgo(notice.at),
                        style: const TextStyle(
                          color: ClicksoneColors.mutedText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 99 ? '99+' : '$unread'),
          child: const Icon(Icons.notifications_none_rounded, size: 26),
        ),
      ),
    );
  }
}
