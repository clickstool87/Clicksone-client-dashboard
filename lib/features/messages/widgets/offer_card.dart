import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/chat_offer.dart';

/// A custom offer in a chat, as the client and the team both see it: the
/// service and price, what it includes, and where it stands. [actions] are
/// the buttons for whoever is looking (Accept / Decline for the client,
/// Withdraw for the team) while the offer is still open; [doneActions] show
/// once it has been answered (e.g. View order after it was accepted).
class OfferCard extends StatelessWidget {
  const OfferCard({
    required this.offer,
    this.actions = const [],
    this.doneActions = const [],
    this.busy = false,
    this.maxWidth = 380,
    this.pendingLabel,
    super.key,
  });

  /// What an open offer says for whoever looks (e.g. "Waiting for your
  /// answer" for the client); null uses the status's own label.
  final String? pendingLabel;

  final ChatOffer offer;
  final List<Widget> actions;
  final List<Widget> doneActions;
  final bool busy;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final status = offer.effectiveStatus();
    final details = [
      offer.deliveryLabel,
      if (offer.revisions > 0) offer.revisionsLabel,
      ...offer.includes,
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(
        width: maxWidth,
        child: Container(
          key: ValueKey('offer-${offer.id}'),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: colors.isDark ? colors.edge : const Color(0xFFEDE8F8),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x141B0E3D),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: colors.primarySoft,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Custom offer',
                            style: TextStyle(
                              color: colors.accentText,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            offer.serviceTitle,
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      offer.priceLabel,
                      key: ValueKey('offer-price-${offer.id}'),
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (offer.description.isNotEmpty) ...[
                      Text(
                        offer.description,
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'Your offer includes',
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        for (final item in details)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: colors.accentText,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                item,
                                style: TextStyle(
                                  color: colors.mutedText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if (offer.expiresAt != null &&
                        status == OfferStatus.pending) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Open until ${_date(offer.expiresAt!)}',
                        style: TextStyle(color: colors.mutedText, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(
                height: 20,
                color: colors.isDark ? colors.edge : const Color(0xFFF0ECF8),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Container(
                      key: ValueKey('offer-status-${offer.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: status.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status == OfferStatus.pending && pendingLabel != null
                            ? pendingLabel!
                            : status.label,
                        style: TextStyle(
                          color: colors.readableStatus(status.color),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (busy)
                      const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else if (status == OfferStatus.pending &&
                        actions.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: actions)
                    else if (status != OfferStatus.pending &&
                        doneActions.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: doneActions),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _date(DateTime at) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = at.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]}, $hour:$minute '
        '${local.hour >= 12 ? 'PM' : 'AM'}';
  }
}
