import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/message_reactions.dart';

/// An extra choice under the emoji in the reaction menu, e.g. Download.
class ReactionMenuAction {
  const ReactionMenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Opens the emoji row just above the message at [anchor] (long press, or
/// the small react button). [onPick] gets the new reaction: null when the
/// chosen one was tapped again to remove it.
Future<void> showReactionMenu(
  BuildContext anchor, {
  required String? current,
  required ValueChanged<String?> onPick,
  List<ReactionMenuAction> actions = const [],
}) {
  final box = anchor.findRenderObject() as RenderBox?;
  final rect = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  return showGeneralDialog<void>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'Close message actions',
    barrierColor: Colors.black.withValues(alpha: 0.18),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (context, _, _) => _ReactionMenu(
      rect: rect,
      current: current,
      actions: actions,
      onPick: (emoji) {
        Navigator.of(context).pop();
        onPick(nextReaction(current, emoji));
      },
      onAction: (action) {
        Navigator.of(context).pop();
        action.onTap();
      },
    ),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: 0.92, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
    ),
  );
}

class _ReactionMenu extends StatelessWidget {
  const _ReactionMenu({
    required this.rect,
    required this.current,
    required this.actions,
    required this.onPick,
    required this.onAction,
  });

  final Rect? rect;
  final String? current;
  final List<ReactionMenuAction> actions;
  final ValueChanged<String> onPick;
  final ValueChanged<ReactionMenuAction> onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final width = (size.width - 16).clamp(0.0, 300.0);
    final safeTop = padding.top + 8;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom =
        size.height - (inset > padding.bottom ? inset : padding.bottom) - 8;
    final available = (safeBottom - safeTop).clamp(0.0, size.height);
    final naturalHeight =
        56.0 + actions.length * 46.0 + (actions.isEmpty ? 0 : 8);
    final menuHeight = naturalHeight.clamp(0.0, available);
    final anchor =
        rect ??
        Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
    // Above the message when there is room, otherwise below it.
    var top = anchor.top - menuHeight - 8;
    if (top < safeTop) top = anchor.bottom + 8;
    final maxTop = (safeBottom - menuHeight).clamp(safeTop, double.infinity);
    top = top.clamp(safeTop, maxTop);
    final left = (anchor.center.dx - width / 2).clamp(
      8.0,
      (size.width - width - 8).clamp(8.0, double.infinity),
    );
    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: width,
          height: menuHeight,
          child: Material(
            color: Colors.transparent,
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    key: const ValueKey('reaction-menu'),
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(28),
                      border: colors.edgeBorder,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x2A1B0E3D),
                          blurRadius: 18,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final emoji in reactionChoices)
                          _EmojiButton(
                            emoji: emoji,
                            selected: emoji == current,
                            onTap: () => onPick(emoji),
                          ),
                      ],
                    ),
                  ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: colors.edgeBorder,
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x2A1B0E3D),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final action in actions)
                            InkWell(
                              key: ValueKey('reaction-action-${action.label}'),
                              onTap: () => onAction(action),
                              child: SizedBox(
                                height: 46,
                                child: Row(
                                  children: [
                                    const SizedBox(width: 16),
                                    Icon(
                                      action.icon,
                                      size: 20,
                                      color: colors.accentText,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      action.label,
                                      style: TextStyle(
                                        color: colors.text,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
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
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmojiButton extends StatelessWidget {
  const _EmojiButton({
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? 'Remove reaction $emoji' : 'React with $emoji',
      child: InkWell(
        key: ValueKey('react-$emoji'),
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? colors.primarySoft : Colors.transparent,
            border: selected
                ? Border.all(color: colors.accentText, width: 1.5)
                : null,
          ),
          child: Text(emoji, style: const TextStyle(fontSize: 24)),
        ),
      ),
    );
  }
}

/// The reactions under a message: each emoji once, with a count when more
/// than one person chose it. Tap to change your own.
class ReactionChips extends StatelessWidget {
  const ReactionChips({
    required this.reactions,
    required this.myId,
    this.onTap,
    super.key,
  });

  final Map<String, String> reactions;
  final String? myId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final counts = <String, int>{};
    for (final emoji in reactions.values) {
      counts[emoji] = (counts[emoji] ?? 0) + 1;
    }
    final ordered = [
      for (final emoji in reactionChoices)
        if (counts.containsKey(emoji)) emoji,
    ];
    final mineChosen = myId != null && reactions.containsKey(myId);
    final total = reactions.length;
    return Semantics(
      button: onTap != null,
      label: 'Reactions: ${ordered.join(' ')}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: mineChosen ? colors.primarySoft : colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: mineChosen ? colors.accentText : colors.edge,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x141B0E3D),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ordered.join(' '), style: const TextStyle(fontSize: 14)),
              if (total > 1) ...[
                const SizedBox(width: 4),
                Text(
                  '$total',
                  style: TextStyle(
                    color: colors.mutedText,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
