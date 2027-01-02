import 'package:flutter/material.dart';

import '../models/business_card.dart';

/// Stands in for the web fonts when tests run outside a browser.
TextStyle cardTextStyle(CardFont font, TextStyle style) =>
    style.copyWith(fontFamily: font.family, fontFamilyFallback: font.fallback);

Future<void> cardFontsReady() async {}
