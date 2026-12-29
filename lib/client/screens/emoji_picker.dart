import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Emoji the team can add to a reply: friendly and professional.
const replyEmoji = [
  '😊', '🙂', '😀', '😄', '😉', '🙏', '👍', '👏', //
  '🙌', '👌', '✅', '✔️', '❌', '⭐', '✨', '🎉', //
  '💜', '❤️', '🔥', '💡', '📌', '📎', '📅', '⏰', //
  '🚀', '🎨', '🖌️', '💻', '📱', '📦', '💬', '👋',
];

/// A small grid of emoji above [anchor]; returns the one picked.
Future<String?> showEmojiPicker(BuildContext anchor) => _popup<String>(
  anchor,
  width: 312,
  child: (close) => Padding(
    padding: const EdgeInsets.all(10),
    child: Wrap(
      key: const ValueKey('emoji-picker'),
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final emoji in replyEmoji)
          InkWell(
            key: ValueKey('emoji-$emoji'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => close(emoji),
            child: SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 20)),
              ),
            ),
          ),
      ],
    ),
  ),
);

/// A small card above [anchor] (below it when there is no room).
Future<T?> _popup<T>(
  BuildContext anchor, {
  required double width,
  required Widget Function(ValueChanged<T> close) child,
}) {
  final box = anchor.findRenderObject() as RenderBox?;
  final rect = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  return showGeneralDialog<T>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (context, _, _) {
      final size = MediaQuery.sizeOf(context);
      final panelWidth = math.min(width, size.width - 16);
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final available = math.max(0.0, size.height - keyboard);
      final maxHeight = math.min(226.0, available * 0.5);
      final left = ((rect?.left ?? size.width / 2) - 8).clamp(
        8.0,
        size.width - panelWidth - 8,
      );
      final bottom = size.height - (rect?.top ?? size.height / 2) + 8;
      return Stack(
        children: [
          Positioned(
            left: left,
            bottom: bottom.clamp(
              keyboard + 8.0,
              math.max(keyboard + 8.0, size.height - maxHeight - 8),
            ),
            width: panelWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Material(
                color: context.colors.surface,
                elevation: 8,
                shadowColor: context.colors.shadow,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  child: child((value) => Navigator.of(context).pop(value)),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}
