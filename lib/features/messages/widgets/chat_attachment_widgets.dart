import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart'
    show ImagePicker, ImageSource, XFile;

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../data/chat_attachments.dart';
import '../models/conversation.dart';
import 'attachment_download.dart';
import 'message_reactions.dart';

/// A photo or file the user picked, ready to send.
class PickedAttachment {
  const PickedAttachment({
    required this.name,
    required this.mime,
    required this.bytes,
    required this.isImage,
  });

  final String name;
  final String mime;
  final Uint8List bytes;
  final bool isImage;
}

enum _Source { gallery, file }

/// Most photos and files one message can carry.
const maxPickedAttachments = 10;

/// What the user picked: the files that can be sent, and the names of any
/// that were over the size limit and left out.
class PickedFiles {
  const PickedFiles(this.files, {this.tooBig = const []});

  final List<PickedAttachment> files;
  final List<String> tooBig;

  bool get isEmpty => files.isEmpty && tooBig.isEmpty;

  /// "IMG_1.jpg and 1 more are over 5 MB and were left out."
  String? get tooBigMessage {
    if (tooBig.isEmpty) return null;
    final first = tooBig.first;
    final more = tooBig.length > 1 ? ' and ${tooBig.length - 1} more' : '';
    return '$first$more ${tooBig.length > 1 ? 'are' : 'is'} over '
        '${formatFileSize(maxAttachmentBytes)} and '
        '${tooBig.length > 1 ? 'were' : 'was'} left out.';
  }
}

/// Asks where to pick from, then returns what was picked: several photos
/// or files at once (up to [limit]). Nothing is sent yet: the chat shows
/// them for a check first. Empty when the user backs out.
Future<PickedFiles> pickChatAttachments(
  BuildContext context, {
  int limit = maxPickedAttachments,
}) async {
  final source = await showModalBottomSheet<_Source>(
    context: context,
    showDragHandle: true,
    backgroundColor: context.colors.surface,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SourceTile(
              key: const ValueKey('attach-gallery'),
              icon: Icons.photo_library_outlined,
              title: 'Photos',
              subtitle: 'Choose one or more, up to $limit',
              onTap: () => Navigator.pop(context, _Source.gallery),
            ),
            _SourceTile(
              key: const ValueKey('attach-file'),
              icon: Icons.insert_drive_file_outlined,
              title: 'Files',
              subtitle: 'PDF, documents and more, up to 5 MB each',
              onTap: () => Navigator.pop(context, _Source.file),
            ),
          ],
        ),
      ),
    ),
  );
  if (limit < 1) return const PickedFiles([]);
  switch (source) {
    case null:
      return const PickedFiles([]);
    case _Source.gallery:
      final images = limit == 1
          ? [
              ?await ImagePicker().pickImage(
                source: ImageSource.gallery,
                maxWidth: 1600,
                maxHeight: 1600,
                imageQuality: 75,
                requestFullMetadata: false,
              ),
            ]
          : await ImagePicker().pickMultiImage(
              limit: limit,
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 75,
              requestFullMetadata: false,
            );
      return _photos(images.take(limit).toList());
    case _Source.file:
      final result = await FilePicker.pickFiles(
        allowMultiple: true,
        withData: true,
      );
      final files = <PickedAttachment>[];
      final tooBig = <String>[];
      for (final file in result?.files ?? const <PlatformFile>[]) {
        if (files.length >= limit) break;
        final bytes = file.bytes;
        if (file.size > maxAttachmentBytes ||
            (bytes != null && bytes.length > maxAttachmentBytes)) {
          tooBig.add(file.name);
          continue;
        }
        if (bytes == null) continue;
        final mime = mimeFor(file.name);
        files.add(
          PickedAttachment(
            name: file.name,
            mime: mime,
            bytes: bytes,
            isImage: mime.startsWith('image/'),
          ),
        );
      }
      return PickedFiles(files, tooBig: tooBig);
  }
}

Future<PickedFiles> _photos(List<XFile> images) async {
  final files = <PickedAttachment>[];
  final tooBig = <String>[];
  final stamp = photoStamp(DateTime.now());
  for (final image in images) {
    final bytes = await image.readAsBytes();
    if (bytes.length > maxAttachmentBytes) {
      tooBig.add(image.name);
      continue;
    }
    final ext = image.name.contains('.')
        ? image.name.split('.').last.toLowerCase()
        : 'jpg';
    final number = images.length > 1 ? ' (${files.length + 1})' : '';
    files.add(
      PickedAttachment(
        name: 'Photo $stamp$number.$ext',
        mime: mimeFor(image.name, fallback: 'image/jpeg'),
        bytes: bytes,
        isImage: true,
      ),
    );
  }
  return PickedFiles(files, tooBig: tooBig);
}

