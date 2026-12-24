import 'package:flutter/material.dart';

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
      final left = ((rect?.left ?? size.width / 2) - 8).clamp(
        8.0,
        (size.width - width - 8).clamp(8.0, double.infinity),
      );
      final bottom = size.height - (rect?.top ?? size.height / 2) + 8;
      return Stack(
        children: [
          Positioned(
            left: left,
            bottom: bottom.clamp(8.0, size.height - 120),
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: size.height * 0.6),
              child: Material(
                color: Colors.white,
                elevation: 8,
                shadowColor: const Color(0x331B0E3D),
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: child((value) => Navigator.of(context).pop(value)),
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
