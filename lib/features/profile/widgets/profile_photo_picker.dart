import 'dart:typed_data';
import 'dart:ui' show instantiateImageCodec;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImagePicker, ImageSource;

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../data/browser_files.dart';
import '../data/profile_card_controller.dart';
import 'profile_avatar.dart';

/// Gets a picture from the computer; null when nothing was chosen.
typedef PhotoSource = Future<Uint8List?> Function();

Future<Uint8List?> pickFromComputer() async {
  final image = await ImagePicker().pickImage(source: ImageSource.gallery);
  return image?.readAsBytes();
}

/// Asks for a new profile picture and saves it.
Future<void> uploadProfilePhoto(
  BuildContext context,
  ProfileCardController controller, {
  PhotoSource pick = pickFromComputer,
}) async {
  Uint8List photo;
  try {
    final picked = await pick();
    if (picked == null) return;
    photo = await profileJpeg(picked);
    // Only a real picture is kept.
    (await instantiateImageCodec(photo)).dispose();
  } on Object {
    if (context.mounted) {
      _say(context, 'This picture could not be used. Try a JPG or PNG.');
    }
    return;
  }
  if (!context.mounted) return;
  if (photo.length > maxProfilePhotoBytes) {
    _say(context, 'This picture is too big. Try another one.');
    return;
  }
  await _save(context, controller, photo, 'Profile picture updated.');
}

Future<void> removeProfilePhoto(
  BuildContext context,
  ProfileCardController controller,
) => _save(context, controller, null, 'Profile picture removed.');

Future<void> _save(
  BuildContext context,
  ProfileCardController controller,
  Uint8List? photo,
  String done,
) async {
  try {
    await controller.savePhoto(photo);
    if (context.mounted) _say(context, done);
  } on Object {
    if (context.mounted) {
      _say(context, 'Could not save your picture. Please try again.');
    }
  }
}

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// The client's picture with a small camera mark: a click changes it.
class EditableAvatar extends StatelessWidget {
  const EditableAvatar({
    required this.controller,
    required this.name,
    this.size = 52,
    this.pick = pickFromComputer,
    super.key,
  });

  final ProfileCardController controller;
  final String name;
  final double size;
  final PhotoSource pick;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final photo = controller.photo;
    final picture = Stack(
      clipBehavior: Clip.none,
      children: [
        ProfileAvatar(
          name: name,
          photo: photo,
          size: size,
          color: const Color(0x43FFFFFF),
          border: Border.all(color: const Color(0x99FFFFFF), width: 1.5),
        ),
        Positioned(
          right: -3,
          bottom: -3,
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              AppIcons.camera,
              size: 13,
              color: Color(0xFF4B2AA8),
            ),
          ),
        ),
      ],
    );
    return PopupMenuButton<bool>(
      key: const ValueKey('photo-menu'),
      tooltip: 'Change profile picture',
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(size / 2),
      onSelected: (upload) => upload
          ? uploadProfilePhoto(context, controller, pick: pick)
          : removeProfilePhoto(context, controller),
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const ValueKey('photo-upload'),
          value: true,
          child: Row(
            children: [
              const Icon(AppIcons.gallery, size: 18),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  photo == null ? 'Upload picture' : 'Change picture',
                ),
              ),
            ],
          ),
        ),
        if (photo != null)
          PopupMenuItem(
            key: const ValueKey('photo-remove'),
            value: false,
            child: Row(
              children: [
                Icon(AppIcons.delete, size: 18, color: colors.danger),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Remove picture',
                    style: TextStyle(color: colors.danger),
                  ),
                ),
              ],
            ),
          ),
      ],
      child: picture,
    );
  }
}
