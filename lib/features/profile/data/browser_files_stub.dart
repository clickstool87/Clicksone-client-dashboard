import 'dart:typed_data';

// Stands in for the browser when tests run outside one.

Future<Uint8List> profileJpeg(Uint8List picture) async => picture;

bool get canShareFiles => false;

Future<void> shareFile(Uint8List bytes, String name, String mime) =>
    throw UnsupportedError('Sharing is only used on the web.');
