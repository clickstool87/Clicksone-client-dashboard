import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../features/profile/data/profile_card_controller.dart';
import '../../features/profile/models/loyalty.dart';
import '../../features/profile/screens/business_card_dialog.dart';
import '../../features/profile/screens/business_card_editor.dart';
import '../../features/profile/widgets/business_card_section.dart';
import '../../features/profile/widgets/loyalty_panel.dart';
import '../../features/profile/widgets/profile_photo_picker.dart';
import '../data/client_models.dart';
import 'client_widgets.dart';

/// The right side of the dashboard: a welcome with the client's business card,
/// and their loyalty points.
class SidePanel extends StatelessWidget {
  const SidePanel({
    required this.user,
    required this.orders,
    required this.card,
    this.ordersLoaded = true,
    this.ordersFailed = false,
    super.key,
  });

  final ClientUser user;
  final List<ServiceOrder> orders;
  final ProfileCardController card;
  final bool ordersLoaded;
  final bool ordersFailed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Panel(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ProfileGreeting(user: user, card: card),
            ListenableBuilder(
              listenable: card,
              builder: (context, _) => BusinessCardSection(
                controller: card,
                card: card.card.filled(name: user.name, email: user.email),
                onOpen: () =>
                    showBusinessCard(context, controller: card, user: user),
                onEdit: () => showBusinessCardEditor(
                  context,
                  controller: card,
                  user: user,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      LoyaltyPanel(
        loyalty: ordersLoaded && !ordersFailed
            ? LoyaltyPoints.of(orders)
            : null,
        failed: ordersFailed,
      ),
    ],
  );
}

class _ProfileGreeting extends StatelessWidget {
  const _ProfileGreeting({required this.user, required this.card});

  final ClientUser user;
  final ProfileCardController card;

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
            ListenableBuilder(
              listenable: card,
              builder: (_, _) =>
                  EditableAvatar(controller: card, name: user.name),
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
