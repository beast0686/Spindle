// PROTOTYPE - throwaway code for Wayfinder issue #8:
// "Does a Flutter click wheel feel the same as the Swift one on both phones?"
// Not production code.

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

enum WheelZone { menu, next, previous, playPause, center }

class ClickWheelPrototype extends StatefulWidget {
  const ClickWheelPrototype({
    super.key,
    required this.diameter,
    required this.stepAngleRadians,
    required this.onRotate,
    required this.onPress,
    required this.onLongPressCenter,
  });

  final double diameter;
  final double stepAngleRadians;
  final ValueChanged<int> onRotate;
  final ValueChanged<WheelZone> onPress;
  final VoidCallback onLongPressCenter;

  @override
  State<ClickWheelPrototype> createState() => _ClickWheelPrototypeState();
}

class _ClickWheelPrototypeState extends State<ClickWheelPrototype> {
  int? _activePointerId;
  Offset? _startLocation;
  double? _lastAngle;
  double _accumulated = 0;
  double _travel = 0;
  WheelZone? _startZone;
  Timer? _holdTimer;
  bool _holdFired = false;

  double get _r => widget.diameter / 2;
  double get _centerRadius => widget.diameter * 0.1725;
  double get _labelRadius => (_r + _centerRadius) / 2;
  double get _s => widget.diameter / 240;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  double _angleOf(Offset p) => math.atan2(p.dy - _r, p.dx - _r);

  double _distanceOf(Offset p) => (p - Offset(_r, _r)).distance;

  WheelZone? _zoneAt(Offset p) {
    final d = _distanceOf(p);
    if (d <= _centerRadius) return WheelZone.center;
    if (d > _r) return null;
    final degrees = _angleOf(p) * 180 / math.pi; // 0 = right, 90 = down
    if (degrees >= -135 && degrees < -45) return WheelZone.menu;
    if (degrees >= -45 && degrees < 45) return WheelZone.next;
    if (degrees >= 45 && degrees < 135) return WheelZone.playPause;
    return WheelZone.previous;
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointerId != null) return;
    final pos = event.localPosition;
    if (_distanceOf(pos) > _r) return;

    _holdTimer?.cancel();
    setState(() {
      _activePointerId = event.pointer;
      _startLocation = pos;
      _accumulated = 0;
      _travel = 0;
      _startZone = _zoneAt(pos);
      _lastAngle = _angleOf(pos);
      _holdFired = false;
    });

    if (_startZone == WheelZone.center) {
      _holdTimer = Timer(const Duration(milliseconds: 500), () {
        if (!mounted || _startZone != WheelZone.center) return;
        _holdFired = true;
        widget.onLongPressCenter();
      });
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointerId) return;
    final last = _lastAngle;
    if (last == null) return;
    if (_startZone == WheelZone.center) return;

    final pos = event.localPosition;
    final a = _angleOf(pos);
    _lastAngle = a;
    if (_distanceOf(pos) <= widget.diameter * 0.075) return;

    var delta = a - last;
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;

    _accumulated += delta;
    _travel += delta.abs();

