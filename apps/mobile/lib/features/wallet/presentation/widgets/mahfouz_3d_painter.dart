import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Expression presets rendered procedurally by [Mahfouz3DPainter].
enum MahfouzFaceExpression {
  neutral,
  happy,
  curious,
  thinking,
  responding,
  gentleError,
}

/// Immutable frame snapshot passed to [Mahfouz3DPainter].
///
/// Keeping all animated values in a single value object allows the painter to
/// stay pure, predictable, and cheap to repaint at 60/120fps.
class Mahfouz3DFrame {
  const Mahfouz3DFrame({
    this.offsetX = 0,
    this.offsetY = 0,
    this.jumpHeight = 0,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.yaw = 0.0,
    this.pitch = 0.0,
    this.roll = 0.0,
    this.gazeX = 0.0,
    this.gazeY = 0.0,
    this.blink = 0.0,
    this.mouthOpen = 0.0,
    this.mouthPhase = 0.0,
    this.leftArmAngle = 0.0,
    this.rightArmAngle = 0.0,
    this.cheekIntensity = 0.0,
    this.thinkingOrbit = 0.0,
    this.thinkingAlpha = 0.0,
    this.successGlow = 0.0,
    this.skewX = 0.0,
    this.eyeScale = 1.0,
    this.expression = MahfouzFaceExpression.neutral,
    this.isDark = false,
  });

  final double offsetX;
  final double offsetY;

  /// Elevation above the resting ground plane (in logical pixels, >= 0).
  final double jumpHeight;
  final double scaleX;
  final double scaleY;

  /// Subtle 3D head/body parallax angles in [-1, 1] (roughly radians * 0.25).
  final double yaw;
  final double pitch;
  final double roll;

  /// Continuous eye gaze target in [-1, 1] (x right, y down).
  final double gazeX;
  final double gazeY;

  /// Eyelid closure in [0, 1] (0 open, 1 closed).
  final double blink;

  /// Speaking/exclaiming mouth openness in [0, 1].
  final double mouthOpen;

  /// Continuous phase for speaking mouth animation.
  final double mouthPhase;

  /// Side arm rotations in radians (0 = relaxed down for right, raised wave for left).
  final double leftArmAngle;
  final double rightArmAngle;

  /// Soft blush opacity factor in [0, 1].
  final double cheekIntensity;

  /// Continuous phase for optional thinking orbital dots.
  final double thinkingOrbit;
  final double thinkingAlpha;

  /// Subtle soft halo pulse in [0, 1] during success reaction.
  final double successGlow;

  /// Horizontal elastic shear for Dot-like magnetic lean & wiggle.
  final double skewX;

  /// Dynamic eye size scale (widens curiously on tap/hover, narrows softly on error).
  final double eyeScale;

  final MahfouzFaceExpression expression;
  final bool isDark;
}

/// Real-time procedural 3D-shaded clay renderer for Mahfouz / محفوظ.
///
/// Renders directly on a transparent canvas using multi-layer gradients,
/// parallax depth offsets, soft rim lighting, specular eye catchlights, and
/// a dynamic contact shadow — zero WebView, zero heavy 3D engine dependencies.
class Mahfouz3DPainter extends CustomPainter {
  const Mahfouz3DPainter({required this.frame});

  final Mahfouz3DFrame frame;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = math.min(w, h);
    if (unit <= 0) return;

    final cx = w * 0.5 + frame.offsetX;
    // Resting vertical anchor leaves room above for jump and below for shadow.
    final groundY = h * 0.885;
    final baseCenterY = h * 0.525;

    final palette = _MahfouzPalette.forBrightness(frame.isDark);

    // 1. Dynamic contact shadow on the ground plane (shrinks & softens on jump).
    _drawGroundShadow(canvas, cx, groundY, unit, palette);

    // 2. Soft ground contact shadow & body rendering (no green glow halo).

    // Transform into character local space (anchored near bottom feet for squash/stretch).
    canvas.save();
    final pivotY = baseCenterY + unit * 0.30;
    canvas.translate(cx, pivotY - frame.jumpHeight + frame.offsetY);
    canvas.rotate(frame.roll);
    if (frame.skewX.abs() > 0.001) {
      canvas.transform(Matrix4.skewX(frame.skewX).storage);
    }
    canvas.scale(frame.scaleX, frame.scaleY);
    canvas.translate(0, -unit * 0.30);

