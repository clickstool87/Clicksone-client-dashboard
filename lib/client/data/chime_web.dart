import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Sound is automatic after a trusted interaction. Ignore legacy preferences.
class ClientChime {
  web.AudioContext? _audio;
  bool _disposed = false;
  double _last = -1;
  bool get ready => !_disposed && _audio?.state == 'running';

  static const _events = ['pointerdown', 'pointerup', 'keydown', 'click'];
  late final JSFunction _gesture = ((web.Event event) {
    if (!_disposed && event.isTrusted && !ready) unawaited(_unlock());
  }).toJS;

  void listen() {
    for (final name in _events) {
      web.window.addEventListener(name, _gesture, true.toJS);
    }
  }

  Future<void> _unlock() async {
    try {
      final audio = _audio ??= web.AudioContext();
      if (audio.state != 'running') await audio.resume().toDart;
    } on Object {
      // Retry on a later interaction if the browser blocked this one.
    }
  }

  void play() {
    final audio = _audio;
    if (!ready || audio == null) return;
    try {
      final now = audio.currentTime;
      if (now - _last < 0.8) return;
      _last = now;
      // Match the CSR oscillator frequencies, timing and volume envelope.
      for (final (offset, hz) in [(0.0, 880.0), (0.24, 1175.0)]) {
        final start = now + offset;
        final tone = audio.createOscillator();
        final level = audio.createGain();
        tone.frequency.value = hz;
        level.gain
          ..setValueAtTime(0, start)
          ..linearRampToValueAtTime(0.62, start + 0.012)
          ..exponentialRampToValueAtTime(0.001, start + 0.58);
        tone.connect(level);
        level.connect(audio.destination);
        tone.start(start);
        tone.stop(start + 0.60);
      }
    } on Object {
      // Browser audio failures must never interrupt the notification feed.
    }
  }

  Future<void> _close(web.AudioContext audio) async {
    try {
      await audio.close().toDart;
    } on Object {
      // Context may already have been closed by the browser.
    }
  }

  void _stop() {
    final previous = _audio;
    _audio = null;
    _last = -1;
    if (previous != null) unawaited(_close(previous));
  }

  void dispose() {
    for (final name in _events) {
      web.window.removeEventListener(name, _gesture, true.toJS);
    }
    _disposed = true;
    _stop();
  }
}
