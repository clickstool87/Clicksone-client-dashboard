import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// A per-user opt-in, separate from CSR. No audio file, network or write to Firebase.
class ClientChime {
  ClientChime(String uid) : _key = 'clicksone.client.chime.v1.$uid' {
    try {
      _enabled = web.window.localStorage.getItem(_key) == 'on';
    } on Object {
      // Private browsing may block storage.
    }
  }

  final String _key;
  web.AudioContext? _audio;
  bool _enabled = false;
  bool _disposed = false;
  double _last = -1;
  bool get enabled => _enabled;
  bool get ready => !_disposed && _enabled && _audio?.state == 'running';

  // Accessibility controls can consume events before Flutter's pointer router.
  JSFunction? _gesture;
  void onGesture(void Function(double, double) callback) {
    stopListening();
    final listener = ((web.Event event) {
      if (!event.isTrusted) return;
      final pointer = event as web.PointerEvent;
      callback(pointer.clientX.toDouble(), pointer.clientY.toDouble());
    }).toJS;
    _gesture = listener;
    web.window.addEventListener('pointerdown', listener, true.toJS);
  }

  void stopListening() {
    final listener = _gesture;
    if (listener == null) return;
    web.window.removeEventListener('pointerdown', listener, true.toJS);
    _gesture = null;
  }

  void _remember(bool value) {
    _enabled = value;
    try {
      web.window.localStorage.setItem(_key, value ? 'on' : 'off');
    } on Object {
      // Keep the preference in memory in this tab.
    }
  }

  Future<bool> enable() async {
    if (_disposed) return false;
    try {
      final audio = _audio ??= web.AudioContext();
      if (audio.state != 'running') {
        await audio.resume().toDart.timeout(const Duration(seconds: 2));
      }
      if (_disposed || audio != _audio || audio.state != 'running') {
        return false;
      }
      _remember(true);
      return true;
    } on Object {
      return false;
    }
  }

  void mute() {
    _remember(false);
    _stop();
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
    stopListening();
    _disposed = true;
    _stop();
  }
}
