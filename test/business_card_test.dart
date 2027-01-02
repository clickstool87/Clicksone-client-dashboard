import 'dart:convert';
import 'dart:typed_data';

import 'package:clicksone_client_dashboard/app/theme.dart';
import 'package:clicksone_client_dashboard/client/client_app.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/features/profile/data/profile_card_controller.dart';
import 'package:clicksone_client_dashboard/features/profile/models/business_card.dart';
import 'package:clicksone_client_dashboard/features/profile/models/loyalty.dart';
import 'package:clicksone_client_dashboard/features/profile/screens/business_card_dialog.dart';
import 'package:clicksone_client_dashboard/features/profile/widgets/profile_photo_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9'
  'awAAAABJRU5ErkJggg==',
);

Finder _key(String key) => find.byKey(ValueKey(key));

void _window(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(
  WidgetTester tester,
  ClientRepository repository, {
  Size size = const Size(1440, 1000),
}) async {
  _window(tester, size);
  await tester.pumpWidget(
    ClientApp(
      auth: DemoClientAuth(loggedIn: true),
      repositoryFor: (_) => repository,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _Failing extends DemoClientRepository {
  _Failing(this.error);

  Object? error;

  @override
  Stream<BusinessCard?> businessCard() =>
      error == null ? super.businessCard() : Stream.error(error!);
}

void main() {
  group('Firestore, shared with the mobile app', () {
    test('the card is kept where and how the app keeps it', () async {
      final db = FakeFirebaseFirestore();
      final repository = FirestoreClientRepository(db, 'c1');
      const card = BusinessCard(
        jobTitle: 'Owner',
        organization: 'Sweet Bakery',
        address: '1 Main Street',
        layout: CardLayout.split,
        color: CardColor.navy,
      );
      await repository.saveBusinessCard(card);
      final saved = await db.doc('users/c1/profileCard/design').get();
      // Exactly the fields the database rules allow; no email of its own.
      expect(saved.data()!.keys.toSet(), {
        'name', 'jobTitle', 'organization', 'address', 'phone', 'website', //
        'showPhoto', 'layout', 'color', 'font', 'finish', 'pattern',
        'textSize', 'updatedAt',
      });
      expect(saved['layout'], 'split');
      expect(await repository.businessCard().first, card);
    });

    test('a card made on the phone shows here, and live', () async {
      final db = FakeFirebaseFirestore();
      final doc = db.doc('users/c1/profileCard/design');
      await doc.set({
        'name': 'Sara M',
        'email': '',
        'color': 'burgundy',
        'layout': 'from-a-newer-app',
      });
      final cards = FirestoreClientRepository(db, 'c1').businessCard();
      final seen = <BusinessCard?>[];
      final listening = cards.listen(seen.add);
      await pumpEventQueue();
      expect(seen.last!.name, 'Sara M');
      expect(seen.last!.email, '');
      expect(seen.last!.color, CardColor.burgundy);
      expect(seen.last!.layout, CardLayout.executive);
      await doc.update({'name': 'Sara Malik'});
      await pumpEventQueue();
      expect(seen.last!.name, 'Sara Malik');
      await listening.cancel();
    });

    test('the picture is saved as bytes and can be removed', () async {
      final db = FakeFirebaseFirestore();
      final repository = FirestoreClientRepository(db, 'c1');
      await repository.saveProfilePhoto(_png);
      final doc = db.doc('users/c1/profileCard/photo');
      expect(((await doc.get())['data'] as Blob).bytes, _png);
      expect(await repository.profilePhoto().first, _png);
      await repository.saveProfilePhoto(null);
      expect((await doc.get()).exists, isFalse);
      expect(await repository.profilePhoto().first, isNull);
    });
  });

  test(
    'One account on two devices: a change on either shows on both',
    () async {
      final db = FakeFirebaseFirestore();
      final app = ProfileCardController(FirestoreClientRepository(db, 'c1'));
      final web = ProfileCardController(FirestoreClientRepository(db, 'c1'));
      final other = ProfileCardController(FirestoreClientRepository(db, 'c2'));
      for (final controller in [app, web, other]) {
        controller.addListener(() {});
        addTearDown(controller.dispose);
      }
      await pumpEventQueue();

      await app.savePhoto(_png);
      await pumpEventQueue();
      expect(web.photo, _png);
      await web.saveCard(const BusinessCard(organization: 'Sweet Bakery'));
      await pumpEventQueue();
      expect(app.card.organization, 'Sweet Bakery');
      expect(app.photo, _png);

      await web.savePhoto(null);
      await pumpEventQueue();
      expect(app.photo, isNull);
      expect(other.photo, isNull);
      expect(other.card, const BusinessCard());
    },
  );

  group('Loyalty', () {
    test('a point for each completed order, and the 11th is free', () {
      expect(const LoyaltyPoints(0).points, 0);
      expect(const LoyaltyPoints(9).message, contains('1 more order '));
      expect(const LoyaltyPoints(10).freeOrderReady, isTrue);
      expect(const LoyaltyPoints(11).points, 0);
      expect(const LoyaltyPoints(13).points, 2);
    });

    testWidgets('points come from the client\'s own orders', (tester) async {
      final repository = DemoClientRepository();
      await _open(tester, repository);
      expect(find.text('1 of 10'), findsOneWidget);
      expect(_key('loyalty-filled-0'), findsOneWidget);
      expect(_key('loyalty-empty-1'), findsOneWidget);

      // The team delivers and the client accepts: the next stamp fills.
      final order = (await repository.orders().first).firstWhere(
        (o) => o.status == OrderStatus.inProgress,
      );
      await repository.acceptDelivery(order);
      await tester.pumpAndSettle();
      expect(find.text('2 of 10'), findsOneWidget);
    });
  });

  testWidgets('The card opens with the client\'s own name and email', (
    tester,
  ) async {
    await _open(tester, DemoClientRepository());
    await _tap(tester, _key('card-open'));
    final dialog = _key('card-dialog');
    expect(
      find.descendant(of: dialog, matching: find.text('Sara Malik')),
      findsWidgets,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('sara@example.com')),
      findsWidgets,
    );
    expect(_key('card-front'), findsOneWidget);
    await tester.tap(_key('card-front'));
    await tester.pumpAndSettle();
    expect(_key('card-back'), findsOneWidget);
    await _tap(tester, _key('card-close'));
    expect(dialog, findsNothing);
  });

  testWidgets('The name menu opens the card too', (tester) async {
    await _open(tester, DemoClientRepository());
    await tester.tap(_key('client-menu'));
    await tester.pumpAndSettle();
    await tester.tap(_key('client-business-card'));
    await tester.pumpAndSettle();
    expect(_key('card-dialog'), findsOneWidget);
  });

  testWidgets('Edit: details and design are saved', (tester) async {
    final repository = DemoClientRepository();
    await _open(tester, repository);
    await _tap(tester, _key('card-panel-edit'));
    expect(tester.widget<FilledButton>(_key('card-save')).onPressed, isNull);
    await tester.enterText(_key('card-organization'), 'Sweet Bakery');
    await tester.enterText(_key('card-address'), '1 Main Street');
    await _tap(tester, _key('card-tab-design'));
    await _tap(tester, _key('card-color-navy'));
    await _tap(tester, _key('card-option-split'));
    await _tap(tester, _key('card-font-classic'));
    await _tap(tester, _key('card-size-large'));
    await _tap(tester, _key('card-option-pattern-dots'));
    await _tap(tester, _key('card-option-frame'));
    await _tap(tester, _key('card-save'));
    expect(_key('card-editor'), findsNothing);
    expect(
      repository.savedCard,
      // The name and email stay empty, so the card follows the profile.
      const BusinessCard(
        organization: 'Sweet Bakery',
        address: '1 Main Street',
        color: CardColor.navy,
        layout: CardLayout.split,
        font: CardFont.classic,
        textSize: CardTextSize.large,
        pattern: CardPattern.dots,
        finish: CardFinish.frame,
      ),
    );
  });

  testWidgets('Edit: a wrong email is not saved', (tester) async {
    final repository = DemoClientRepository();
    await _open(tester, repository);
    await _tap(tester, _key('card-panel-edit'));
    await tester.enterText(_key('card-email'), 'sara@');
    await _tap(tester, _key('card-save'));
    expect(_key('card-editor'), findsOneWidget);
    expect(repository.savedCard, isNull);
  });

  testWidgets('Edit: a failed save says so and keeps the changes', (
    tester,
  ) async {
    final repository = DemoClientRepository()..profileError = Exception('no');
    await _open(tester, repository);
    await _tap(tester, _key('card-panel-edit'));
    await tester.enterText(_key('card-phone'), '0300 1234567');
    await _tap(tester, _key('card-save'));
    expect(_key('card-save-error'), findsOneWidget);
    expect(find.text('0300 1234567'), findsWidgets);
    repository.profileError = null;
    await _tap(tester, _key('card-save'));
    expect(_key('card-editor'), findsNothing);
    expect(repository.savedCard!.phone, '0300 1234567');
  });

  testWidgets('Edit: leaving with changes asks first', (tester) async {
    final repository = DemoClientRepository();
    await _open(tester, repository);
    await _tap(tester, _key('card-panel-edit'));
    await tester.enterText(_key('card-job-title'), 'Owner');
    await _tap(tester, _key('card-cancel'));
    expect(find.text('Discard changes?'), findsOneWidget);
    await _tap(tester, _key('card-discard'));
    expect(_key('card-editor'), findsNothing);
    expect(repository.savedCard, isNull);
  });

  testWidgets('A card that did not load cannot be overwritten', (tester) async {
    final repository = _Failing(Exception('offline'));
    await _open(tester, repository);
    expect(_key('card-panel-edit'), findsNothing);
    repository
      ..error = null
      ..savedCard = const BusinessCard(name: 'Older card');
    await _tap(tester, _key('card-retry'));
    expect(_key('card-panel-edit'), findsOneWidget);
    expect(find.text('Older card'), findsOneWidget);
  });

  testWidgets('Before the database rules are live the card still shows', (
    tester,
  ) async {
    await _open(
      tester,
      _Failing(FirebaseException(plugin: 'x', code: 'permission-denied')),
    );
    expect(_key('card-open'), findsOneWidget);
  });

  testWidgets('Contact and picture files are offered', (tester) async {
    _window(tester, const Size(1200, 900));
    final files = <String, Uint8List>{};
    final controller = ProfileCardController(DemoClientRepository());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ClicksoneTheme.light,
        home: Scaffold(
          body: BusinessCardDialog(
            controller: controller,
            user: DemoClientAuth.user,
            download: (bytes, name, _) async => files[name] = bytes,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, _key('card-save-contact'));
    final contact = utf8.decode(files['contact.vcf']!);
    expect(contact, contains('FN:Sara Malik'));
    expect(contact, contains('EMAIL;TYPE=WORK:sara@example.com'));
    expect(_key('card-message'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(_key('card-save-image'));
      for (var i = 0; i < 40 && files.length < 2; i++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(files['business-card.png']!.take(4), [0x89, 0x50, 0x4E, 0x47]);
  });

  testWidgets('Profile picture: upload, show and remove', (tester) async {
    final repository = DemoClientRepository();
    final controller = ProfileCardController(repository);
    addTearDown(controller.dispose);
    Uint8List? chosen = _png;
    await tester.pumpWidget(
      MaterialApp(
        theme: ClicksoneTheme.light,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (_, _) => EditableAvatar(
              controller: controller,
              name: 'Sara Malik',
              pick: () async => chosen,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SM'), findsOneWidget);

    Future<void> upload() async {
      await tester.tap(_key('photo-menu'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(_key('photo-upload'));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    }

    await upload();
    expect(repository.savedPhoto, _png);
    expect(_key('profile-photo'), findsOneWidget);

    // Not a picture: the old one stays.
    chosen = Uint8List.fromList([1, 2, 3]);
    await upload();
    expect(repository.savedPhoto, _png);
    expect(find.textContaining('could not be used'), findsOneWidget);

    await tester.tap(_key('photo-menu'));
    await tester.pumpAndSettle();
    await tester.tap(_key('photo-remove'));
    await tester.pumpAndSettle();
    expect(repository.savedPhoto, isNull);
    expect(find.text('SM'), findsOneWidget);
  });

  for (final size in const [Size(360, 740), Size(820, 700), Size(1440, 620)]) {
    testWidgets('Everything fits at ${size.width.toInt()} px', (tester) async {
      final repository = DemoClientRepository()
        ..savedCard = BusinessCard(
          name: 'A very long name ' * 4,
          jobTitle: 'Title ' * 12,
          organization: 'Organization ' * 6,
          address: 'Long address line ' * 6,
          phone: '0300 1234567',
          website: 'https://example.com/a/long/address',
          textSize: CardTextSize.large,
        );
      await _open(tester, repository, size: size);
      await _tap(tester, _key('card-open'));
      expect(_key('card-dialog'), findsOneWidget);
      await _tap(tester, _key('card-edit'));
      await _tap(tester, _key('card-tab-design'));
      for (final layout in CardLayout.values) {
        await _tap(tester, _key('card-option-${layout.name}'));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
