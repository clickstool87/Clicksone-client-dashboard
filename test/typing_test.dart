import 'dart:async';

import 'package:clicksone_client_dashboard/client/client_app.dart';
import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

DateTime ago(int seconds) =>
    DateTime.now().subtract(Duration(seconds: seconds));

ClientChat chat(DateTime? typedAt) =>
    ClientChat(id: 'typing-chat', title: teamName, teamTypingAt: typedAt);

class _TypingRepository extends DemoClientRepository {
  final live = StreamController<List<ClientChat>>();

  @override
  Stream<List<ClientChat>> chats() => live.stream;
}

void main() {
  test('The team is typing for a few seconds after its last signal', () {
    // Sending a reply clears the signal.
    expect(chat(null).teamTyping, isFalse);
    expect(chat(ago(1)).teamTyping, isTrue);
    expect(chat(ago(7)).teamTyping, isFalse);
  });

  testWidgets('"Typing..." goes away by itself; an empty box is not typing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _TypingRepository();
    await tester.pumpWidget(
      ClientApp(
        auth: DemoClientAuth(loggedIn: true),
        repositoryFor: (_) => repository,
      ),
    );
    await tester.pumpAndSettle();
    repository.live.add([chat(DateTime.now())]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Typing...'), findsWidgets);

    // No new data arrives; only time passes.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 6)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Typing...'), findsNothing);

    final field = find.byKey(const ValueKey('inbox-field'));
    await tester.enterText(field, 'H');
    expect(repository.typingSent, hasLength(1));
    await tester.enterText(field, '');
    expect(repository.typingSent, hasLength(1));
  });
}
