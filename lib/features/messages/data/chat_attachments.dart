import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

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

/// Maximum upload size for each chat attachment (5 MB).
const maxAttachmentBytes = 5 * 1024 * 1024;

/// Firestore documents hold up to 1 MiB, so bytes go in pieces this big.
const attachmentPartBytes = 700 * 1024;

/// Thrown when a file is too big to send.
class AttachmentTooBig implements Exception {
  const AttachmentTooBig();

  @override
  String toString() => 'This file exceeds the 5 MB limit.';
}

/// One file on its way to a chat. Pass the same one again after a failure:
/// the upload goes on where it stopped instead of starting a second copy.
class AttachmentUpload {
  /// The attachment's id, once the upload has started.
  String? id;

  /// Chat this upload belongs to, including after a retry.
  String? conversationId;

  /// Pieces that are safely stored.
  int savedParts = 0;

  /// How much is stored, from 0 to 1.
  final progress = ValueNotifier<double>(0);
}

/// Stores attachment bytes in Firestore (the free Spark plan has no Cloud
/// Storage): `conversations/{c}/attachments/{a}/parts/{0..n}` with `data`.
class FirestoreAttachmentStore {
  FirestoreAttachmentStore(this.db);

  final FirebaseFirestore db;

  /// Most bytes kept in memory, so a long chat does not fill the browser.
  static const cacheBytes = 64 * 1024 * 1024;

  /// How long one piece may take before the upload counts as interrupted.
  static const _partTimeout = Duration(seconds: 90);

  static final _cache = <String, Future<Uint8List>>{};
  static final _cachedSizes = <String, int>{};

  /// Forgets bytes kept in memory (tests).
  static void clearCache() {
    _cache.clear();
    _cachedSizes.clear();
  }

  /// Notes that [key] is in memory and drops the oldest files over the limit.
  static void _remember(String key, int size) {
    _cachedSizes
      ..remove(key)
      ..[key] = size;
    var total = _cachedSizes.values.fold(0, (sum, size) => sum + size);
    while (total > cacheBytes && _cachedSizes.length > 1) {
      final oldest = _cachedSizes.keys.first;
      total -= _cachedSizes.remove(oldest)!;
      _cache.remove(oldest);
    }
  }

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
  /// With [upload], reports progress and can continue an interrupted upload.
  Future<(String, int)> save(
    String conversationId,
    String senderId,
    Uint8List bytes, {
    AttachmentUpload? upload,
  }) async {
    if (bytes.length > maxAttachmentBytes) throw const AttachmentTooBig();
    if (upload?.conversationId != null &&
        upload?.conversationId != conversationId) {
      throw StateError('This upload belongs to another chat.');
    }
    upload?.conversationId = conversationId;
    final id = upload?.id ?? db.collection('conversations').doc().id;
    upload?.id = id;
    final parts = _parts(conversationId, id);
    final count = bytes.isEmpty
        ? 1
        : (bytes.length / attachmentPartBytes).ceil();
    for (var i = upload?.savedParts ?? 0; i < count; i++) {
      final start = i * attachmentPartBytes;
      final end = (start + attachmentPartBytes).clamp(0, bytes.length);
      final part = parts.doc('$i');
      try {
        await part
            .set({
              'senderId': senderId,
              'data': Blob(bytes.sublist(start, end)),
            })
            .timeout(_partTimeout);
      } on FirebaseException catch (error) {
        // A piece can't be written twice. When an interrupted try did store
        // it after all, carry on.
        if (upload == null ||
            error.code != 'permission-denied' ||
            !(await part.get()).exists) {
          rethrow;
        }
      }
      upload?.savedParts = i + 1;
      upload?.progress.value = (i + 1) / count;
    }
    _cache['$conversationId/$id'] = Future.value(bytes);
    _remember('$conversationId/$id', bytes.length);
    return (id, count);
  }

  Future<Uint8List> load(String conversationId, MessageAttachment attachment) {
    final key = '$conversationId/${attachment.id}';
    return _cache[key] ??= _read(conversationId, attachment).then(
      (bytes) {
        _remember(key, bytes.length);
        return bytes;
      },
      onError: (Object error, StackTrace stack) {
        _cache.remove(key);
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  Future<Uint8List> _read(
    String conversationId,
    MessageAttachment attachment,
  ) async {
    final parts = _parts(conversationId, attachment.id);
    final builder = BytesBuilder(copy: false);
    // Read a few pieces at a time instead of opening every request at once.
    const together = 4;
    for (var i = 0; i < attachment.parts; i += together) {
      final docs = await Future.wait([
        for (var j = i; j < attachment.parts && j < i + together; j++)
          parts.doc('$j').get(),
      ]);
      for (final doc in docs) {
        final data = doc.data()?['data'];
        if (data is! Blob) {
          throw StateError('Attachment part ${doc.id} is missing');
        }
        builder.add(data.bytes);
      }
    }
    return builder.takeBytes();
  }
}
