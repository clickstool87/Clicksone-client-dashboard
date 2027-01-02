import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/card_fonts.dart';
import '../models/business_card.dart';
import 'card_pattern_painter.dart';
import 'profile_avatar.dart';

/// Every card is drawn at this size (the shape of a real 3.5 x 2 inch card)
/// and then scaled, so the small preview and the big card look the same.
const businessCardSize = Size(350, 200);
const businessCardRadius = 10.0;

/// The front: who the client is and how to reach them. [card] is already
/// [BusinessCard.filled].
class BusinessCardFront extends StatelessWidget {
  const BusinessCardFront({required this.card, this.photo, super.key});

  final BusinessCard card;
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) => _Stock(
    card: card,
    child: switch (card.layout) {
      CardLayout.executive => _executive(),
      CardLayout.centered => _centered(),
      CardLayout.split => _split(),
      CardLayout.minimal => _minimal(),
    },
  );

  Color get _ink => card.color.ink;
  Color get _soft => card.color.ink.withValues(alpha: 0.72);

  Widget _line(
    String text, {
    required double size,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double spacing = 0,
    TextAlign align = TextAlign.left,
    int maxLines = 1,
  }) => Text(
    text,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: cardTextStyle(
      card.font,
      TextStyle(
        color: color ?? _ink,
        fontSize: size * card.textSize.scale,
        fontWeight: weight,
        letterSpacing: spacing,
        height: 1.25,
      ),
    ),
  );

  Widget _name(double size, {TextAlign align = TextAlign.left}) =>
      // A long name gets smaller instead of losing its end.
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: align == TextAlign.center
            ? Alignment.center
            : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: _line(
            card.name,
            size: size,
            weight: FontWeight.w600,
            align: align,
          ),
        ),
      );

  Widget? get _title => card.jobTitle.trim().isEmpty
      ? null
      : _line(card.jobTitle.trim(), size: 11.5, color: _soft);

  Widget? _company({double size = 11}) => card.organization.trim().isEmpty
      ? null
      : _line(
          card.organization.trim(),
          size: size,
          weight: FontWeight.w600,
          color: card.color.accent,
          spacing: 0.3,
        );

  /// Under the organization, on up to two lines.
  Widget? _address({TextAlign align = TextAlign.left}) =>
      card.address.trim().isEmpty
      ? null
      : Padding(
          padding: const EdgeInsets.only(top: 2),
          child: _line(
            card.address.trim(),
            size: 10,
            color: _soft,
            align: align,
            maxLines: 2,
          ),
        );

  /// Large text with every line filled in gets smaller instead of running
  /// off the card.
  Widget _fit(double width, Alignment alignment, List<Widget> children) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: alignment.x == 0
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: children,
          ),
        ),
      );

  List<String> get _contacts => [
    for (final text in [card.phone, card.email ?? '', card.website])
      if (text.trim().isNotEmpty) text.trim(),
  ];

  List<Widget> _contactLines({TextAlign align = TextAlign.left}) => [
    for (final text in _contacts)
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: _line(text, size: 10, color: _soft, align: align),
      ),
  ];

  Widget _avatar(double size) => ProfileAvatar(
    name: card.name,
    photo: photo,
    size: size,
    color: card.color.accent,
    textColor: card.color.isDark ? card.color.paper : Colors.white,
  );

  Widget _executive() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _name(22),
                  if (_title != null) ...[const SizedBox(height: 2), _title!],
                ],
              ),
            ),
            if (card.showPhoto) ...[const SizedBox(width: 14), _avatar(50)],
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: _fit(302, Alignment.bottomLeft, [
              ?_company(size: 12),
              ?_address(),
              if (_address() != null && _contacts.isNotEmpty)
                const SizedBox(height: 4),
              ..._contactLines(),
            ]),
          ),
        ),
      ],
    ),
  );

  Widget _centered() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    child: Center(
      child: _fit(302, Alignment.center, [
        if (card.showPhoto) ...[_avatar(46), const SizedBox(height: 8)],
        _name(20, align: TextAlign.center),
        if (_title != null) ...[const SizedBox(height: 1), _title!],
        if (_company() != null) ...[const SizedBox(height: 3), _company()!],
        ?_address(align: TextAlign.center),
        if (_contacts.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: SizedBox(
              width: 26,
              height: 1,
              child: ColoredBox(color: card.color.accent),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _line(_contacts.join('   ·   '), size: 9.5, color: _soft),
          ),
        ],
      ]),
    ),
  );

  Widget _split() => Row(
    children: [
      Container(
        width: 104,
        height: double.infinity,
        padding: const EdgeInsets.all(12),
        color: card.color.isDark
            ? Colors.white.withValues(alpha: 0.07)
            : card.color.accent.withValues(alpha: 0.09),
        child: Center(
          child: card.showPhoto
              ? _avatar(64)
              : Text(
                  profileInitials(card.name),
                  style: cardTextStyle(
                    card.font,
                    TextStyle(
                      color: card.color.accent,
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 18, 20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _fit(208, Alignment.centerLeft, [
              _name(20),
              if (_title != null) ...[const SizedBox(height: 1), _title!],
              if (_company() != null) ...[
                const SizedBox(height: 4),
                _company()!,
              ],
              ?_address(),
              if (_contacts.isNotEmpty) const SizedBox(height: 10),
              ..._contactLines(),
            ]),
          ),
        ),
      ),
    ],
  );

  Widget _minimal() => Padding(
    padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?_company(),
        ?_address(),
        const Spacer(),
        _name(27),
        if (_title != null) ...[const SizedBox(height: 2), _title!],
        if (_contacts.isNotEmpty) ...[
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: _line(_contacts.join('    '), size: 9.5, color: _soft),
          ),
        ],
      ],
    ),
  );
}

