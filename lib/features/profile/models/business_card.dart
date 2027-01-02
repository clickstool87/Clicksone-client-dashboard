import 'package:flutter/material.dart';

// Same fields and values as the mobile app's
// lib/features/profile/models/business_card.dart: both read and write the
// same Firestore document, so change them together.

/// Where things sit on the front of the card.
enum CardLayout {
  executive('Executive'),
  centered('Centered'),
  split('Split'),
  minimal('Minimal');

  const CardLayout(this.label);
  final String label;
}

/// The detail printed on the card.
enum CardFinish {
  plain('Plain'),
  frame('Fine frame'),
  band('Accent band'),
  monogram('Monogram');

  const CardFinish(this.label);
  final String label;
}

/// A quiet pattern printed over the whole card.
enum CardPattern {
  none('None'),
  lines('Lines'),
  dots('Dots'),
  waves('Waves');

  const CardPattern(this.label);
  final String label;
}

/// How large the text is printed. The first is the default.
enum CardTextSize {
  medium('Medium', 1),
  small('Small', 0.88),
  large('Large', 1.15);

  const CardTextSize(this.label, this.scale);
  final String label;
  final double scale;
}

/// Card stocks: a paper colour, its ink and one quiet accent.
enum CardColor {
  porcelain(
    'Porcelain',
    Color(0xFFFFFFFF),
    Color(0xFF1D2226),
    Color(0xFF4B2AA8),
  ),
  ivory('Ivory', Color(0xFFF8F4EA), Color(0xFF2B2620), Color(0xFF85622A)),
  stone('Stone', Color(0xFFE4E3DF), Color(0xFF23272B), Color(0xFF47535E)),
  indigo('ClicksOne', Color(0xFF24124F), Color(0xFFFFFFFF), Color(0xFFC3B3F2)),
  navy('Navy', Color(0xFF14243B), Color(0xFFFFFFFF), Color(0xFFD0AF70)),
  charcoal('Charcoal', Color(0xFF24272B), Color(0xFFF6F6F4), Color(0xFFB4BBC3)),
  evergreen(
    'Evergreen',
    Color(0xFF17362D),
    Color(0xFFF7F5EC),
    Color(0xFFCBBE92),
  ),
  burgundy('Burgundy', Color(0xFF4A1826), Color(0xFFFBF3EE), Color(0xFFDDB596));

  const CardColor(this.label, this.paper, this.ink, this.accent);

  final String label;
  final Color paper;
  final Color ink;
  final Color accent;

  bool get isDark => paper.computeLuminance() < 0.3;

  /// The side of the card: its paper, a little darker or lighter.
  Color get edge =>
      Color.lerp(paper, isDark ? Colors.white : Colors.black, 0.2)!;
}

/// Typefaces, with the names the mobile app uses. A browser cannot use the
/// phone's fonts, so the web shows a close match (see `card_fonts_web.dart`).
enum CardFont {
  modern('Modern', 'Helvetica Neue', ['Roboto', 'sans-serif']),
  humanist('Humanist', 'Avenir Next', ['sans-serif-medium', 'sans-serif']),
  classic('Classic', 'Georgia', ['serif']),
  elegant('Elegant', 'Baskerville', ['serif']),
  condensed('Condensed', 'Avenir Next Condensed', [
    'sans-serif-condensed',
    'sans-serif',
  ]);

  const CardFont(this.label, this.family, this.fallback);

  final String label;
  final String family;
  final List<String> fallback;
}

/// A client's business card: what it says and how it looks.
@immutable
class BusinessCard {
  const BusinessCard({
    this.name = '',
    this.jobTitle = '',
    this.organization = '',
    this.address = '',
    this.email,
    this.phone = '',
    this.website = '',
    this.showPhoto = true,
    this.layout = CardLayout.executive,
    this.color = CardColor.porcelain,
    this.font = CardFont.modern,
    this.finish = CardFinish.plain,
    this.pattern = CardPattern.none,
    this.textSize = CardTextSize.medium,
  });

  /// Longest text the card (and the database rules) accept.
  static const maxText = 80;
  static const maxAddress = 120;

  /// Empty means the profile's own name.
  final String name;
  final String jobTitle;
  final String organization;

  /// Printed under the organization.
  final String address;

