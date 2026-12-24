import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Three dots that bounce up and down one after another, so people can see
/// the app is working. Used in buttons ("Signing in" + dots) and on screens
/// that are loading.
class LoadingDots extends StatefulWidget {
  const LoadingDots({this.color, this.size = 6, this.semanticLabel, super.key});

  /// Defaults to the theme's primary colour.
  final Color? color;

  /// Diameter of one dot.
  final double size;

  /// Read by screen readers, e.g. "Signing in".
  final String? semanticLabel;

  @override
  State<LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<LoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.primary;
    final size = widget.size;
    return Semantics(
      label: widget.semanticLabel ?? 'Loading',
      child: SizedBox(
        key: const ValueKey('loading-dots'),
        height: size * 2.6,
        width: size * 4.6,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [for (var i = 0; i < 3; i++) _dot(i, color, size)],
          ),
        ),
      ),
    );
  }

  Widget _dot(int index, Color color, double size) {
    // Each dot rises and falls in turn (a third of a cycle apart).
    final t = (_controller.value - index * 0.16) % 1.0;
    final lift = t < 0.5 ? math.sin(t * 2 * math.pi) : 0.0;
    return Transform.translate(
      offset: Offset(0, -lift * size * 0.8),
      child: Opacity(
        opacity: 0.55 + 0.45 * lift.clamp(0.0, 1.0),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// A full-area loader: the dots in the middle of the screen.
class LoadingView extends StatelessWidget {
  const LoadingView({this.label, super.key});

  /// Optional short text under the dots, e.g. "Loading your chats".
  final String? label;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LoadingDots(size: 10, semanticLabel: label),
        if (label != null) ...[
          const SizedBox(height: 12),
          Text(
            label!,
            style: TextStyle(color: context.colors.mutedText, fontSize: 13),
          ),
        ],
      ],
    ),
  );
}
