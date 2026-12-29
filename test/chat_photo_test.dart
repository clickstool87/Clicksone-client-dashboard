import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:clicksone_client_dashboard/app/theme.dart';
import 'package:clicksone_client_dashboard/features/messages/models/conversation.dart';
import 'package:clicksone_client_dashboard/features/messages/widgets/chat_attachment_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_client_dashboard/client/data/client_models.dart'
    show ClientChat, ClientNotice;
import 'client_dashboard_test.dart' show openDashboard;

/// A real PNG of the given size.
Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF00AA66),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  test('Photos keep their shape and are never enlarged', () {
    expect(chatPhotoSize(const Size(1600, 900)), const Size(340, 191.25));
    expect(chatPhotoSize(const Size(1000, 1000)), const Size(340, 340));
    final tall = chatPhotoSize(const Size(900, 1600));
    expect(tall.height, 380);
    expect(tall.width / tall.height, closeTo(900 / 1600, 0.001));
    expect(chatPhotoSize(const Size(200, 150)), const Size(200, 150));
    // Room for the download button on tiny and very thin pictures.
    expect(chatPhotoSize(const Size(16, 16)), const Size(110, 56));
    expect(chatPhotoSize(const Size(4000, 100)), const Size(340, 56));
    // Narrow screens.
    expect(
      chatPhotoSize(const Size(1600, 900), maxWidth: 240),
      const Size(240, 135),
    );
  });

  testWidgets('The whole photo shows, in its own shape', (tester) async {
    final bytes = (await tester.runAsync(() => _png(1600, 900)))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ChatPhoto(
              attachment: MessageAttachment(
                id: 'shape',
                name: 'a.png',
                mime: 'image/png',
                size: bytes.length,
                parts: 1,
                isImage: true,
              ),
              load: () async => bytes,
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final size = tester.getSize(find.byType(ChatPhoto));
    expect(size.width / size.height, closeTo(1600 / 900, 0.02));
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.scaleDown);
    expect(find.byTooltip('Download'), findsNothing);
    expect(find.byKey(const ValueKey('save-shape')), findsNothing);
    await tester.tap(find.byType(ChatPhoto));
    await _settle(tester);
    expect(find.byKey(const ValueKey('viewer-save')), findsOneWidget);
  });

  testWidgets('A photo that fails to load can be retried', (tester) async {
    final bytes = (await tester.runAsync(() => _png(300, 200)))!;
    var tries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatPhoto(
            attachment: const MessageAttachment(
              id: 'retry',
              name: 'a.png',
              mime: 'image/png',
              size: 10,
              parts: 1,
              isImage: true,
            ),
            load: () async => tries++ == 0 ? throw StateError('x') : bytes,
          ),
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('Could not load. Tap to retry.'));
    await _settle(tester);
    expect(tries, 2);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('In the chat a photo has no purple bubble; text keeps it', (
    tester,
  ) async {
    final bytes = (await tester.runAsync(() => _png(800, 600)))!;
    final repository = await openDashboard(tester);
    final chat = (await repository.chats().first).first;
    await repository.sendAttachment(
      chat.id,
      name: 'a.png',
      mime: 'image/png',
      bytes: bytes,
      isImage: true,
    );
    await _settle(tester);
    expect(find.byType(ChatPhoto), findsOneWidget);
    bool purple(Widget w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).color == ClicksoneColors.purple;
    expect(
      find.ancestor(
        of: find.byType(ChatPhoto),
        matching: find.byWidgetPredicate(purple),
      ),
      findsNothing,
    );
    expect(find.byWidgetPredicate(purple), findsWidgets);
  });

  testWidgets('The header shows the official logo at every width', (
    tester,
  ) async {
    await openDashboard(tester);
    for (final width in [1440.0, 820.0, 360.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      final logo = tester.widget<Image>(
        find.byKey(const ValueKey('header-logo')),
      );
      expect(
        (logo.image as AssetImage).assetName,
        'assets/brand/clicksone-wordmark.png',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('header-logo'))),
        const Size(141, 36),
      );
      expect(tester.takeException(), isNull);
    }
  });

  test('Saved chats and notices show the corrected team name', () {
    String title(String? saved) =>
        ClientChat.fromMap('c', {'title': ?saved}).title;
    expect(title(null), 'ClicksOne Team');
    expect(title('Clicks Team'), 'ClicksOne Team');
    // Only the exact old default: anything else is someone's own title.
    expect(title('Logo for Clicks Team'), 'Logo for Clicks Team');

    ClientNotice notice(String type) => ClientNotice.fromMap('n', {
      'type': type,
      'title': 'New reply from Clicks Team',
      'body': 'The Clicks Team is working on it.',
    });
    expect(notice('message').title, 'New reply from ClicksOne Team');
    expect(notice('order').body, 'The ClicksOne Team is working on it.');
    // A message notice quotes the chat, so its text stays as written.
    expect(notice('message').body, 'The Clicks Team is working on it.');
  });
}
