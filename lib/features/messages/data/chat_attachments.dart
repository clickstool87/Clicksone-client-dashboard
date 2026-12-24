import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/conversation.dart';

/// Chats that can carry photos and files (the Firestore chat).
abstract interface class AttachmentChat {
  /// Sends [bytes] as a photo or file in chat [conversationId].
  Future<Message> sendAttachment(
    String conversationId, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
  });

  /// The bytes of an attachment, read once and then kept in memory.
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  );
}

/// Biggest file a chat accepts.
const maxAttachmentBytes = 5 * 1024 * 1024;

/// Firestore documents hold up to 1 MiB, so bytes go in pieces this big.
const attachmentPartBytes = 700 * 1024;

/// Thrown when a file is too big to send.
class AttachmentTooBig implements Exception {
  const AttachmentTooBig(this.size);

  final int size;

  @override
  String toString() =>
      'This file is ${formatFileSize(size)}. Files can be up to '
      '${formatFileSize(maxAttachmentBytes)}.';
}

/// Stores attachment bytes in Firestore (the free Spark plan has no Cloud
/// Storage): `conversations/{c}/attachments/{a}/parts/{0..n}` with `data`.
class FirestoreAttachmentStore {
  FirestoreAttachmentStore(this.db);

  final FirebaseFirestore db;

  static final _cache = <String, Future<Uint8List>>{};

  /// Forgets bytes kept in memory (tests).
  static void clearCache() => _cache.clear();

  CollectionReference<Map<String, dynamic>> _parts(
    String conversationId,
    String attachmentId,
  ) => db
      .collection('conversations')
      .doc(conversationId)
      .collection('attachments')
      .doc(attachmentId)
      .collection('parts');

  /// Saves [bytes] and returns the new attachment id and its part count.
  Future<(String, int)> save(
    String conversationId,
    String senderId,
    Uint8List bytes,
  ) async {
    if (bytes.length > maxAttachmentBytes) throw AttachmentTooBig(bytes.length);
    final id = db.collection('conversations').doc().id;
    final parts = _parts(conversationId, id);
    final count = (bytes.length / attachmentPartBytes).ceil().clamp(1, 1000);
    for (var i = 0; i < count; i++) {
      final start = i * attachmentPartBytes;
      final end = (start + attachmentPartBytes).clamp(0, bytes.length);
      await parts.doc('$i').set({
        'senderId': senderId,
        'data': Blob(bytes.sublist(start, end)),
      });
    }
    _cache['$conversationId/$id'] = Future.value(bytes);
    return (id, count);
  }

  Future<Uint8List> load(String conversationId, MessageAttachment attachment) {
    final key = '$conversationId/${attachment.id}';
    return _cache[key] ??= _read(conversationId, attachment).catchError((
      Object error,
    ) {
      _cache.remove(key);
      throw error;
    });
  }

  Future<Uint8List> _read(
    String conversationId,
    MessageAttachment attachment,
  ) async {
    final parts = _parts(conversationId, attachment.id);
    final builder = BytesBuilder(copy: false);
    for (var i = 0; i < attachment.parts; i++) {
      final doc = await parts.doc('$i').get();
      final data = doc.data()?['data'];
      if (data is! Blob) throw StateError('Attachment part $i is missing');
      builder.add(data.bytes);
    }
    return builder.takeBytes();
  }
}