/// The back: the ClicksOne logo, in its own colours on light card and in one
/// light ink on dark card, so it is always clear.
class BusinessCardBack extends StatelessWidget {
  const BusinessCardBack({required this.card, super.key});

  final BusinessCard card;

  @override
  Widget build(BuildContext context) {
    final color = card.color;
    return _Stock(
      card: card,
      back: true,
      child: Center(
        child: Semantics(
          image: true,
          label: 'ClicksOne logo',
          child: color.isDark
              ? _logo(color: color.ink)
              // The symbol keeps its purple and pink; the word, white in the
              // file, is printed in the card's ink.
              : Stack(
                  children: [
                    ClipRect(clipper: const _Part(0, _symbol), child: _logo()),
                    ClipRect(
                      clipper: const _Part(_symbol, 1),
                      child: _logo(color: color.ink),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Where the symbol ends and the word starts in the logo file.
  static const _symbol = 0.23;

  Widget _logo({Color? color}) => Image.asset(
    'assets/brand/logo-full.png',
    width: 176,
    color: color,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// Keeps the part of a picture between two shares of its width.
class _Part extends CustomClipper<Rect> {
  const _Part(this.from, this.to);

  final double from;
  final double to;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * from, 0, size.width * to, size.height);

  @override
  bool shouldReclip(_Part old) => old.from != from || old.to != to;
}

/// The paper, its printed detail and its corners, shared by both sides.
class _Stock extends StatelessWidget {
  const _Stock({required this.card, required this.child, this.back = false});

  final BusinessCard card;
  final Widget child;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final color = card.color;
    final radius = BorderRadius.circular(businessCardRadius);
    return FittedBox(
      child: MediaQuery.withNoTextScaling(
        child: DefaultTextStyle(
          style: cardTextStyle(card.font, TextStyle(color: color.ink)),
          child: Container(
            width: businessCardSize.width,
            height: businessCardSize.height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: color.paper, borderRadius: radius),
            foregroundDecoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: color.ink.withValues(alpha: 0.12)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (card.pattern != CardPattern.none) _pattern(),
                if (card.finish == CardFinish.monogram && !back)
                  Positioned(
                    right: -6,
                    bottom: -38,
                    child: ExcludeSemantics(
                      child: Text(
                        profileInitials(card.name),
                        style: cardTextStyle(
                          card.font,
                          TextStyle(
                            color: color.accent.withValues(alpha: 0.13),
                            fontSize: 150,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -6,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (card.finish == CardFinish.band)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(height: 7, color: color.accent),
                  ),
                child,
                if (card.finish == CardFinish.frame)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: color.accent.withValues(alpha: 0.7),
                          width: 0.8,
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pattern() {
    final drawn = CustomPaint(
      painter: CardPatternPainter(
        card.pattern,
        card.color.accent.withValues(alpha: back ? 0.3 : 0.16),
      ),
    );
    if (!back) return drawn;
    // Nothing is printed behind the logo, so it stays clear.
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const RadialGradient(
        radius: 1,
        colors: [Colors.transparent, Colors.transparent, Colors.black],
        stops: [0, 0.48, 0.95],
      ).createShader(rect),
      child: drawn,
    );
  }
}