    // Parallax helper (positive depth = closer to viewer).
    Offset pOff(double depth) => Offset(
      frame.yaw * unit * 0.055 * depth,
      frame.pitch * unit * 0.045 * depth,
    );

    final bodyW = unit * 0.62;
    final bodyH = unit * 0.54;
    final bodyRadius = unit * 0.165;

    // 3. Soft plush feet (drawn behind body base).
    _drawFeet(canvas, unit, bodyH, pOff(-0.3), palette);

    // 4. Side arms (left arm can wave independently!).
    _drawArms(canvas, unit, bodyW, bodyH, pOff(0.05), palette);

    // 5. Rear 3D extruded wallet shell thickness.
    final shellShift = pOff(-0.65);
    final backRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(shellShift.dx - unit * 0.015, shellShift.dy - unit * 0.025),
        width: bodyW * 1.01,
        height: bodyH * 1.01,
      ),
      Radius.circular(bodyRadius * 1.02),
    );
    _drawWalletShell(canvas, backRect, palette);

    // 6. Tucked-in rounded cards peeking out the top of the wallet.
    _drawCards(canvas, unit, bodyW, bodyH, pOff(-0.35), palette);

    // 7. Front rounded clay body face with multi-layer shading & rim light.
    final faceOff = pOff(0.45);
    final faceRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: faceOff,
        width: bodyW,
        height: bodyH,
      ),
      Radius.circular(bodyRadius),
    );
    _drawFrontBody(canvas, faceRect, unit, palette);

    // 8. Embossed leather stitching along the front border.
    _drawStitching(canvas, faceRect, unit, palette);

    // 9. Expressive soft rosy cheeks (subtle on happy/greeting/success).
    if (frame.cheekIntensity > 0.01) {
      _drawCheeks(canvas, faceOff, unit, palette);
    }

    // 10. Expressive glossy 3D eyes with real-time gaze tracking & blinking.
    _drawEyes(canvas, pOff(0.95), unit, palette);

    // 11. Animated expressive mouth.
    _drawMouth(canvas, pOff(0.95), unit, palette);

    // 12. 3D clasp strap & metallic snap button on the right side.
    _drawClasp(canvas, faceRect, pOff(1.25), unit, palette);

    canvas.restore();

    // 13. Subtle floating thinking dots (ChatGPT Dot–inspired minimal cue).
    if (frame.thinkingAlpha > 0.02) {
      _drawThinkingDots(canvas, cx, baseCenterY - frame.jumpHeight, unit, palette);
    }
  }

  void _drawGroundShadow(
    Canvas canvas,
    double cx,
    double groundY,
    double unit,
    _MahfouzPalette palette,
  ) {
    final liftFactor = (1.0 - (frame.jumpHeight / (unit * 0.45))).clamp(0.32, 1.0);
    final shadowW = unit * 0.48 * liftFactor * (0.9 + frame.scaleX * 0.12);
    final shadowH = unit * 0.085 * liftFactor;
    final shadowRect = Rect.fromCenter(
      center: Offset(cx + frame.yaw * unit * 0.02, groundY),
      width: shadowW,
      height: shadowH,
    );
    final alpha = palette.shadowAlpha * liftFactor * liftFactor;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.black.withValues(alpha: alpha),
          Colors.black.withValues(alpha: alpha * 0.35),
          Colors.black.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(shadowRect);
    canvas.drawOval(shadowRect, paint);
  }

  void _drawFeet(
    Canvas canvas,
    double unit,
    double bodyH,
    Offset offset,
    _MahfouzPalette palette,
  ) {
    final tuck = (frame.jumpHeight / (unit * 0.35)).clamp(0.0, 1.0) * unit * 0.03;
    final footY = offset.dy + bodyH * 0.5 + unit * 0.015 - tuck;
    final footW = unit * 0.135;
    final footH = unit * 0.11;
    final spacing = unit * 0.14;

    for (final sign in const [-1.0, 1.0]) {
      final center = Offset(offset.dx + sign * spacing, footY);
      final rect = Rect.fromCenter(center: center, width: footW, height: footH);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(unit * 0.04),
        topRight: Radius.circular(unit * 0.04),
        bottomLeft: Radius.circular(unit * 0.065),
        bottomRight: Radius.circular(unit * 0.065),
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.footTop, palette.footBottom],
        ).createShader(rect);
      canvas.drawRRect(rrect, paint);
    }
  }

  void _drawArms(
    Canvas canvas,
    double unit,
    double bodyW,
    double bodyH,
    Offset offset,
    _MahfouzPalette palette,
  ) {
    final armW = unit * 0.115;
    final armH = unit * 0.185;

    // Left arm (waves playfully in greeting/success/responding).
    canvas.save();
    final leftShoulder = Offset(
      offset.dx - bodyW * 0.47,
      offset.dy + bodyH * 0.04,
    );
    canvas.translate(leftShoulder.dx, leftShoulder.dy);
    canvas.rotate(frame.leftArmAngle);
    final leftRect = Rect.fromCenter(
      center: Offset(-armW * 0.42, armH * 0.18),
      width: armW,
      height: armH,
    );
    final leftRRect = RRect.fromRectAndRadius(
      leftRect,
      Radius.circular(armW * 0.5),
    );
    canvas.drawRRect(
      leftRRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.0,
          colors: [palette.bodyHighlight, palette.bodyShadow],
        ).createShader(leftRect),
    );
    canvas.restore();

    // Right arm (relaxed alongside clasp).
    canvas.save();
    final rightShoulder = Offset(
      offset.dx + bodyW * 0.48,
      offset.dy + bodyH * 0.10,
    );
    canvas.translate(rightShoulder.dx, rightShoulder.dy);
    canvas.rotate(frame.rightArmAngle);
    final rightRect = Rect.fromCenter(
      center: Offset(armW * 0.36, armH * 0.22),
      width: armW * 0.94,
      height: armH * 0.92,
    );
    final rightRRect = RRect.fromRectAndRadius(
      rightRect,
      Radius.circular(armW * 0.48),
    );
    canvas.drawRRect(
      rightRRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.45),
          radius: 1.0,
          colors: [palette.bodyHighlight, palette.bodyShadow],
        ).createShader(rightRect),
    );
    canvas.restore();
  }

  void _drawWalletShell(
    Canvas canvas,
    RRect shellRect,
    _MahfouzPalette palette,
  ) {
    final rect = shellRect.outerRect;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [palette.shellTop, palette.shellBottom],
      ).createShader(rect);
    canvas.drawRRect(shellRect, paint);
  }

  void _drawCards(
    Canvas canvas,
    double unit,
    double bodyW,
    double bodyH,
    Offset offset,
    _MahfouzPalette palette,
  ) {
    // Back card (slightly taller, rotated subtly, darker graphite tone).
    canvas.save();
    canvas.translate(offset.dx - unit * 0.01, offset.dy - bodyH * 0.46);
    canvas.rotate(-0.14 + frame.yaw * 0.04);
    final backCardRect = Rect.fromCenter(
      center: Offset(0, -unit * 0.04),
      width: bodyW * 0.72,
      height: unit * 0.20,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(backCardRect, Radius.circular(unit * 0.055)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.cardBackTop, palette.cardBackBottom],
        ).createShader(backCardRect),
    );
    canvas.restore();

    // Front card (lighter silver/cream peeking out in front).
    canvas.save();
    canvas.translate(offset.dx + unit * 0.03, offset.dy - bodyH * 0.42);
    canvas.rotate(-0.08 + frame.yaw * 0.05);
    final frontCardRect = Rect.fromCenter(
      center: Offset(0, -unit * 0.015),
      width: bodyW * 0.70,
      height: unit * 0.17,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frontCardRect, Radius.circular(unit * 0.05)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.cardFrontTop, palette.cardFrontBottom],
        ).createShader(frontCardRect),
    );
    canvas.restore();
  }

  void _drawFrontBody(
    Canvas canvas,
    RRect faceRect,
    double unit,
    _MahfouzPalette palette,
  ) {
    final rect = faceRect.outerRect;

    // Base soft clay gradient (key light from top-left).
    final basePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.38, -0.52),
        radius: 1.38,
        colors: [
          palette.bodyHighlight,
          palette.bodyMid,
          palette.bodyShadow,
        ],
        stops: const [0.0, 0.56, 1.0],
      ).createShader(rect);
    canvas.drawRRect(faceRect, basePaint);

    // Subtle specular sheen band across top forehead.
    canvas.save();
    canvas.clipRRect(faceRect);
    final sheenRect = Rect.fromCenter(
      center: Offset(rect.center.dx - unit * 0.08, rect.top + unit * 0.07),
      width: rect.width * 0.85,
      height: unit * 0.18,
    );
    final sheenPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: palette.isDark ? 0.28 : 0.65),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(sheenRect);
    canvas.drawOval(sheenRect, sheenPaint);
    canvas.restore();

    // Soft rim edge stroke for crisp 3D definition in both light & dark mode.
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, unit * 0.012)
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: palette.isDark ? 0.55 : 0.85),
          palette.rimDark.withValues(alpha: palette.isDark ? 0.35 : 0.22),
        ],
      ).createShader(rect);
    canvas.drawRRect(faceRect, borderPaint);
  }

  void _drawStitching(
    Canvas canvas,
    RRect faceRect,
    double unit,
    _MahfouzPalette palette,
  ) {
    final inset = unit * 0.042;
    final stitchRRect = faceRect.deflate(inset);
    final path = Path()..addRRect(stitchRRect);
    final metrics = path.computeMetrics();
    final dashLen = unit * 0.028;
    final gapLen = unit * 0.026;
    final paint = Paint()
      ..color = palette.stitch
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.9, unit * 0.013)
      ..strokeCap = StrokeCap.round;

    for (final metric in metrics) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = math.min(dist + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dashLen + gapLen;
      }
    }
  }

  void _drawCheeks(
    Canvas canvas,
    Offset center,
    double unit,
    _MahfouzPalette palette,
  ) {
    final alpha = (0.34 * frame.cheekIntensity).clamp(0.0, 0.38);
    final paint = Paint()..color = palette.cheek.withValues(alpha: alpha);
    final cheekY = center.dy + unit * 0.055;
    final cheekX = unit * 0.165;
    for (final sign in const [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx + sign * cheekX, cheekY),
          width: unit * 0.085,
          height: unit * 0.046,
        ),
        paint,
      );
    }
  }

  void _drawEyes(
    Canvas canvas,
    Offset faceCenter,
    double unit,
    _MahfouzPalette palette,
  ) {
    final eyeSpacing = unit * 0.115;
    final gazeShiftX = frame.gazeX.clamp(-1.0, 1.0) * unit * 0.042;
    final gazeShiftY = frame.gazeY.clamp(-1.0, 1.0) * unit * 0.032;
    final baseY = faceCenter.dy - unit * 0.015 + gazeShiftY;

    final isHappyClosed =
        frame.expression == MahfouzFaceExpression.happy && frame.blink < 0.05;
    final isBlinking = frame.blink > 0.72;

    final eyeW = unit * 0.072 * frame.eyeScale;
    final eyeH = unit *
        0.098 *
        frame.eyeScale *
        (1.0 - frame.blink * 0.88).clamp(0.12, 1.0);

    for (final sign in const [-1.0, 1.0]) {
      final ex = faceCenter.dx + sign * eyeSpacing + gazeShiftX;

      if (isHappyClosed) {
        // Warm joyful curved closed eyes (^ ^).
        final arcPaint = Paint()
          ..color = palette.eye
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.8, unit * 0.026)
          ..strokeCap = StrokeCap.round;
        final arcPath = Path()
          ..moveTo(ex - eyeW * 0.56, baseY + eyeW * 0.14)
          ..quadraticBezierTo(
            ex,
            baseY - eyeW * 0.58,
            ex + eyeW * 0.56,
            baseY + eyeW * 0.14,
          );
        canvas.drawPath(arcPath, arcPaint);
        continue;
      }

      if (isBlinking) {
        // Soft natural closed eyelid line.
        final lidPaint = Paint()
          ..color = palette.eye
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, unit * 0.022)
          ..strokeCap = StrokeCap.round;
        final lidPath = Path()
          ..moveTo(ex - eyeW * 0.52, baseY + unit * 0.008)
          ..quadraticBezierTo(
            ex,
            baseY + unit * 0.026,
            ex + eyeW * 0.52,
            baseY + unit * 0.008,
          );
        canvas.drawPath(lidPath, lidPaint);
        continue;
      }

      // Expressive gentle tilt for error/thinking.
      canvas.save();
      canvas.translate(ex, baseY);
      if (frame.expression == MahfouzFaceExpression.gentleError) {
        canvas.rotate(sign * 0.18);
      } else if (frame.expression == MahfouzFaceExpression.thinking) {
        canvas.scale(0.95, 0.90);
      }

      // Glossy dark rounded eye with subtle internal vertical shading.
      final eyeRect = Rect.fromCenter(
        center: Offset.zero,
        width: eyeW,
        height: eyeH,
      );
      final eyeRRect = RRect.fromRectAndRadius(
        eyeRect,
        Radius.circular(eyeW * 0.5),
      );
      canvas.drawRRect(
        eyeRRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.eyeTop, palette.eye],
          ).createShader(eyeRect),
      );

      // Primary specular catchlight (shifts subtly toward gaze).
      if (eyeH > unit * 0.03) {
        canvas.drawCircle(
          Offset(
            -eyeW * 0.16 + frame.gazeX * unit * 0.007,
            -eyeH * 0.22 + frame.gazeY * unit * 0.006,
          ),
          math.max(0.9, unit * 0.015),
          Paint()..color = Colors.white.withValues(alpha: 0.92),
        );
        // Tiny secondary catchlight for crisp Dot-like depth.
        canvas.drawCircle(
          Offset(eyeW * 0.16, eyeH * 0.22),
          math.max(0.55, unit * 0.007),
          Paint()..color = Colors.white.withValues(alpha: 0.45),
        );
      }
      canvas.restore();
    }
  }

  void _drawMouth(
    Canvas canvas,
    Offset faceCenter,
    double unit,
    _MahfouzPalette palette,
  ) {
    final gazeShiftX = frame.gazeX.clamp(-1.0, 1.0) * unit * 0.022;
    final gazeShiftY = frame.gazeY.clamp(-1.0, 1.0) * unit * 0.016;
    final mx = faceCenter.dx + gazeShiftX;
    final my = faceCenter.dy + unit * 0.068 + gazeShiftY;

    final strokePaint = Paint()
      ..color = palette.eye
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, unit * 0.023)
      ..strokeCap = StrokeCap.round;

    switch (frame.expression) {
      case MahfouzFaceExpression.thinking:
        // Small thoughtful rounded 'o' offset slightly to the side.
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(mx + unit * 0.012, my + unit * 0.004),
            width: unit * 0.044,
            height: unit * 0.036,
          ),
          strokePaint..style = PaintingStyle.fill,
        );
        break;

      case MahfouzFaceExpression.responding:
        // Gentle animated speaking mouth oscillating smoothly.
        final openAmt = (0.35 + 0.65 * math.sin(frame.mouthPhase).abs()) *
            (frame.mouthOpen.clamp(0.2, 1.0));
        final mouthRect = Rect.fromCenter(
          center: Offset(mx, my + unit * 0.006),
          width: unit * 0.068,
          height: unit * (0.022 + openAmt * 0.042),
        );
        canvas.drawOval(mouthRect, Paint()..color = palette.eye);
        break;

      case MahfouzFaceExpression.happy:
        // Wide joyful smile with soft warm tongue hint.
        final smilePath = Path()
          ..moveTo(mx - unit * 0.056, my - unit * 0.012)
          ..quadraticBezierTo(
            mx,
            my + unit * 0.058,
            mx + unit * 0.056,
            my - unit * 0.012,
          );
        if (frame.mouthOpen > 0.25) {
          smilePath.close();
          canvas.drawPath(smilePath, Paint()..color = palette.eye);
          canvas.save();
          canvas.clipPath(smilePath);
          canvas.drawCircle(
            Offset(mx, my + unit * 0.042),
            unit * 0.032,
            Paint()..color = palette.tongue,
          );
          canvas.restore();
        } else {
          canvas.drawPath(smilePath, strokePaint);
        }
        break;

      case MahfouzFaceExpression.gentleError:
        // Understated gentle little inverted arc (not harsh).
        final errPath = Path()
          ..moveTo(mx - unit * 0.042, my + unit * 0.018)
          ..quadraticBezierTo(
            mx,
            my - unit * 0.012,
            mx + unit * 0.042,
            my + unit * 0.018,
          );
        canvas.drawPath(errPath, strokePaint);
        break;

      case MahfouzFaceExpression.curious:
      case MahfouzFaceExpression.neutral:
        final width = frame.expression == MahfouzFaceExpression.curious
            ? unit * 0.042
            : unit * 0.048;
        final curve = frame.expression == MahfouzFaceExpression.curious
            ? unit * 0.026
            : unit * 0.038;
        final path = Path()
          ..moveTo(mx - width, my - unit * 0.008)
          ..quadraticBezierTo(mx, my + curve, mx + width, my - unit * 0.008);
        canvas.drawPath(path, strokePaint);
        break;
    }
  }

  void _drawClasp(
    Canvas canvas,
    RRect faceRect,
    Offset claspOff,
    double unit,
    _MahfouzPalette palette,
  ) {
    final claspW = unit * 0.21;
    final claspH = unit * 0.145;
    final claspCenter = Offset(
      faceRect.right - claspW * 0.32 + claspOff.dx * 0.18,
      faceRect.center.dy + unit * 0.005 + claspOff.dy * 0.18,
    );
    final claspRect = Rect.fromCenter(
      center: claspCenter,
      width: claspW,
      height: claspH,
    );
    final claspRRect = RRect.fromRectAndCorners(
      claspRect,
      topLeft: Radius.circular(claspH * 0.48),
      bottomLeft: Radius.circular(claspH * 0.48),
      topRight: Radius.circular(unit * 0.028),
      bottomRight: Radius.circular(unit * 0.028),
    );

    // Subtle drop shadow under the clasp strap for 3D layering.
    canvas.drawRRect(
      claspRRect.shift(Offset(-unit * 0.008, unit * 0.018)),
      Paint()..color = Colors.black.withValues(alpha: palette.isDark ? 0.30 : 0.14),
    );

    // Clasp leather body.
    canvas.drawRRect(
      claspRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.claspTop, palette.claspBottom],
        ).createShader(claspRect),
    );

    // Glossy metallic snap button.
    final snapCenter = Offset(claspCenter.dx - claspW * 0.14, claspCenter.dy);
    final snapR = unit * 0.036;
    canvas.drawCircle(
      snapCenter.translate(0, unit * 0.008),
      snapR,
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      snapCenter,
      snapR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 1.0,
          colors: [palette.snapHighlight, palette.snapShadow],
        ).createShader(Rect.fromCircle(center: snapCenter, radius: snapR)),
    );
  }

  void _drawThinkingDots(
    Canvas canvas,
    double cx,
    double cy,
    double unit,
    _MahfouzPalette palette,
  ) {
    final baseOrigin = Offset(cx + unit * 0.31, cy - unit * 0.34);
    for (int i = 0; i < 3; i++) {
      final phase = frame.thinkingOrbit * math.pi * 2 + i * 1.15;
      final bob = math.sin(phase) * unit * 0.028;
      final r = unit * (0.017 + (i == 1 ? 0.006 : 0.0));
      final alpha = (0.35 + 0.55 * (0.5 + 0.5 * math.sin(phase))) *
          frame.thinkingAlpha;
      canvas.drawCircle(
        Offset(baseOrigin.dx + (i - 1) * unit * 0.056, baseOrigin.dy + bob),
        r,
        Paint()..color = palette.thinkingDot.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant Mahfouz3DPainter oldDelegate) => true;
}

class _MahfouzPalette {
  const _MahfouzPalette({
    required this.isDark,
    required this.bodyHighlight,
    required this.bodyMid,
    required this.bodyShadow,
    required this.rimDark,
    required this.shellTop,
    required this.shellBottom,
    required this.cardBackTop,
    required this.cardBackBottom,
    required this.cardFrontTop,
    required this.cardFrontBottom,
    required this.footTop,
    required this.footBottom,
    required this.claspTop,
    required this.claspBottom,
    required this.snapHighlight,
    required this.snapShadow,
    required this.stitch,
    required this.eyeTop,
    required this.eye,
    required this.cheek,
    required this.tongue,
    required this.thinkingDot,
    required this.successGlow,
    required this.shadowAlpha,
  });

  final bool isDark;
  final Color bodyHighlight;
  final Color bodyMid;
  final Color bodyShadow;
  final Color rimDark;
  final Color shellTop;
  final Color shellBottom;
  final Color cardBackTop;
  final Color cardBackBottom;
  final Color cardFrontTop;
  final Color cardFrontBottom;
  final Color footTop;
  final Color footBottom;
  final Color claspTop;
  final Color claspBottom;
  final Color snapHighlight;
  final Color snapShadow;
  final Color stitch;
  final Color eyeTop;
  final Color eye;
  final Color cheek;
  final Color tongue;
  final Color thinkingDot;
  final Color successGlow;
  final double shadowAlpha;

  factory _MahfouzPalette.forBrightness(bool isDark) {
    if (isDark) {
      return const _MahfouzPalette(
        isDark: true,
        bodyHighlight: Color(0xFFFFFFFF),
        bodyMid: Color(0xFFF2F2F5),
        bodyShadow: Color(0xFFD1D1D6),
        rimDark: Color(0xFF8E8E93),
        shellTop: Color(0xFFE5E5EA),
        shellBottom: Color(0xFFAEAEB2),
        cardBackTop: Color(0xFF98989D),
        cardBackBottom: Color(0xFF7C7C82),
        cardFrontTop: Color(0xFFFFFFFF),
        cardFrontBottom: Color(0xFFE5E5EA),
        footTop: Color(0xFFE5E5EA),
        footBottom: Color(0xFFB5B5BC),
        claspTop: Color(0xFF9A9AA0),
        claspBottom: Color(0xFF78787D),
        snapHighlight: Color(0xFFFFFFFF),
        snapShadow: Color(0xFFD1D1D6),
        stitch: Color(0xFFA1A1A6),
        eyeTop: Color(0xFF2C2C2E),
        eye: Color(0xFF141416),
        cheek: Color(0x00000000),
        tongue: Color(0xFF52525B),
        thinkingDot: Color(0xFFF4F4F5),
        successGlow: Color(0x00000000),
        shadowAlpha: 0.36,
      );
    }
    return const _MahfouzPalette(
      isDark: false,
      bodyHighlight: Color(0xFFFFFFFF),
      bodyMid: Color(0xFFF5F5F7),
      bodyShadow: Color(0xFFD8D8DD),
      rimDark: Color(0xFFA1A1AA),
      shellTop: Color(0xFFECECEF),
      shellBottom: Color(0xFFC4C4CA),
      cardBackTop: Color(0xFF9A9AA0),
      cardBackBottom: Color(0xFF7C7C82),
      cardFrontTop: Color(0xFFFFFFFF),
      cardFrontBottom: Color(0xFFE6E6EB),
      footTop: Color(0xFFECECEF),
      footBottom: Color(0xFFC4C4CA),
      claspTop: Color(0xFF9A9AA0),
      claspBottom: Color(0xFF7A7A80),
      snapHighlight: Color(0xFFFFFFFF),
      snapShadow: Color(0xFFD4D4D8),
      stitch: Color(0xFFAEAEB2),
      eyeTop: Color(0xFF2C2C2E),
      eye: Color(0xFF141416),
      cheek: Color(0x00000000),
      tongue: Color(0xFF52525B),
      thinkingDot: Color(0xFF52525B),
      successGlow: Color(0x00000000),
      shadowAlpha: 0.18,
    );
  }
}