  /// Null means the profile's own email; empty leaves it off the card.
  final String? email;
  final String phone;
  final String website;
  final bool showPhoto;
  final CardLayout layout;
  final CardColor color;
  final CardFont font;
  final CardFinish finish;
  final CardPattern pattern;
  final CardTextSize textSize;

  /// The card with the profile's name and email where it has none of its
  /// own: what is shown, shared and put in the QR code.
  BusinessCard filled({required String name, required String email}) =>
      copyWith(
        name: this.name.trim().isEmpty ? name.trim() : this.name.trim(),
        email: (this.email ?? email).trim(),
      );

  BusinessCard copyWith({
    String? name,
    String? jobTitle,
    String? organization,
    String? address,
    String? email,
    String? phone,
    String? website,
    bool? showPhoto,
    CardLayout? layout,
    CardColor? color,
    CardFont? font,
    CardFinish? finish,
    CardPattern? pattern,
    CardTextSize? textSize,
  }) => BusinessCard(
    name: name ?? this.name,
    jobTitle: jobTitle ?? this.jobTitle,
    organization: organization ?? this.organization,
    address: address ?? this.address,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    website: website ?? this.website,
    showPhoto: showPhoto ?? this.showPhoto,
    layout: layout ?? this.layout,
    color: color ?? this.color,
    font: font ?? this.font,
    finish: finish ?? this.finish,
    pattern: pattern ?? this.pattern,
    textSize: textSize ?? this.textSize,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'jobTitle': jobTitle,
    'organization': organization,
    'address': address,
    'email': ?email,
    'phone': phone,
    'website': website,
    'showPhoto': showPhoto,
    'layout': layout.name,
    'color': color.name,
    'font': font.name,
    'finish': finish.name,
    'pattern': pattern.name,
    'textSize': textSize.name,
  };

  /// Unknown or missing values (an older or newer app) use the defaults.
  factory BusinessCard.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key] is String ? json[key] as String : '';
    T pick<T extends Enum>(List<T> values, String key) =>
        values.where((v) => v.name == json[key]).firstOrNull ?? values.first;
    return BusinessCard(
      name: text('name'),
      jobTitle: text('jobTitle'),
      organization: text('organization'),
      address: text('address'),
      email: json['email'] is String ? json['email'] as String : null,
      phone: text('phone'),
      website: text('website'),
      showPhoto: json['showPhoto'] != false,
      layout: pick(CardLayout.values, 'layout'),
      color: pick(CardColor.values, 'color'),
      font: pick(CardFont.values, 'font'),
      finish: pick(CardFinish.values, 'finish'),
      pattern: pick(CardPattern.values, 'pattern'),
      textSize: pick(CardTextSize.values, 'textSize'),
    );
  }

  /// The card as a contact (vCard 3.0), which phones offer to save when they
  /// scan the QR code or open the shared file.
  String toVCard() {
    String clean(String text) => text
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(',', r'\,')
        .replaceAll(';', r'\;');
    final words = name.trim().split(RegExp(r'\s+'));
    final last = words.length > 1 ? words.removeLast() : '';
    final mail = email?.trim() ?? '';
    final site = website.trim();
    return [
      'BEGIN:VCARD',
      'VERSION:3.0',
      'N:${clean(last)};${clean(words.join(' '))};;;',
      'FN:${clean(name)}',
      if (organization.trim().isNotEmpty) 'ORG:${clean(organization)}',
      if (jobTitle.trim().isNotEmpty) 'TITLE:${clean(jobTitle)}',
      if (address.trim().isNotEmpty) 'ADR;TYPE=WORK:;;${clean(address)};;;;',
      if (phone.trim().isNotEmpty) 'TEL;TYPE=WORK,VOICE:${clean(phone)}',
      if (mail.isNotEmpty) 'EMAIL;TYPE=WORK:${clean(mail)}',
      if (site.isNotEmpty)
        'URL:${site.contains('://') ? site : 'https://$site'}',
      'END:VCARD',
      '',
    ].join('\r\n');
  }

  List<Object?> get _values => [
    name, jobTitle, organization, address, email, phone, website, showPhoto, //
    layout, color, font, finish, pattern, textSize,
  ];

  @override
  bool operator ==(Object other) {
    if (other is! BusinessCard) return false;
    final mine = _values, theirs = other._values;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_values);
}
