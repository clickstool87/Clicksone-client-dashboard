import 'dart:typed_data';

/// Stands in for the browser download when tests run outside a browser.
Future<void> downloadBytes(Uint8List bytes, String name, String mime) =>
    throw UnsupportedError('Downloads are only used on the web.');
