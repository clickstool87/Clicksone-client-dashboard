import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Longest side of a profile picture, the same as in the mobile app.
const _maxSide = 640;

/// [picture] as a small JPEG, which the mobile app can show too. Drawing it
/// again also leaves out the location and camera details. Throws when the
/// browser cannot read the file as a picture.
Future<Uint8List> profileJpeg(Uint8List picture) async {
  final image = await web.window
      .createImageBitmap(web.Blob([picture.toJS].toJS))
      .toDart;
  final scale = math.min(1, _maxSide / math.max(image.width, image.height));
  final canvas = web.HTMLCanvasElement()
    ..width = math.max(1, (image.width * scale).round())
    ..height = math.max(1, (image.height * scale).round());
  final pen = canvas.getContext('2d')! as web.CanvasRenderingContext2D
    // JPEG has no see-through parts.
    ..fillStyle = '#ffffff'.toJS
    ..fillRect(0, 0, canvas.width, canvas.height)
    ..imageSmoothingQuality = 'high';
  pen.drawImage(image, 0, 0, canvas.width, canvas.height);
  image.close();
  final base64 = canvas.toDataURL('image/jpeg', 0.85.toJS);
  return UriData.parse(base64).contentAsBytes();
}

web.ShareData _shareData(Uint8List bytes, String name, String mime) =>
    web.ShareData(
      files: [
        web.File([bytes.toJS].toJS, name, web.FilePropertyBag(type: mime)),
      ].toJS,
    );

/// Whether this browser can hand a picture to other apps.
bool get canShareFiles {
  final navigator = web.window.navigator;
  return (navigator as JSObject).has('canShare') &&
      navigator.canShare(_shareData(Uint8List(1), 'card.png', 'image/png'));
}

/// Opens the browser's own share window. Closing it is not an error.
Future<void> shareFile(Uint8List bytes, String name, String mime) async {
  try {
    await web.window.navigator.share(_shareData(bytes, name, mime)).toDart;
  } on Object catch (error) {
    if (!'$error'.contains('AbortError')) rethrow;
  }
}
