import 'package:clicksone_client_dashboard/app/theme_storage.dart';
import 'package:clicksone_client_dashboard/app/theme.dart';
import 'package:clicksone_client_dashboard/client/client_app.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:clicksone_client_dashboard/client/screens/reply_presentation.dart';
import 'package:clicksone_client_dashboard/client/screens/inbox_section.dart';
import 'package:clicksone_client_dashboard/client/screens/client_widgets.dart';
import 'package:clicksone_client_dashboard/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/midnight_fixture.dart';

const toggle = ValueKey('client-theme-toggle');
const greeting = ValueKey('profile-greeting');

void main() {
  tearDown(() => saveDarkTheme(false));

  Future<void> launch(
    WidgetTester tester,
    double width, {
    bool media = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 940);
    addTearDown(tester.view.reset);
    final repo = MidnightDemoRepository(showMedia: media);
    await tester.pumpWidget(
      ClientApp(auth: MidnightDemoAuth(), repositoryFor: (_) => repo),
    );
    if (media) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 500));
    } else {
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'Theme toggles without losing chat draft, persists, and keeps its profile gradient',
    (tester) async {
      saveDarkTheme(false);
      await launch(tester, 1440);
      final button = find.byKey(toggle);
      final bell = find.byKey(const ValueKey('client-bell'));
      final profile = find.byKey(greeting);
      final field = find.byKey(const ValueKey('inbox-field'));
      final gradient =
          (tester.widget<DecoratedBox>(profile).decoration as BoxDecoration)
              .gradient;
      expect(tester.element(button).colors.isDark, isFalse);
      expect(find.byTooltip('Switch to dark mode'), findsOneWidget);
      expect(tester.getCenter(button).dx, lessThan(tester.getCenter(bell).dx));
      expect(find.text('Hi, Avery'), findsOneWidget);
      expect(find.text('Client since Oct 2025'), findsOneWidget);
      await tester.enterText(field, 'A retained draft');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.element(button).colors.isDark, isTrue);
      expect(find.byTooltip('Switch to light mode'), findsOneWidget);
      expect(find.text('A retained draft'), findsOneWidget);
      expect(
        (tester.widget<DecoratedBox>(profile).decoration as BoxDecoration)
            .gradient,
        gradient,
      );
      expect(readDarkTheme(), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await launch(tester, 1440);
      expect(tester.element(button).colors.isDark, isTrue);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.element(button).colors.isDark, isFalse);
      expect(readDarkTheme(), isFalse);
    },
  );

  for (final width in [
    320.0,
    375.0,
    390.0,
    430.0,
    768.0,
    1024.0,
    1280.0,
    1440.0,
    1920.0,
  ]) {
    testWidgets('The dashboard and reply bubbles fit both themes at $width px', (
      tester,
    ) async {
      saveDarkTheme(false);
      await launch(tester, width);
      for (final dark in [false, true]) {
        expect(tester.element(find.byKey(toggle)).colors.isDark, dark);
        final inbox = find.byKey(const ValueKey('inbox-field'));
        expect(tester.getRect(inbox).right, lessThanOrEqualTo(width));
        expect(find.byKey(const ValueKey('inbox-team-emblem')), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (!dark) {
          await tester.tap(find.byKey(toggle));
          await tester.pumpAndSettle();
        }
      }

      // Give the same inbox width to its viewport so the entire synthetic
      // transcript can be measured independent of the dashboard's outer scroll.
      final repository = MidnightDemoRepository();
      final chats = await repository.chats().first;
      final draft = ValueNotifier<String?>(null);
      addTearDown(draft.dispose);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ClicksoneTheme.light,
            darkTheme: ClicksoneTheme.dark,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: InboxSection(
                  chats: chats,
                  selected: chats.first.id,
                  offers: const {},
                  orders: null,
                  repository: repository,
                  onSelect: (_) {},
                  draft: draft,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final id in ['received', 'sent']) {
          final row = find.byKey(ValueKey('message-$id'));
          final bubble = find.descendant(
            of: row,
            matching: find.byKey(const ValueKey('quoted-message-bubble')),
          );
          final dimensions = tester.getRect(bubble);
          expect(dimensions.left, greaterThanOrEqualTo(0));
          expect(dimensions.right, lessThanOrEqualTo(width));
          expect(dimensions.width, greaterThanOrEqualTo(160));
          if (id == 'sent') {
            expect(
              find.descendant(
                of: row,
                matching: find.text(
                  'Hello Avery. How can we help with your project?',
                ),
              ),
              findsOneWidget,
            );
          }
          expect(
            find.descendant(of: row, matching: find.byType(TeamAvatar)),
            id == 'received' ? findsOneWidget : findsNothing,
          );
        }
        expect(
          find.byKey(const ValueKey('team-emblem-consecutive')),
          findsOneWidget,
        );
        expect(find.text('↪ “Hi there!”'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets(
    'Photos, files, offers and consecutive team messages get emblems, system messages do not',
    (tester) async {
      await launch(tester, 1440, media: true);
      // Tall enough to lay out every fixture row in the nested chat viewport.
      tester.view.physicalSize = const Size(1440, 1750);
      await tester.pump(const Duration(milliseconds: 450));
      for (final id in [
        'photo',
        'file',
        'offer',
        'received',
        'consecutive',
        'removed',
      ]) {
        expect(find.byKey(ValueKey('team-emblem-$id')), findsOneWidget);
      }
      for (final id in ['system', 'intro', 'sent', 'short']) {
        expect(find.byKey(ValueKey('team-emblem-$id')), findsNothing);
      }
      expect(find.text('Original message unavailable'), findsOneWidget);
      expect(find.text('This message was deleted'), findsOneWidget);
      expect(find.text('hi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Legacy quote parser rejects ordinary client, system and malformed messages and handles ambiguous authors',
    () {
      ClientMessage message(
        String body, {
        bool team = true,
        bool system = false,
      }) => ClientMessage(
        id: 'id',
        at: DateTime(2026),
        text: body,
        senderRole: team ? 'team' : 'customer',
        fromTeam: team,
        system: system,
      );
      const valid = '↪ “The brief”\nYes.\nThanks.';
      final parsed = LegacyTeamReply.fromMessage(message(valid))!;
      expect(parsed.body, 'Yes.\nThanks.');
      expect(parsed.senderFrom([message('The brief', team: false)]), 'You');
      expect(
        parsed.senderFrom([
          message('The brief'),
          message('The brief', team: false),
        ]),
        isNull,
      );
      expect(LegacyTeamReply.fromMessage(message(valid, team: false)), isNull);
      expect(LegacyTeamReply.fromMessage(message(valid, system: true)), isNull);
      expect(
        LegacyTeamReply.fromMessage(message('↪ “The brief” inline')),
        isNull,
      );
    },
  );
}
