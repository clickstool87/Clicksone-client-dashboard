import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/theme/app_colors.dart';
import '../data/client_models.dart';
import 'client_widgets.dart';

/// The right side of the dashboard: a welcome, the client's numbers, a few
/// popular services and help.
class SidePanel extends StatelessWidget {
  const SidePanel({
    required this.user,
    required this.orders,
    required this.chats,
    required this.services,
    required this.onService,
    super.key,
  });

  final ClientUser user;
  final List<ServiceOrder> orders;
  final List<ClientChat> chats;
  final List<ClientService> services;
  final ValueChanged<ClientService> onService;

  static const _popular = [
    'website-design',
    'branding-identity',
    'social-media-design',
  ];

  @override
  Widget build(BuildContext context) {
    final active = orders
        .where(
          (o) =>
              o.status == OrderStatus.awaitingPayment ||
              o.status == OrderStatus.pending ||
              o.status == OrderStatus.inProgress ||
              o.status == OrderStatus.delivered,
        )
        .length;
    final completed = orders
        .where((o) => o.status == OrderStatus.completed)
        .length;
    final spent = orders
        .where((o) => o.status != OrderStatus.cancelled && !o.awaitsPayment)
        .fold<int>(0, (sum, o) => sum + o.price);
    final delivered = orders
        .where((o) => o.status == OrderStatus.delivered)
        .length;
    final emailName = user.email.split('@').first;
    final steps = [
      ('Account created', true),
      ('Name added', user.name.trim().isNotEmpty && user.name != emailName),
      ('First order placed', orders.isNotEmpty),
      ('Said hello to the team', chats.isNotEmpty),
    ];
    final done = steps.where((step) => step.$2).length;
    final popular = [
      for (final id in _popular) ...services.where((s) => s.id == id).take(1),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ProfileGreeting(user: user),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Profile strength',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '$done/${steps.length}',
                          key: const ValueKey('profile-strength'),
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      label: 'Profile strength',
                      value: '$done of ${steps.length} complete',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: ColoredBox(
                          color: context.colors.primarySoft,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: done / steps.length,
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: brandGradient,
                                ),
                                child: SizedBox(height: 7),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final (label, ok) in steps)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              ok
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              size: 15,
                              color: ok
                                  ? context.colors.success
                                  : context.colors.mutedText,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: ok
                                      ? context.colors.text
                                      : context.colors.mutedText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Your projects at a glance',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      key: const ValueKey('stat-active'),
                      label: 'Active orders',
                      icon: Icons.work_outline_rounded,
                      accent: context.colors.accentText,
                      value: '$active',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      key: const ValueKey('stat-spent'),
                      label: 'Invested so far',
                      icon: Icons.storage_rounded,
                      accent: context.colors.isDark
                          ? const Color(0xFFFFA1D7)
                          : const Color(0xFFC0006B),
                      value: '\$$spent',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      key: const ValueKey('stat-completed'),
                      label: 'Completed',
                      icon: Icons.task_alt_rounded,
                      accent: context.colors.success,
                      value: '$completed',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      key: const ValueKey('stat-delivered'),
                      label: 'Ready to review',
                      icon: Icons.schedule_rounded,
                      accent: context.colors.isDark
                          ? context.colors.warning
                          : const Color(0xFF9E4D00),
                      value: '$delivered',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (popular.isNotEmpty) ...[
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Popular with clients like you',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ask the team and get a custom offer.',
                  style: TextStyle(
                    color: context.colors.mutedText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                for (final service in popular)
                  InkWell(
                    key: ValueKey('popular-${service.id}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onService(service),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          ServiceThumb(
                            serviceId: service.id,
                            label: service.title,
                            size: 42,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  service.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                if (service.specialistName.isNotEmpty)
                                  Text(
                                    'With ${service.specialistName}',
                                    style: TextStyle(
                                      color: context.colors.mutedText,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: context.colors.mutedText,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ProfileGreeting extends StatelessWidget {
  const _ProfileGreeting({required this.user});

  final ClientUser user;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('profile-greeting'),
    decoration: const BoxDecoration(gradient: brandGradient),
    child: CustomPaint(
      painter: const _GreetingCurves(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            InitialsAvatar(
              user.initials,
              size: 44,
              color: const Color(0x43FFFFFF),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hi, ${user.firstName}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    user.joinedAt == null
                        ? 'Clicksone client'
                        : 'Client since ${_monthYear(user.joinedAt!)}',
                    style: const TextStyle(
                      color: Color(0xFFF9EFFF),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static String _monthYear(DateTime at) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = at.toLocal();
    return '${months[local.month - 1]} ${local.year}';
  }
}

class _GreetingCurves extends CustomPainter {
  const _GreetingCurves();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x25FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.52, 0)
        ..quadraticBezierTo(
          size.width * 0.91,
          size.height * 0.12,
          size.width * 0.95,
          size.height,
        ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.63, size.height)
        ..quadraticBezierTo(
          size.width * 0.92,
          size.height * 0.32,
          size.width,
          size.height * 0.38,
        ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_GreetingCurves oldDelegate) => false;
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    decoration: BoxDecoration(
      color: context.colors.surfaceMuted,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: context.colors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: context.colors.mutedText, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
