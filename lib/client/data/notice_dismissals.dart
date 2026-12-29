import 'notice_storage_stub.dart'
    if (dart.library.js_interop) 'notice_storage_web.dart'
    as storage;

/// One cutoff per authenticated account, stored on this browser and origin.
/// Shared notification documents and their mobile read status stay intact.
class NoticeDismissals {
  const NoticeDismissals();

  static String _key(String uid) => 'clicksone.client.notices.cleared.$uid';

  DateTime? read(String uid) {
    final value = storage.readNoticeCutoff(_key(uid));
    final tick = int.tryParse(value ?? '');
    return tick == null ? null : DateTime.fromMicrosecondsSinceEpoch(tick);
  }

  void clearThrough(String uid, DateTime latest) {
    final previous = read(uid);
    if (previous == null || latest.isAfter(previous)) {
      storage.saveNoticeCutoff(_key(uid), '${latest.microsecondsSinceEpoch}');
    }
  }
}