/// The photos and files picked but not sent yet, above the message box:
/// each can be removed (x) before tapping Send, and more can be added.
class AttachmentTray extends StatelessWidget {
  const AttachmentTray({
    required this.files,
    required this.onRemove,
    this.onAdd,
    this.dark = false,
    super.key,
  });

  final List<PickedAttachment> files;
  final ValueChanged<int> onRemove;

  /// Shows a + tile to pick more; null hides it (the limit is reached).
  final VoidCallback? onAdd;

  /// Light text for a dark composer.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      key: const ValueKey('attachment-tray'),
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 8, right: 8),
        itemCount: files.length + (onAdd == null ? 0 : 1),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          if (i == files.length) {
            return Tooltip(
              message: 'Add more',
              child: InkWell(
                key: const ValueKey('attachment-tray-add'),
                onTap: onAdd,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: colors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.add, color: colors.accentText),
                ),
              ),
            );
          }
          final file = files[i];
          return Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  key: ValueKey('attachment-tray-item-$i'),
                  width: 76,
                  height: 76,
                  color: colors.primarySoft,
                  child: file.isImage
                      ? Image.memory(
                          file.bytes,
                          fit: BoxFit.cover,
                          cacheWidth: 228,
                          semanticLabel: 'Photo to send',
                          errorBuilder: (_, _, _) => _FileTile(file: file),
                        )
                      : _FileTile(file: file),
                ),
              ),
              Positioned(
                top: -6,
                right: -6,
                child: Semantics(
                  button: true,
                  label: 'Remove ${file.name}',
                  child: InkWell(
                    key: ValueKey('attachment-tray-remove-$i'),
                    onTap: () => onRemove(i),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: const Color(0xFF15111F),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({required this.file});

  final PickedAttachment file;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_iconFor(file.mime), color: colors.accentText, size: 24),
          const SizedBox(height: 4),
          Text(
            file.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.text, fontSize: 9, height: 1.15),
          ),
        ],
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: colors.accentText),
      ),
      title: Text(
        title,
        style: TextStyle(color: colors.text, fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(color: colors.mutedText, fontSize: 12),
            ),
    );
  }
}

/// "22 Dec 15-42", for naming photos taken or picked in the chat.
String photoStamp(DateTime time) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.day} ${months[time.month - 1]} '
      '${two(time.hour)}-${two(time.minute)}';
}

/// A best guess at a file's type from its name.
String mimeFor(String name, {String fallback = 'application/octet-stream'}) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'heic' => 'image/heic',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt' => 'application/vnd.ms-powerpoint',
    'pptx' =>
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'txt' => 'text/plain',
    'zip' => 'application/zip',
    'mp4' => 'video/mp4',
    'mov' => 'video/quicktime',
    _ => fallback,
  };
}

/// Loads an attachment's bytes: the picked bytes for a message being sent,
/// otherwise from the chat.
typedef AttachmentLoader = Future<Uint8List> Function();

/// A photo in a chat bubble; tap to see it full screen.
class ChatPhoto extends StatefulWidget {
  const ChatPhoto({
    required this.attachment,
    required this.load,
    this.pending = false,
    this.onLongPress,
    super.key,
  });

  final MessageAttachment attachment;
  final AttachmentLoader load;

  /// Replaces the save menu on long press (the chat's reaction menu,
  /// which offers saving too).
  final VoidCallback? onLongPress;

  /// Still uploading.
  final bool pending;

  @override
  State<ChatPhoto> createState() => _ChatPhotoState();
}

class _ChatPhotoState extends State<ChatPhoto> {
  late Future<Uint8List> _bytes = widget.load();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 220,
        height: 220,
        child: FutureBuilder<Uint8List>(
          future: _bytes,
          builder: (context, snapshot) {
            final bytes = snapshot.data;
            if (snapshot.hasError) {
              return _Retry(
                onTap: () => setState(() => _bytes = widget.load()),
              );
            }
            if (bytes == null) {
              return ColoredBox(
                color: colors.primarySoft,
                child: Center(
                  child: LoadingDots(
                    color: colors.accentText,
                    size: 6,
                    semanticLabel: 'Loading photo',
                  ),
                ),
              );
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onLongPress: widget.pending
                      ? null
                      : widget.onLongPress ??
                            () => saveAttachment(
                              context,
                              widget.attachment,
                              bytes,
                            ),
                  onTap: widget.pending
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) => _PhotoViewer(
                              bytes: bytes,
                              attachment: widget.attachment,
                            ),
                          ),
                        ),
                  child: Semantics(
                    label: 'Photo, tap to open',
                    image: true,
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      cacheWidth: 660,
                    ),
                  ),
                ),
                if (widget.pending)
                  const _Uploading()
                else
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: _SaveBadge(
                      key: ValueKey('save-${widget.attachment.id}'),
                      onTap: () =>
                          saveAttachment(context, widget.attachment, bytes),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The small download button on a photo in a chat.
class _SaveBadge extends StatelessWidget {
  const _SaveBadge({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Download',
    child: Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(7),
          child: Icon(Icons.download_rounded, color: Colors.white, size: 18),
        ),
      ),
    ),
  );
}

