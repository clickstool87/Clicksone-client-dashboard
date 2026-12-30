import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../data/chime_feed.dart';
import '../data/chime_stub.dart'
    if (dart.library.js_interop) '../data/chime_web.dart';
import '../data/client_models.dart';

class ChimeButton extends StatefulWidget {
  const ChimeButton({required this.uid, required this.notices, super.key});
  final String uid;
  final List<ClientNotice>? notices;
  @override
  State<ChimeButton> createState() => _ChimeButtonState();
}

class _ChimeButtonState extends State<ChimeButton> {
  final _feed = ChimeFeed(DateTime.now());
  late final _player = ClientChime(widget.uid);
  bool _starting = false;
  bool _restoring = false;
  final _button = GlobalKey();

  @override
  void initState() {
    super.initState();
    _feed.update(widget.notices);
    if (_player.enabled) {
      // Restore only after a real gesture. No preview when returning.
      _restoring = true;
      _player.onGesture(_restore);
    }
  }

  void _detach() {
    if (!_restoring) return;
    _restoring = false;
    _player.stopListening();
  }

  void _restore(double x, double y) {
    if (!mounted) return;
    final box = _button.currentContext?.findRenderObject() as RenderBox?;
    if (box != null &&
        box.hasSize &&
        box.size.contains(box.globalToLocal(Offset(x, y))))
      return;
    _detach();
    unawaited(_enable(preview: false));
  }

  @override
  void didUpdateWidget(ChimeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_feed.update(widget.notices) && _player.ready) _player.play();
  }

  Future<void> _enable({required bool preview}) async {
    if (_starting) return;
    _starting = true;
    final ok = await _player.enable();
    if (!mounted) return;
    setState(() => _starting = false);
    if (!preview) return;
    if (ok) {
      _player.play();
    } else {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Allow sound in this browser, then try again.'),
        ),
      );
    }
  }

  void _toggle() {
    if (_starting) return;
    _detach();
    if (_player.ready) {
      setState(_player.mute);
    } else {
      unawaited(_enable(preview: true));
    }
  }

  @override
  void dispose() {
    _detach();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = _player.ready;
    return SizedBox(
      key: _button,
      width: MediaQuery.sizeOf(context).width < 410 ? 40 : 44,
      height: 44,
      child: IconButton(
        key: const ValueKey('client-notification-sound'),
        tooltip: on ? 'Mute notification sound' : 'Enable notification sound',
        onPressed: _toggle,
        onLongPress: () {
          _detach();
          unawaited(_enable(preview: true));
        },
        color: on ? context.colors.accentText : context.colors.mutedText,
        icon: Icon(
          on ? Icons.volume_up_rounded : Icons.volume_off_outlined,
          size: 22,
        ),
      ),
    );
  }
}
