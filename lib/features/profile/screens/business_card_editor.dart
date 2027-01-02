import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../client/data/client_models.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../data/card_fonts.dart';
import '../data/profile_card_controller.dart';
import '../models/business_card.dart';
import '../widgets/business_card_view.dart';

Future<void> showBusinessCardEditor(
  BuildContext context, {
  required ProfileCardController controller,
  required ClientUser user,
}) => showDialog<void>(
  context: context,
  builder: (_) => BusinessCardEditor(
    controller: controller,
    profileName: user.name,
    profileEmail: user.email,
  ),
);

/// Changes what the card says and how it looks, with the card itself always
/// in view.
class BusinessCardEditor extends StatefulWidget {
  const BusinessCardEditor({
    required this.controller,
    required this.profileName,
    required this.profileEmail,
    super.key,
  });

  final ProfileCardController controller;
  final String profileName;
  final String profileEmail;

  @override
  State<BusinessCardEditor> createState() => _BusinessCardEditorState();
}

class _BusinessCardEditorState extends State<BusinessCardEditor> {
  late final BusinessCard _saved = widget.controller.card;
  late BusinessCard _draft = _saved;
  late final BusinessCard _start = _fill(_saved);
  late final _name = TextEditingController(text: _start.name);
  late final _jobTitle = TextEditingController(text: _start.jobTitle);
  late final _organization = TextEditingController(text: _start.organization);
  late final _address = TextEditingController(text: _start.address);
  late final _email = TextEditingController(text: _start.email);
  late final _phone = TextEditingController(text: _start.phone);
  late final _website = TextEditingController(text: _start.website);
  bool _designing = false;
  bool _saving = false;
  bool _done = false;
  String? _error;

  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  BusinessCard _fill(BusinessCard card) =>
      card.filled(name: widget.profileName, email: widget.profileEmail);

  String? get _emailError {
    final text = _email.text.trim();
    return text.isEmpty || _emailShape.hasMatch(text)
        ? null
        : 'Enter a full email address, or leave it empty.';
  }

