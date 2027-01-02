import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../data/profile_card_controller.dart';
import '../models/business_card.dart';
import 'business_card_view.dart';

/// The client's card in the side panel. A click opens it.
class BusinessCardSection extends StatelessWidget {
  const BusinessCardSection({
    required this.controller,
    required this.card,
    required this.onOpen,
    required this.onEdit,
    super.key,
  });

  final ProfileCardController controller;

  /// Already [BusinessCard.filled].
  final BusinessCard card;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final ready = controller.ready;
    return Padding(
      key: const ValueKey('business-card-panel'),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Business card',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (ready) ...[
            Semantics(
              button: true,
              label: 'Open your business card',
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: AspectRatio(
                    aspectRatio: businessCardSize.aspectRatio,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          BusinessCardFront(
                            card: card,
                            photo: controller.photo,
                          ),
                          InkWell(
                            key: const ValueKey('card-open'),
                            borderRadius: BorderRadius.circular(
                              businessCardRadius,
                            ),
                            onTap: onOpen,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('card-panel-edit'),
                    onPressed: onEdit,
                    icon: const Icon(AppIcons.edit, size: 16),
                    label: const Text('Edit card'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('card-panel-open'),
                    onPressed: onOpen,
                    icon: const Icon(AppIcons.share, size: 16),
                    label: const Text('Share'),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text(
              controller.failed
                  ? 'Your card could not be loaded.'
                  : 'Loading your card',
              style: TextStyle(color: context.colors.mutedText, fontSize: 13),
            ),
            if (controller.failed)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('card-retry'),
                  onPressed: controller.load,
                  child: const Text('Try again'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
