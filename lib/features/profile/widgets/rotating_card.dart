import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' show Quaternion, Vector3;

/// A card the client turns by hand: dragging tilts and spins it in any
/// direction, two fingers also twist it, and a click flips it. When let go it
/// swings to whichever side is facing.
class RotatingCard extends StatefulWidget {
  const RotatingCard({
    required this.front,
    required this.back,
    required this.aspectRatio,
    required this.edgeColor,
    this.radius = 10,
    this.introduce = true,
    super.key,
  });

  final Widget front;
  final Widget back;
  final double aspectRatio;

  /// The side of the card, seen when it is turned.
  final Color edgeColor;
  final double radius;

  /// Swings the card into view once, so it is clear that it can be turned.
  final bool introduce;

  @override
  State<RotatingCard> createState() => RotatingCardState();
}

class RotatingCardState extends State<RotatingCard>
    with SingleTickerProviderStateMixin {
  static final _frontUp = Quaternion.identity();
  static final _backUp = Quaternion.axisAngle(Vector3(0, 1, 0), math.pi);

  /// How far a finger moves (in points) to turn the card half way round.
  static const _halfTurn = 260.0;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: _settleTime,
  )..addListener(() => setState(() => _turn = _between(_settle.value)));
  static const _settleTime = Duration(milliseconds: 620);

  Quaternion _turn = Quaternion.identity();
  Quaternion _from = Quaternion.identity();
  Quaternion _to = Quaternion.identity();
  double _twist = 0;
  bool _introduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introduced || !widget.introduce) return;
    _introduced = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _turn = _about(Vector3(0, 1, 0), 0.9) * _about(Vector3(1, 0, 0), 0.25);
    _from = _turn;
    _to = _frontUp;
    _settle.forward(from: 0);
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  /// Above zero the front faces the client.
  double get _facing => _turn.asRotationMatrix().entry(2, 2);

  bool get showsFront => _facing >= 0;

  /// Turns the card over to its other side.
  void flip() {
    final toBack = _settle.isAnimating ? _to == _frontUp : showsFront;
    // A nudge picks the direction: a half turn has no shorter way round.
    _turn = _about(Vector3(0, 1, 0), toBack ? 0.02 : -0.02) * _turn;
    _swingTo(toBack ? _backUp : _frontUp);
  }

  void _swingTo(Quaternion target) {
    _from = _turn.normalized();
    _to = target;
    if (MediaQuery.disableAnimationsOf(context)) {
      _settle.stop();
      setState(() => _turn = target);
      return;
    }
    _settle.forward(from: 0);
  }

  Quaternion _between(double t) {
    final eased = Curves.easeOutBack.transform(t);
    var end = _to;
    var dot =
        _from.x * end.x + _from.y * end.y + _from.z * end.z + _from.w * end.w;
    if (dot < 0) {
      end = Quaternion(-end.x, -end.y, -end.z, -end.w);
      dot = -dot;
    }
    if (dot > 0.9999) return t >= 1 ? _to : _from;
    final angle = math.acos(dot.clamp(-1.0, 1.0));
    final a = math.sin((1 - eased) * angle) / math.sin(angle);
    final b = math.sin(eased * angle) / math.sin(angle);
    return Quaternion(
      _from.x * a + end.x * b,
      _from.y * a + end.y * b,
      _from.z * a + end.z * b,
      _from.w * a + end.w * b,
    )..normalize();
  }

  /// A turn of [angle] about a fixed screen axis, the way Matrix4 turns.
  static Quaternion _about(Vector3 axis, double angle) =>
      Quaternion.fromRotation(
        (Matrix4.identity()..rotate(axis, angle)).getRotation(),
      );

  void _start(ScaleStartDetails details) {
    _settle.stop();
    _twist = 0;
  }

  void _update(ScaleUpdateDetails details) {
    final move = details.focalPointDelta;
    final twist = details.rotation - _twist;
    _twist = details.rotation;
    // Turned about the screen's own axes, so the card always follows the
    // finger, whichever way it already faces.
    final matrix = Matrix4.identity()
      ..rotateY(-move.dx / _halfTurn * math.pi)
      ..rotateX(move.dy / _halfTurn * math.pi)
      ..rotateZ(twist)
      ..multiply(Matrix4.identity()..setRotation(_turn.asRotationMatrix()));
    setState(() {
      _turn = Quaternion.fromRotation(matrix.getRotation())..normalize();
    });
  }

  void _end(ScaleEndDetails details) {
    if (details.pointerCount > 0) return;
    // A quick flick carries on to the other side.
    final speed = details.velocity.pixelsPerSecond;
    if (speed.dx.abs() > 700 && speed.dx.abs() > speed.dy.abs()) {
      _turn = _about(Vector3(0, 1, 0), -speed.dx.sign * 0.35 * math.pi) * _turn;
    }
    _swingTo(showsFront ? _frontUp : _backUp);
  }

  @override
  Widget build(BuildContext context) {
    final front = showsFront;
    final turn = Matrix4.identity()
      ..setEntry(3, 2, 0.0011)
      ..multiply(Matrix4.identity()..setRotation(_turn.asRotationMatrix()));
    final rotation = _turn.asRotationMatrix();
    final edge = 1 - _facing.abs().clamp(0.0, 1.0);
    final radius = BorderRadius.circular(widget.radius);
    // Which way the card leans, for the light that moves across it.
    final lean = Alignment(
      (rotation.entry(0, 2) * 2.4).clamp(-2.0, 2.0),
      (rotation.entry(1, 2) * 2.4).clamp(-2.0, 2.0),
    );
    return Semantics(
      button: true,
      label: front ? 'Business card, front' : 'Business card, back',
      hint: 'Flips the card',
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: flip,
          onScaleStart: _start,
          onScaleUpdate: _update,
          onScaleEnd: _end,
          child: AspectRatio(
            aspectRatio: widget.aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The thickness of the card: thin sheets behind the face.
                for (final depth in const [1.0, 0.6, 0.2, -0.2, -0.6])
                  Transform(
                    alignment: Alignment.center,
                    transform: turn.clone()
                      ..translateByDouble(0, 0, depth * (front ? 2 : -2), 1),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.edgeColor,
                        borderRadius: radius,
                        boxShadow: depth == 1.0
                            ? const [
                                BoxShadow(
                                  color: Color(0x24000000),
                                  blurRadius: 30,
                                  offset: Offset(0, 14),
                                ),
                                BoxShadow(
                                  color: Color(0x1A000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                Transform(
                  alignment: Alignment.center,
                  transform: turn.clone()
                    ..translateByDouble(0, 0, front ? -2 : 2, 1)
                    // The back is printed the other way round, as on a real card.
                    ..rotateY(front ? 0 : math.pi),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      KeyedSubtree(
                        key: ValueKey(front ? 'card-front' : 'card-back'),
                        child: front ? widget.front : widget.back,
                      ),
                      // Light sweeps over the card as it turns; nothing shows
                      // on it at rest.
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: radius,
                            gradient: LinearGradient(
                              begin: Alignment(-1 + lean.x, -1 + lean.y),
                              end: Alignment(1 + lean.x, 1 + lean.y),
                              colors: [
                                Colors.black.withValues(alpha: edge * 0.22),
                                Colors.white.withValues(
                                  alpha: (edge * 0.5).clamp(0.0, 0.28),
                                ),
                                Colors.black.withValues(alpha: edge * 0.28),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