    while (_accumulated >= widget.stepAngleRadians) {
      _accumulated -= widget.stepAngleRadians;
      widget.onRotate(1);
    }
    while (_accumulated <= -widget.stepAngleRadians) {
      _accumulated += widget.stepAngleRadians;
      widget.onRotate(-1);
    }
  }

  void _onPointerEnd(PointerEvent event, {required bool cancelled}) {
    if (event.pointer != _activePointerId) return;
    _holdTimer?.cancel();

    if (!cancelled && !_holdFired && _startLocation != null && _startZone != null) {
      final moved = (event.localPosition - _startLocation!).distance;
      if (moved < 14 && _travel < 0.2) {
        widget.onPress(_startZone!);
      }
    }

    setState(() {
      _activePointerId = null;
      _startLocation = null;
      _lastAngle = null;
      _startZone = null;
      _holdFired = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.diameter,
      height: widget.diameter,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: (e) => _onPointerEnd(e, cancelled: false),
        onPointerCancel: (e) => _onPointerEnd(e, cancelled: true),
        child: CustomPaint(
          painter: _WheelPainter(
            r: _r,
            centerRadius: _centerRadius,
            labelRadius: _labelRadius,
            s: _s,
            centerPressed: _startZone == WheelZone.center,
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.r,
    required this.centerRadius,
    required this.labelRadius,
    required this.s,
    required this.centerPressed,
  });

  final double r;
  final double centerRadius;
  final double labelRadius;
  final double s;
  final bool centerPressed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(r, r);
    final wheelRect = Rect.fromCircle(center: center, radius: r);

    // Drop shadow
    canvas.drawShadow(
      Path()..addOval(wheelRect),
      Colors.black.withValues(alpha: 0.22),
      10 * s,
      false,
    );

    // Outer ring fill
    final ringPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF3F3F5), Color(0xFFDCDCE0)],
      ).createShader(wheelRect);
    canvas.drawCircle(center, r, ringPaint);

    // Soft top sheen
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.center,
        colors: [
          Colors.white.withValues(alpha: 0.5),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(wheelRect);
    canvas.drawCircle(center, r, sheenPaint);

    // Outer border
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * s
      ..color = const Color(0xFFB4B4BC);
    canvas.drawCircle(center, r - 1.1 * s, edgePaint);

    const labelColor = Color(0xFF5E5E66);

    // MENU label (top)
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'MENU',
        style: TextStyle(
          fontSize: 15 * s,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.6 * s,
          color: labelColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        r - textPainter.width / 2,
        r - labelRadius - textPainter.height / 2,
      ),
    );

    final glyphPaint = Paint()
      ..color = labelColor
      ..style = PaintingStyle.fill;

    // Next glyph (right): 20 x 13 design box
    _drawNextGlyph(
      canvas,
      glyphPaint,
      Rect.fromCenter(
        center: Offset(r + labelRadius, r),
        width: 20 * s,
        height: 13 * s,
      ),
    );

    // Previous glyph (left): 20 x 13 design box
    _drawPreviousGlyph(
      canvas,
      glyphPaint,
      Rect.fromCenter(
        center: Offset(r - labelRadius, r),
        width: 20 * s,
        height: 13 * s,
      ),
    );

    // Play/Pause glyph (bottom): 23 x 13 design box
    _drawPlayPauseGlyph(
      canvas,
      glyphPaint,
      Rect.fromCenter(
        center: Offset(r, r + labelRadius),
        width: 23 * s,
        height: 13 * s,
      ),
    );

    // Centre button
    final centerRect = Rect.fromCircle(center: center, radius: centerRadius);
    final centerFill = Paint()
      ..color = centerPressed ? const Color(0xFFD0D0D6) : const Color(0xFFE4E4E8);
    canvas.drawCircle(center, centerRadius, centerFill);

    // Centre edge
    canvas.drawCircle(
      center,
      centerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..color = const Color(0xFFB0B0B8),
    );

    // Inset lip
    canvas.drawCircle(
      center,
      centerRadius - 1.0 * s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.18),
            Colors.white.withValues(alpha: 0.9),
          ],
        ).createShader(centerRect),
    );
  }

  void _drawNextGlyph(Canvas canvas, Paint paint, Rect rect) {
    final x = rect.width / 20;
    final y = rect.height / 13;
    final p = Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.left, rect.top + 13 * y)
      ..lineTo(rect.left + 8 * x, rect.top + 6.5 * y)
      ..close()
      ..moveTo(rect.left + 8 * x, rect.top)
      ..lineTo(rect.left + 8 * x, rect.top + 13 * y)
      ..lineTo(rect.left + 16 * x, rect.top + 6.5 * y)
      ..close()
      ..addRect(Rect.fromLTWH(rect.left + 17.2 * x, rect.top, 2.8 * x, 13 * y));
    canvas.drawPath(p, paint);
  }

  void _drawPreviousGlyph(Canvas canvas, Paint paint, Rect rect) {
    final x = rect.width / 20;
    final y = rect.height / 13;
    final p = Path()
      ..addRect(Rect.fromLTWH(rect.left, rect.top, 2.8 * x, 13 * y))
      ..moveTo(rect.left + 12 * x, rect.top)
      ..lineTo(rect.left + 12 * x, rect.top + 13 * y)
      ..lineTo(rect.left + 4 * x, rect.top + 6.5 * y)
      ..close()
      ..moveTo(rect.left + 20 * x, rect.top)
      ..lineTo(rect.left + 20 * x, rect.top + 13 * y)
      ..lineTo(rect.left + 12 * x, rect.top + 6.5 * y)
      ..close();
    canvas.drawPath(p, paint);
  }

  void _drawPlayPauseGlyph(Canvas canvas, Paint paint, Rect rect) {
    final x = rect.width / 23;
    final y = rect.height / 13;
    final p = Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.left, rect.top + 13 * y)
      ..lineTo(rect.left + 9.5 * x, rect.top + 6.5 * y)
      ..close()
      ..addRect(Rect.fromLTWH(rect.left + 12.6 * x, rect.top, 3.6 * x, 13 * y))
      ..addRect(Rect.fromLTWH(rect.left + 19.4 * x, rect.top, 3.6 * x, 13 * y));
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) {
    return oldDelegate.centerPressed != centerPressed ||
        oldDelegate.r != r ||
        oldDelegate.s != s;
  }
}
