import 'client_models.dart';

/// One feed per signed-in account. The bell already includes chat, offer
/// and order events. Subscribing to chat again would double the sound.
class ChimeFeed {
  final _seen = <String>{};
  bool _loaded = false;
  final DateTime since;

  ChimeFeed(this.since);

  bool update(List<ClientNotice>? notices) {
    if (notices == null) return false;
    var ring = false;
    for (final n in notices.reversed) {
      if (_seen.add(n.id) &&
          _loaded &&
          !n.read &&
          !n.silent &&
          !n.at.isBefore(since)) {
        ring = true;
      }
    }
    // The underlying query is limited to the 50 most recent notices.
    while (_seen.length > 512) {
      _seen.remove(_seen.first);
    }
    _loaded = true;
    return ring;
  }
}
