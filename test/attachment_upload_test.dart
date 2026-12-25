import 'dart:typed_data';

import 'package:clicksone_client_dashboard/client/data/client_repository.dart';
import 'package:clicksone_client_dashboard/features/messages/data/chat_attachments.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

const _mb = 1024 * 1024;

void main() {
  setUp(FirestoreAttachmentStore.clearCache);

  for (final size in [_mb, 5 * _mb]) {
    test('${size ~/ _mb} MB round-trips and retry posts only once', () async {
      final db = FakeFirebaseFirestore();
      final repository = FirestoreClientRepository(db, 'client-1');
      final bytes = Uint8List(size)..[size - 1] = 123;
      final upload = AttachmentUpload();
      final progress = <double>[];
      upload.progress.addListener(() => progress.add(upload.progress.value));

      Future<String> send() => repository.sendAttachment(
        null,
        name: 'notes.pdf',
        mime: 'application/pdf',
        bytes: bytes,
        isImage: false,
        upload: upload,
      );

      final chatId = await send();
      expect(await send(), chatId);
      final conversations = await db.collection('conversations').get();
      expect(conversations.docs.single.data()['unreadForTeam'], 1);
      final messages = await repository.messages(chatId).first;
      final file = messages.single.attachment!;
      expect(file.id, upload.id);
      expect(progress.length, file.parts);
      expect(progress.last, 1);
      FirestoreAttachmentStore.clearCache();
      expect(await repository.attachmentBytes(chatId, file), bytes);
    });
  }

  test('5 MB plus one byte is rejected before any Firestore write', () async {
    final db = FakeFirebaseFirestore();
    final repository = FirestoreClientRepository(db, 'client-1');
    await expectLater(
      repository.sendAttachment(
        null,
        name: 'notes.pdf',
        mime: 'application/pdf',
        bytes: Uint8List(5 * _mb + 1),
        isImage: false,
      ),
      throwsA(
        isA<AttachmentTooBig>().having(
          (error) => error.toString(),
          'message',
          contains('5 MB limit'),
        ),
      ),
    );
    expect(db.dump(), '{}');
  });
}
