import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:web/web.dart' as web;

import '../models/business_card.dart';

/// Open fonts (SIL Open Font License) from Google Fonts that are close to the
/// phones' own, in regular, semibold and bold. They come from the same server
/// as Flutter's standard web font, and only when a card uses them.
///
/// Modern has none: the standard font, Roboto, is what Android shows too.
const _files = <CardFont, (String, List<String>)>{
  CardFont.humanist: (
    'Nunito Sans',
    [
      '1563a052d1d6552b3b802f10aa4efb3208d7fc91c701b61dbe1edb0548c1c1fa',
      '94bbbb4ad81df4d26a044fcd34bd878ec319798c7f45882f83e19bc6e2ec5228',
      '24cd7544420c66af7de45de56c6d14cbc4bf01c7aaf352666a4669a64acbfc44',
    ],
  ),
  CardFont.classic: (
    'Gelasio',
    [
      'e54c93dd37e3c47763f4aca59167b4f7fb366ab4f1117304b7c9659c49b8ef5d',
      '5929bf4f5f67f925ced7024d61106251d75a70618d50d2bc5d11de25794d16ba',
      'c587c3029f721f613d1609084a955f4297f5ec25126f69b184d2994b825731d3',
    ],
  ),
  CardFont.elegant: (
    'Libre Baskerville',
    [
      'da3c66f8c68b65d31611ad23cc7699924b3525ad8cc0e29cd36e3da5be1c7b23',
      'a5d938872e8449102e12b279162ae64c62d4baa096a52eca8f0969b41bf9fb09',
      '86914ab6f48f701c8f0eeb2665404b36d9a9f4f5123d18779efa529a98c511c3',
    ],
  ),
  // Has no semibold: the bold is used.
  CardFont.condensed: (
    'Roboto Condensed',
    [
      '7580458a2610261a73df8676e738eb2640d45953d64b6ac206aa7fc591755538',
      '4828d8acdd8e41a0230d63f2359c5e243e9d2a3f36149c647f1e6aa3c9e64fe9',
    ],
  ),
};

final _loading = <CardFont, Future<void>>{};

/// [style] in [font]. Text shows in the standard font until it has loaded.
TextStyle cardTextStyle(CardFont font, TextStyle style) {
  final files = _files[font];
  if (files == null) return style;
  _loading[font] ??= _load(files.$1, files.$2);
  return style.copyWith(fontFamily: files.$1);
}

/// Done once the fonts in use have loaded, before a picture is made.
Future<void> cardFontsReady() => Future.wait(_loading.values);

Future<void> _load(String family, List<String> files) async {
  try {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(_fetch('https://fonts.gstatic.com/s/a/$file.ttf'));
    }
    await loader.load();
  } on Object {
    // No internet: the standard font stays.
  }
}

Future<ByteData> _fetch(String url) async {
  final response = await web.window.fetch(url.toJS).toDart;
  if (!response.ok) throw StateError('Font not available');
  return (await response.arrayBuffer().toDart).toDart.asByteData();
}
