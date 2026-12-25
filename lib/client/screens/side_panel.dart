import 'package:flutter/material.dart';

import '../../app/theme.dart';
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
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InitialsAvatar(user.initials, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hi, ${user.firstName}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          user.joinedAt == null
                              ? 'Clicksone client'
                              : 'Client since ${_monthYear(user.joinedAt!)}',
                          style: const TextStyle(
                            color: ClicksoneColors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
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
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: done / steps.length,
                  minHeight: 7,
                  backgroundColor: const Color(0xFFEDE8F8),
                  color: ClicksoneColors.purple,
                ),
              ),
              const SizedBox(height: 10),
              for (final (label, ok) in steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        ok ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 16,
                        color: ok
                            ? OfferStatus.accepted.color
                            : ClicksoneColors.mutedText,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: ok
                                ? ClicksoneColors.text
                                : ClicksoneColors.mutedText,
                          ),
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
          padding: const EdgeInsets.all(18),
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
                      value: '$active',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      key: const ValueKey('stat-spent'),
                      label: 'Invested so far',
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
                      value: '$completed',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      key: const ValueKey('stat-delivered'),
                      label: 'Ready to review',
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
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Popular with clients like you',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Ask the team and get a custom offer.',
                  style: TextStyle(
                    color: ClicksoneColors.mutedText,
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
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                if (service.specialistName.isNotEmpty)
                                  Text(
                                    'With ${service.specialistName}',
                                    style: const TextStyle(
                                      color: ClicksoneColors.mutedText,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: ClicksoneColors.mutedText,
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

  static String _monthYear(DateTime at) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = at.toLocal();
    return '${months[local.month - 1]} ${local.year}';
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.onTap,
    super.key,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEDE8F8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ClicksoneColors.mutedText,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );
}
