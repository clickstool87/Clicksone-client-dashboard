import 'package:clicksone_client_dashboard/client/data/chime_feed.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'client_dashboard_test.dart' show openDashboard;

void main() {
  final start = DateTime.utc(2026, 12, 30, 9);
  ClientNotice event(String id, {bool read = false, int seconds = 1}) =>
      ClientNotice(
        id: id,
        title: 'Notice',
        body: 'Example',
        at: start.add(Duration(seconds: seconds)),
        read: read,
      );
  test('Login and an initial batch of unread notices stay silent', () {
    final feed = ChimeFeed(start);
    expect(feed.update(null), isFalse);
    expect(feed.update([event('existing')]), isFalse);
    expect(feed.update([event('existing')]), isFalse);
    expect(feed.update([event('fresh'), event('existing')]), isTrue);
  });
  test('Empty first snapshot and old cache do not suppress fresh notices', () {
    final feed = ChimeFeed(start);
    expect(feed.update([]), isFalse);
    expect(feed.update([event('old', seconds: -90)]), isFalse);
    expect(feed.update([event('new')]), isTrue);
  });
  test('Read, clear, duplicate and replay stay silent', () {
    final feed = ChimeFeed(start)..update([]);
    expect(feed.update([event('one', read: true)]), isFalse);
    expect(feed.update([event('one')]), isFalse);
    expect(feed.update([event('two')]), isTrue);
    expect(feed.update([event('two', read: true)]), isFalse);
    expect(feed.update([]), isFalse);
    expect(feed.update([event('two')]), isFalse);
  });
  test('Distinct notices at the same timestamp are tracked by ID', () {
    final feed = ChimeFeed(start)..update([]);
    final batch = [event('message'), event('offer'), event('delivery')];
    expect(feed.update(batch), isTrue);
    expect(feed.update(batch.reversed.toList()), isFalse);
    expect(feed.update([event('reminder'), ...batch]), isTrue);
  });
  test('Only fresh incoming bell events ring across sessions and clears', () {
    final feed = ChimeFeed(start)..update([]);
    for (final id in [
      'message',
      'offer',
      'payment',
      'order',
      'delivery',
      'revision',
      'other',
    ]) {
      expect(feed.update([event(id)]), isTrue);
      expect(feed.update([]), isFalse);
      expect(feed.update([event(id)]), isFalse);
    }
    expect(ChimeFeed(start).update([event('payment')]), isFalse);
  });
  test('Cached and outgoing changes cannot ring on server replay', () {
    final feed = ChimeFeed(start)..update([]);
    for (final id in ['cached', 'own']) {
      expect(
        feed.update([
          ClientNotice(id: id, title: id, body: '', at: start, silent: true),
        ]),
        isFalse,
      );
      expect(feed.update([event(id)]), isFalse);
    }
  });
  for (final width in [
    320.0,
    350.0,
    360.0,
    390.0,
    768.0,
    1110.0,
    1190.0,
    1440.0,
  ]) {
    testWidgets('Automatic sound has no visible control at $width', (t) async {
      final repo = await openDashboard(t, size: Size(width, 900));
      final button = find.byKey(const ValueKey('client-notification-sound'));
      final bell = find.byKey(const ValueKey('client-bell'));
      final theme = find.byKey(const ValueKey('client-theme-toggle'));
      expect(button, findsNothing);
      expect(t.getRect(theme).right, lessThanOrEqualTo(t.getRect(bell).left));
      expect(
        t.getSize(find.byKey(const ValueKey('header-logo'))).width,
        width < 350 ? 112 : 141,
      );
      expect(find.byTooltip('Enable notification sound'), findsNothing);
      expect(find.byTooltip('Mute notification sound'), findsNothing);
      await t.tap(theme);
      await t.pumpAndSettle();
      repo.addNotice(
        ClientNotice(
          id: 'sound-test',
          title: 'New team message',
          body: 'Example',
          at: DateTime.now(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(bell);
      await t.pumpAndSettle();
      expect(find.text('New team message'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
