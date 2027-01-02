import 'package:flutter/material.dart';

import '../../../client/screens/client_widgets.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../models/loyalty.dart';

/// Ten ClicksOne stamps. Each completed order fills one.
class LoyaltyPanel extends StatelessWidget {
  const LoyaltyPanel({required this.loyalty, this.failed = false, super.key});

  /// Null until the orders are known.
  final LoyaltyPoints? loyalty;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final points = loyalty?.points ?? 0;
    final free = loyalty?.freeOrderReady ?? false;
    return Panel(
      key: const ValueKey('loyalty-panel'),
      padding: const EdgeInsets.fromLTRB(15, 6, 6, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Loyalty points',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (loyalty != null)
                Text(
                  '$points of ${LoyaltyPoints.goal}',
                  key: const ValueKey('loyalty-count'),
                  style: TextStyle(color: colors.mutedText, fontSize: 13),
                ),
              const _OfferInfo(),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 9),
            child: ExcludeSemantics(
              child: Column(
                spacing: 10,
                children: [
                  for (final row in const [0, 5])
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = row; i < row + 5; i++)
                          _Stamp(
                            key: ValueKey(
                              'loyalty-${i < points ? 'filled' : 'empty'}-$i',
                            ),
                            filled: i < points,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 9),
            child: Text(
              failed
                  ? 'Your points could not be loaded. Please try again later.'
                  : loyalty?.message ?? 'Loading your points',
              style: TextStyle(
                color: free ? colors.accentText : colors.mutedText,
                fontSize: 13,
                height: 1.35,
                fontWeight: free ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.filled, super.key});

  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: 42,
      height: 42,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? Colors.white : colors.text.withValues(alpha: 0.04),
        border: Border.all(
          color: filled
              ? const Color(0xFF4B2AA8)
              : colors.text.withValues(alpha: 0.14),
          width: filled ? 2 : 1,
        ),
      ),
      // The picture has a wide empty edge around the emblem.
      child: Transform.scale(
        scale: 1.45,
        child: Image.asset(
          'assets/brand/clicksone-emblem.png',
          color: filled ? null : colors.text.withValues(alpha: 0.2),
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// The star with an exclamation mark: explains the free order when the
/// mouse is over it, or on a tap.
class _OfferInfo extends StatelessWidget {
  const _OfferInfo();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      key: const ValueKey('loyalty-info'),
      message: LoyaltyPoints.offer,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 6),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.text,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(color: colors.surface, fontSize: 13, height: 1.35),
      child: const SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(AppIcons.star, color: Color(0xFFF2B01E), size: 30),
            Text(
              '!',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: Color(0xFF3A2500),
                fontSize: 13,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
