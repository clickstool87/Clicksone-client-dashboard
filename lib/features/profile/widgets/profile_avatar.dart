import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../app/theme.dart';

/// Up to two capital letters from a name, e.g. "Zainab Test" -> "ZT".
String profileInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final letters = words
      .take(2)
      .map((w) => w.characters.first.toUpperCase())
      .join();
  return letters.isEmpty ? '?' : letters;
}

/// The client's picture in a circle, or their initials when they have none.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    required this.name,
    required this.size,
    this.photo,
    this.color = ClicksoneColors.purple,
    this.textColor = Colors.white,
    this.border,
    super.key,
  });

  final String name;
  final double size;
  final Uint8List? photo;
  final Color color;
  final Color textColor;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final initials = Center(
      child: Text(
        profileInitials(name),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: textColor,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final bytes = photo;
    return Container(
      width: size,
      height: size,
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: border,
      ),
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: bytes == null
          ? initials
          : ClipOval(
              child: Image.memory(
                bytes,
                key: const ValueKey('profile-photo'),
                width: size,
                height: size,
                fit: BoxFit.cover,
                // In a tall photo the face is near the top.
                alignment: const Alignment(0, -0.8),
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => initials,
              ),
            ),
    );
  }
}
