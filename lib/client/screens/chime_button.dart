import '../data/chime_feed.dart';
import '../data/chime_stub.dart'
    if (dart.library.js_interop) '../data/chime_web.dart';
import '../data/client_models.dart';

/// Account-scoped audio follows the existing inbox subscription.
class AutomaticChime {
  AutomaticChime({ClientChime? player}) : _player = player ?? ClientChime() {
    _player.listen();
  }

  final ClientChime _player;
  final _feed = ChimeFeed(DateTime.now());

  void update(List<ClientNotice> notices) {
    if (_feed.update(notices)) _player.play();
  }

  void dispose() => _player.dispose();
}