  @override
  void dispose() {
    for (final field in [
      _name, _jobTitle, _organization, _address, _email, _phone, _website, //
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  void _edit(BusinessCard card) => setState(() => _draft = card);

  void _readText() {
    final name = _name.text.trim();
    final email = _email.text.trim();
    _edit(
      BusinessCard(
        // The profile's own name and email are not copied, so the card
        // follows the profile.
        name: name == widget.profileName.trim() ? '' : name,
        email: email == widget.profileEmail.trim() ? null : email,
        jobTitle: _jobTitle.text.trim(),
        organization: _organization.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim(),
        website: _website.text.trim(),
        showPhoto: _draft.showPhoto,
        layout: _draft.layout,
        color: _draft.color,
        font: _draft.font,
        finish: _draft.finish,
        pattern: _draft.pattern,
        textSize: _draft.textSize,
      ),
    );
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_emailError != null) {
      setState(() => _designing = false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.saveCard(_draft);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _done = true;
      });
      _closeAfterBuild();
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Your card could not be saved. Please try again.';
      });
    }
  }

  /// The page may close once it has been rebuilt as finished.
  void _closeAfterBuild() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) Navigator.of(context).pop();
  });

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your changes to the card will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            key: const ValueKey('card-discard'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    setState(() => _done = true);
    _closeAfterBuild();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 860 && size.height >= 480;
    final changed = _draft != _saved;
    final preview = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(businessCardRadius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: businessCardSize.aspectRatio,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (_, _) => BusinessCardFront(
            card: _fill(_draft),
            photo: widget.controller.photo,
          ),
        ),
      ),
    );
    final form = Column(
      children: [
        Row(
          children: [
            _tab(colors, 'Details', 'details', selected: !_designing),
            _tab(colors, 'Design', 'design', selected: _designing),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(_designing),
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: _designing ? _design(colors) : _details(colors),
          ),
        ),
      ],
    );
    return PopScope(
      canPop: _done || (!changed && !_saving),
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_saving) _confirmLeave();
      },
      child: Dialog(
        key: const ValueKey('card-editor'),
        insetPadding: EdgeInsets.symmetric(
          horizontal: wide ? 40 : 12,
          vertical: wide ? 24 : 12,
        ),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: wide ? 940 : 520,
            maxHeight: 680,
          ),
          child: Column(
            children: [
              _bar(colors, changed: changed),
              if (_error case final error?)
                Container(
                  key: const ValueKey('card-save-error'),
                  width: double.infinity,
                  color: colors.danger.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                  child: Text(error, style: TextStyle(color: colors.danger)),
                ),
              Expanded(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ColoredBox(
                              color: colors.background,
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Center(child: preview),
                              ),
                            ),
                          ),
                          SizedBox(width: 460, child: form),
                        ],
                      )
                    : Column(
                        children: [
                          Container(
                            width: double.infinity,
                            height: (size.height * 0.24).clamp(110.0, 200.0),
                            color: colors.background,
                            padding: const EdgeInsets.all(14),
                            alignment: Alignment.center,
                            child: preview,
                          ),
                          Expanded(child: form),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(AppColors colors, {required bool changed}) => Container(
    padding: const EdgeInsets.fromLTRB(24, 10, 16, 10),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: colors.border)),
    ),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Edit card',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(
          key: const ValueKey('card-cancel'),
          onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('card-save'),
          onPressed: changed && !_saving ? _save : null,
          child: Text(_saving ? 'Saving' : 'Save'),
        ),
      ],
    ),
  );

  Widget _tab(
    AppColors colors,
    String label,
    String key, {
    required bool selected,
  }) => Expanded(
    child: Semantics(
      selected: selected,
      child: Material(
        color: colors.surface,
        child: InkWell(
          key: ValueKey('card-tab-$key'),
          onTap: () => setState(() => _designing = key == 'design'),
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: colors.text.withValues(alpha: 0.08)),
                bottom: BorderSide(
                  color: selected
                      ? colors.accentText
                      : colors.text.withValues(alpha: 0.08),
                  width: selected ? 2 : 1,
                ),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? colors.accentText : colors.mutedText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _details(AppColors colors) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      children: [
        _field('card-name', 'Name', AppIcons.profile, _name),
        _field('card-job-title', 'Job title', AppIcons.jobTitle, _jobTitle),
        _field(
          'card-organization',
          'Organization',
          AppIcons.organization,
          _organization,
        ),
        _field(
          'card-address',
          'Address',
          AppIcons.location,
          _address,
          maxLength: BusinessCard.maxAddress,
        ),
        _field(
          'card-phone',
          'Phone',
          AppIcons.phone,
          _phone,
          keyboard: TextInputType.phone,
        ),
        _field(
          'card-email',
          'Email',
          AppIcons.email,
          _email,
          keyboard: TextInputType.emailAddress,
          error: _emailError,
        ),
        _field(
          'card-website',
          'Website',
          AppIcons.web,
          _website,
          keyboard: TextInputType.url,
        ),
        SwitchListTile.adaptive(
          key: const ValueKey('card-show-photo'),
          contentPadding: EdgeInsets.zero,
          activeTrackColor: colors.primary,
          title: Text(
            'Show photo on card',
            style: TextStyle(color: colors.text, fontSize: 15),
          ),
          value: _draft.showPhoto,
          onChanged: (value) => _edit(_draft.copyWith(showPhoto: value)),
        ),
      ],
    ),
  );

  Widget _field(
    String key,
    String label,
    IconData icon,
    TextEditingController controller, {
    TextInputType? keyboard,
    String? error,
    int maxLength = BusinessCard.maxText,
  }) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        key: ValueKey(key),
        controller: controller,
        onChanged: (_) => _readText(),
        keyboardType: keyboard,
        autocorrect: false,
        textCapitalization: keyboard == null
            ? TextCapitalization.words
            : TextCapitalization.none,
        textInputAction: TextInputAction.next,
        inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
        style: TextStyle(color: colors.text, fontSize: 15),
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          filled: false,
          prefixIcon: Icon(icon, size: 19, color: colors.mutedText),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colors.text.withValues(alpha: 0.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colors.accentText, width: 1.6),
          ),
        ),
      ),
    );
  }

  Widget _design(AppColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _section('Color', _draft.color.label, [
        for (final color in CardColor.values)
          _Option(
            key: ValueKey('card-color-${color.name}'),
            label: color.label,
            showLabel: false,
            selected: color == _draft.color,
            onTap: () => _edit(_draft.copyWith(color: color)),
            child: SizedBox(
              width: 46,
              height: 46,
              child: ColoredBox(
                color: color.paper,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(height: 11, color: color.accent),
                ),
              ),
            ),
          ),
      ]),
      _section('Layout', _draft.layout.label, [
        for (final layout in CardLayout.values)
          _preview(
            layout.name,
            layout.label,
            _draft.copyWith(layout: layout),
            selected: layout == _draft.layout,
          ),
      ]),
      _section('Typeface', _draft.font.label, [
        for (final font in CardFont.values)
          _Option(
            key: ValueKey('card-font-${font.name}'),
            label: font.label,
            selected: font == _draft.font,
            onTap: () => _edit(_draft.copyWith(font: font)),
            child: SizedBox(
              width: 76,
              height: 54,
              child: Center(
                child: Text(
                  'Aa',
                  style: cardTextStyle(
                    font,
                    TextStyle(color: colors.text, fontSize: 24),
                  ),
                ),
              ),
            ),
          ),
      ]),
      _section('Text size', _draft.textSize.label, [
        for (final size in const [
          CardTextSize.small,
          CardTextSize.medium,
          CardTextSize.large,
        ])
          _Option(
            key: ValueKey('card-size-${size.name}'),
            label: size.label,
            selected: size == _draft.textSize,
            onTap: () => _edit(_draft.copyWith(textSize: size)),
            child: SizedBox(
              width: 76,
              height: 54,
              child: Center(
                child: Text(
                  'Aa',
                  textScaler: TextScaler.noScaling,
                  style: cardTextStyle(
                    _draft.font,
                    TextStyle(
                      color: colors.text,
                      fontSize: switch (size) {
                        CardTextSize.small => 16,
                        CardTextSize.medium => 22,
                        CardTextSize.large => 29,
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
      _section('Pattern', _draft.pattern.label, [
        for (final pattern in CardPattern.values)
          _preview(
            'pattern-${pattern.name}',
            pattern.label,
            _draft.copyWith(pattern: pattern),
            selected: pattern == _draft.pattern,
          ),
      ]),
      _section('Finish', _draft.finish.label, [
        for (final finish in CardFinish.values)
          _preview(
            finish.name,
            finish.label,
            _draft.copyWith(finish: finish),
            selected: finish == _draft.finish,
          ),
      ]),
    ],
  );

  Widget _section(String title, String value, List<Widget> options) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(color: colors.mutedText, fontSize: 13),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          child: Wrap(spacing: 8, runSpacing: 10, children: options),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  Widget _preview(
    String key,
    String label,
    BusinessCard card, {
    required bool selected,
  }) => _Option(
    key: ValueKey('card-option-$key'),
    label: label,
    selected: selected,
    onTap: () => _edit(card),
    child: SizedBox(
      width: 126,
      height: 72,
      child: BusinessCardFront(
        card: _fill(card),
        photo: widget.controller.photo,
      ),
    ),
  );
}

/// One choice, with an outline around the chosen one.
class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    this.showLabel = true,
    super.key,
  });

  final String label;
  final bool showLabel;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: selected ? colors.accentText : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: colors.text.withValues(alpha: 0.15),
                  ),
                ),
                child: child,
              ),
            ),
            if (showLabel) ...[
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? colors.accentText : colors.mutedText,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
