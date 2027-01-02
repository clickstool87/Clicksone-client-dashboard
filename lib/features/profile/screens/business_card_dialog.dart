import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../client/data/client_models.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../messages/widgets/attachment_download.dart';
import '../data/browser_files.dart';
import '../data/card_fonts.dart';
import '../data/profile_card_controller.dart';
import '../models/business_card.dart';
import '../widgets/business_card_view.dart';
import '../widgets/contact_qr.dart';
import '../widgets/rotating_card.dart';
import 'business_card_editor.dart';

/// Gives a file to the client. Tests use their own.
typedef SaveFile =
    Future<void> Function(Uint8List bytes, String name, String mime);

Future<void> showBusinessCard(
  BuildContext context, {
  required ProfileCardController controller,
  required ClientUser user,
  SaveFile download = downloadBytes,
}) => showDialog<void>(
  context: context,
  builder: (_) => BusinessCardDialog(
    controller: controller,
    user: user,
    download: download,
  ),
);

/// The client's business card: turn it, let someone scan it, or send it.
class BusinessCardDialog extends StatefulWidget {
  const BusinessCardDialog({
    required this.controller,
    required this.user,
    required this.download,
    super.key,
  });

  final ProfileCardController controller;
  final ClientUser user;
  final SaveFile download;

  @override
  State<BusinessCardDialog> createState() => _BusinessCardDialogState();
}

class _BusinessCardDialogState extends State<BusinessCardDialog> {
  final _picture = GlobalKey();
  final _canShare = canShareFiles;
  bool _busy = false;
  String? _message;
  bool _failed = false;

  void _edit() => showBusinessCardEditor(
    context,
    controller: widget.controller,
    user: widget.user,
  );

  /// The front of the card as a picture, sharp enough to print.
  Future<Uint8List> _png() async {
    await cardFontsReady();
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 4);
    final data = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String failed,
    String? done,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message = done;
    var error = false;
    try {
      await action();
    } on Object {
      message = failed;
      error = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _failed = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return Dialog(
      key: const ValueKey('card-dialog'),
      insetPadding: EdgeInsets.symmetric(
        horizontal: wide ? 40 : 12,
        vertical: 24,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 820 : 480),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final card = widget.controller.card.filled(
              name: widget.user.name,
              email: widget.user.email,
            );
            final front = BusinessCardFront(
              card: card,
              photo: widget.controller.photo,
            );
            final turning = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: RotatingCard(
                    aspectRatio: businessCardSize.aspectRatio,
                    edgeColor: card.color.edge,
                    front: front,
                    back: BusinessCardBack(card: card),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Drag to rotate, click to flip',
                  style: TextStyle(color: colors.mutedText, fontSize: 12),
                ),
              ],
            );
            return Stack(
              children: [
                // Painted under the page only to make the saved picture.
                Positioned(
                  left: 0,
                  top: 0,
                  width: businessCardSize.width,
                  height: businessCardSize.height,
                  child: ExcludeSemantics(
                    child: RepaintBoundary(key: _picture, child: front),
                  ),
                ),
                Positioned.fill(child: ColoredBox(color: colors.surface)),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _bar(colors),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                        child: wide
                            ? Row(
                                children: [
                                  Expanded(child: turning),
                                  const SizedBox(width: 32),
                                  SizedBox(
                                    width: 320,
                                    child: _details(colors, card),
                                  ),
                                ],
                              )
                            : Column(
                                children: [
                                  turning,
                                  const SizedBox(height: 22),
                                  _details(colors, card),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _bar(AppColors colors) => Container(
    padding: const EdgeInsets.fromLTRB(24, 10, 12, 10),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: colors.border)),
    ),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Business card',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        TextButton.icon(
          key: const ValueKey('card-edit'),
          onPressed: widget.controller.ready ? _edit : null,
          icon: const Icon(AppIcons.edit, size: 17),
          label: const Text('Edit card'),
        ),
        IconButton(
          key: const ValueKey('card-close'),
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(AppIcons.close, size: 21),
        ),
      ],
    ),
  );

  Widget _details(AppColors colors, BusinessCard card) {
    final incomplete =
        card.organization.trim().isEmpty || card.address.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (incomplete) ...[
          _box(
            colors,
            InkWell(
              key: const ValueKey('card-complete'),
              borderRadius: BorderRadius.circular(12),
              onTap: widget.controller.ready ? _edit : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Add your organization and address to complete your '
                        'card.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Add',
                      style: TextStyle(
                        color: colors.accentText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        _box(
          colors,
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: ContactQr(data: card.toVCard(), size: 132),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Scan to connect',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Anyone can scan this with their phone camera to save '
                        'your contact details.',
                        style: TextStyle(
                          color: colors.mutedText,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_canShare) ...[
          FilledButton.icon(
            key: const ValueKey('card-share'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            onPressed: _busy
                ? null
                : () => _run(
                    () async => shareFile(
                      await _png(),
                      'business-card.png',
                      'image/png',
                    ),
                    failed:
                        'Could not share your card. Save the image instead.',
                  ),
            icon: const Icon(AppIcons.share, size: 18),
            label: const Text('Share card'),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: _secondary(
                key: 'card-save-image',
                icon: AppIcons.save,
                label: 'Save image',
                onTap: () => _run(
                  () async => widget.download(
                    await _png(),
                    'business-card.png',
                    'image/png',
                  ),
                  done: 'Card image saved to your downloads.',
                  failed: 'Could not save the image. Please try again.',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _secondary(
                key: 'card-save-contact',
                icon: AppIcons.contact,
                label: 'Save contact',
                onTap: () => _run(
                  () => widget.download(
                    Uint8List.fromList(utf8.encode(card.toVCard())),
                    'contact.vcf',
                    'text/vcard',
                  ),
                  done: 'Contact file saved to your downloads.',
                  failed: 'Could not save the contact. Please try again.',
                ),
              ),
            ),
          ],
        ),
        if (_message case final message?) ...[
          const SizedBox(height: 12),
          Text(
            message,
            key: const ValueKey('card-message'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _failed ? colors.danger : colors.success,
              fontSize: 13,
            ),
          ),
        ],
      ],
    );
  }

  Widget _box(AppColors colors, Widget child) => Material(
    color: colors.surfaceMuted,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colors.border),
    ),
    child: child,
  );

  Widget _secondary({
    required String key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => OutlinedButton(
    key: ValueKey(key),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    onPressed: _busy ? null : onTap,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 18), const SizedBox(width: 7), Text(label)],
      ),
    ),
  );
}
