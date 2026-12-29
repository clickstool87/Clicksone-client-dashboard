import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../data/client_models.dart';

/// A dashboard card with a theme-aware surface and outline.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(22),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: colors.isDark
            ? null
            : [
                BoxShadow(
                  color: colors.shadow,
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// An order's status as a small coloured label.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: status.color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      status.label.toUpperCase(),
      style: TextStyle(
        color: context.colors.readableStatus(status.color),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
    ),
  );
}

/// The client's initials in a circle.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.initials, {this.size = 40, this.color, super.key});

  final String initials;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor:
        color ??
        (context.colors.isDark
            ? const Color(0xFF702BDB)
            : context.colors.primary),
    child: Text(
      initials,
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// The ClicksOne Team's mark: the Clicksone emblem in a circle.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({this.size = 40, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: context.colors.primarySoft,
      shape: BoxShape.circle,
    ),
    child: ClipOval(
      child: Transform.scale(
        scale: 1.35,
        child: Image.asset(
          'assets/brand/clicksone-emblem.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const Icon(Icons.support_agent),
        ),
      ),
    ),
  );
}

/// A service's specialist picture (rounded, face at the top), or its first
/// letter when there is no picture.
class ServiceThumb extends StatelessWidget {
  const ServiceThumb({
    required this.serviceId,
    required this.label,
    this.size = 40,
    super.key,
  });

  final String serviceId;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = serviceImage(serviceId);
    final radius = BorderRadius.circular(size * 0.28);
    if (image == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.colors.primarySoft,
          borderRadius: radius,
        ),
        alignment: Alignment.center,
        child: Text(
          label.isEmpty ? '?' : label[0],
          style: TextStyle(
            color: context.colors.accentText,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: radius,
      child: Image.asset(
        image,
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      ),
    );
  }
}

/// A section's title with an optional control on the right.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          text,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ),
      ?trailing,
    ],
  );
}