class _Uploading extends StatelessWidget {
  const _Uploading();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black.withValues(alpha: 0.35),
    child: const Center(
      child: LoadingDots(
        color: Colors.white,
        size: 6,
        semanticLabel: 'Sending',
      ),
    ),
  );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ColoredBox(
      color: context.colors.primarySoft,
      child: Center(
        child: Text(
          'Could not load. Tap to retry.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.mutedText, fontSize: 12),
        ),
      ),
    ),
  );
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.bytes, required this.attachment});

  final Uint8List bytes;
  final MessageAttachment attachment;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(attachment.name, style: const TextStyle(fontSize: 15)),
      actions: [
        IconButton(
          key: const ValueKey('viewer-save'),
          tooltip: 'Download',
          icon: const Icon(Icons.download_rounded),
          onPressed: () => saveAttachment(context, attachment, bytes),
        ),
      ],
    ),
    body: InteractiveViewer(
      maxScale: 5,
      child: Center(child: Image.memory(bytes)),
    ),
  );
}

/// A file in a chat bubble: icon, name and size; tap to open or save it.
class ChatFileCard extends StatefulWidget {
  const ChatFileCard({
    required this.attachment,
    required this.load,
    required this.mine,
    this.pending = false,
    this.onLongPress,
    super.key,
  });

  /// Replaces the save menu on long press (the chat's reaction menu).
  final VoidCallback? onLongPress;

  final MessageAttachment attachment;
  final AttachmentLoader load;
  final bool mine;
  final bool pending;

  @override
  State<ChatFileCard> createState() => _ChatFileCardState();
}

class _ChatFileCardState extends State<ChatFileCard> {
  bool _opening = false;

  /// Downloads straight away.
  Future<void> _open() async {
    if (_opening || widget.pending) return;
    setState(() => _opening = true);
    try {
      final bytes = await widget.load();
      if (!mounted) return;
      await saveAttachment(context, widget.attachment, bytes);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the file. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = widget.mine ? Colors.white : colors.text;
    final muted = widget.mine ? const Color(0xFFE2DAFF) : colors.mutedText;
    final busy = _opening || widget.pending;
    return InkWell(
      onTap: _open,
      onLongPress: widget.pending ? null : (widget.onLongPress ?? _open),
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: true,
        label: '${widget.attachment.name}, ${widget.attachment.sizeLabel}',
        child: SizedBox(
          width: 220,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: widget.mine
                      ? Colors.white.withValues(alpha: 0.18)
                      : colors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: busy
                    ? Center(
                        child: LoadingDots(
                          color: widget.mine ? Colors.white : colors.accentText,
                          size: 4,
                          semanticLabel: widget.pending ? 'Sending' : 'Opening',
                        ),
                      )
                    : Icon(
                        _iconFor(widget.attachment.mime),
                        color: widget.mine ? Colors.white : colors.accentText,
                        size: 22,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.attachment.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.pending
                          ? 'Sending...'
                          : '${widget.attachment.sizeLabel} · Click to download',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _iconFor(String mime) {
  if (mime == 'application/pdf') return Icons.picture_as_pdf_outlined;
  if (mime.startsWith('image/')) return Icons.image_outlined;
  if (mime.startsWith('video/')) return Icons.movie_outlined;
  if (mime.contains('sheet') || mime.contains('excel')) {
    return Icons.table_chart_outlined;
  }
  return Icons.description_outlined;
}

/// Saves a chat photo or file to the browser's Downloads and says so.
Future<void> saveAttachment(
  BuildContext context,
  MessageAttachment attachment,
  Uint8List bytes,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) =>
      messenger?.showSnackBar(SnackBar(content: Text(text)));
  final safe = attachment.name.replaceAll(RegExp(r'[/\\:]'), '_');
  try {
    await downloadBytes(bytes, safe, attachment.mime);
    say('Downloaded $safe');
  } on Object {
    say('Could not save $safe. Please try again.');
  }
}

/// The download choice for a photo or file, for the reaction menu.
List<ReactionMenuAction> attachmentMenuActions(
  BuildContext context,
  MessageAttachment attachment,
  AttachmentLoader load,
) {
  Future<void> run(Future<void> Function(Uint8List bytes) action) async {
    try {
      final bytes = await load();
      await action(bytes);
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Could not open it. Please try again.')),
        );
      }
    }
  }

  return [
    ReactionMenuAction(
      icon: Icons.download_rounded,
      label: 'Download',
      onTap: () => run((bytes) => saveAttachment(context, attachment, bytes)),
    ),
  ];
}
