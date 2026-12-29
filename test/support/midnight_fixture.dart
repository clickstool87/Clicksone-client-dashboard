import 'dart:typed_data';

import 'package:clicksone_client_dashboard/client/data/client_models.dart';
import 'package:flutter/services.dart';

import 'demo_data.dart';

class MidnightDemoAuth extends DemoClientAuth {
  MidnightDemoAuth() : super(loggedIn: true);

  @override
  Future<ClientUser?> current() async => ClientUser(
    uid: 'client-1',
    email: 'avery@example.test',
    name: 'Avery Morgan',
    joinedAt: DateTime(2025, 10, 12),
  );
}

class MidnightDemoRepository extends DemoClientRepository {
  MidnightDemoRepository({this.showMedia = false})
    : super(textActionsEnabled: true);

  final bool showMedia;

  @override
  Stream<List<ClientMessage>> messages(String chatId) {
    final at = DateTime.now();
    ClientMessage message(
      String id,
      String text, {
      bool team = false,
      bool system = false,
      bool deleted = false,
      bool edited = false,
      String? replyTo,
      String? offerId,
      MessageAttachment? attachment,
    }) => ClientMessage(
      id: id,
      at: at,
      text: text,
      senderId: team ? 'team-1' : userId,
      senderRole: team ? 'team' : 'customer',
      fromTeam: team,
      system: system,
      deleted: deleted,
      edited: edited,
      replyTo: replyTo,
      offerId: offerId,
      attachment: attachment,
    );
    return Stream.value([
      if (showMedia) ...[
        message(
          'photo',
          'Sample portrait',
          team: true,
          attachment: const MessageAttachment(
            id: 'sample-photo',
            name: 'Portrait.jpg',
            mime: 'image/jpeg',
            size: 2048,
            parts: 1,
            isImage: true,
          ),
        ),
        message(
          'file',
          'Reference notes',
          team: true,
          attachment: const MessageAttachment(
            id: 'sample-file',
            name: 'Notes.pdf',
            mime: 'application/pdf',
            size: 2048,
            parts: 1,
            isImage: false,
          ),
        ),
        message(
          'offer',
          'A sample custom offer',
          team: true,
          offerId: 'offer-1',
        ),
        message('system', 'System notice', team: true, system: true),
      ],
      message('intro', 'Hi there!'),
      message(
        'received',
        '↪ “Hi there!”\nHello Avery. How can we help with your project?',
        team: true,
      ),
      message(
        'consecutive',
        'Your latest design is ready to review.',
        team: true,
      ),
      message(
        'sent',
        'Thanks! Could you show the variations with the lighter palette?\nThe spacing is looking good.',
        replyTo: 'received',
        edited: true,
      ),
      if (showMedia) ...[
        message('short', 'hi', replyTo: 'missing'),
        message('removed', 'Message deleted', team: true, deleted: true),
      ],
    ]);
  }

  @override
  Future<Uint8List> attachmentBytes(
    String chatId,
    MessageAttachment attachment,
  ) async {
    if (attachment.isImage) {
      final bytes = await rootBundle.load('assets/characters/aksel.jpg');
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    }
    return Uint8List.fromList([37, 80, 68, 70]);
  }
}
