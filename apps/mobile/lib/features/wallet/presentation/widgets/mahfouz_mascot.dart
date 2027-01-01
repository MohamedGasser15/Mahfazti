import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/mahfouz_3d_painter.dart';

/// Emotional and behavioral states for the interactive 3D Mahfouz / محفوظ mascot.
///
/// Priority order (highest to lowest):
/// 1. [error]
/// 2. [thinking]
/// 3. [replying]
/// 4. [success]
/// 5. [photoAdded] / [photoRemoved]
/// 6. [greeting]
/// 7. [typing]
/// 8. [attentive]
/// 9. [idle]
enum MahfouzMood {
  idle,
  greeting,
  attentive,
  typing,
  thinking,
  replying,
  success,
  photoAdded,
  photoRemoved,
  error,
}

/// Priority ordering for [MahfouzMood]. Higher number = higher priority.
int mahfouzMoodPriority(MahfouzMood mood) {
  return switch (mood) {
    MahfouzMood.idle => 0,
    MahfouzMood.attentive => 1,
    MahfouzMood.typing => 2,
    MahfouzMood.greeting => 3,
    MahfouzMood.photoRemoved => 4,
    MahfouzMood.photoAdded => 5,
    MahfouzMood.success => 6,
    MahfouzMood.replying => 7,
    MahfouzMood.thinking => 8,
    MahfouzMood.error => 9,
  };
}

/// Resolves the highest-priority active mood from ongoing and transient states.
MahfouzMood resolveMahfouzMood({
  required bool isFocusedOrKeyboardOpen,
  required bool isActivelyTyping,
  required bool isThinking,
  required bool isReplying,
  MahfouzMood? transientMood,
}) {
  final candidates = <MahfouzMood>[
    MahfouzMood.idle,
    if (isFocusedOrKeyboardOpen) MahfouzMood.attentive,
    if (isFocusedOrKeyboardOpen && isActivelyTyping) MahfouzMood.typing,
    if (isReplying) MahfouzMood.replying,
    if (isThinking) MahfouzMood.thinking,
    if (transientMood != null) transientMood,
  ];

  var winner = MahfouzMood.idle;
  for (final candidate in candidates) {
    if (mahfouzMoodPriority(candidate) >= mahfouzMoodPriority(winner)) {
      winner = candidate;
    }
  }
  return winner;
}

/// Interactive, real-time 3D-shaded mascot widget for Mahfouz / محفوظ.
///
/// Features:
/// - Procedural 3D-shaded clay wallet silhouette on a transparent canvas
/// - Continuous 60/120fps eye tracking toward touch/pointer or mood targets
/// - Organic randomized blinking (with occasional double-blinks)
/// - Spring-physics playful tap jump with squash & stretch and soft landing
/// - Smooth transitions across Idle, Greeting, Attentive, Typing, Thinking,
///   Responding, Success, Photo Added/Removed, and Error states
/// - Full Reduced Motion, background/foreground lifecycle, and RTL/LTR support
/// - Zero WebView, zero heavyweight dependencies, isolated in [RepaintBoundary]
class MahfouzMascot extends StatefulWidget {
  const MahfouzMascot({
    super.key,
    required this.mood,
    this.size = 78,
    this.isRtl,
    this.interactive = true,
    this.gazeTarget,
    this.onTap,
  });

  final MahfouzMood mood;
  final double size;
  final bool? isRtl;

  /// Enables playful tap jump & pointer/touch eye tracking directly on mascot.
  final bool interactive;

  /// Optional normalized external eye gaze target in `[-1, 1]` (x right, y down).
  final Offset? gazeTarget;

  /// Optional callback fired after a playful tap on the mascot.
  final VoidCallback? onTap;

  @override
  State<MahfouzMascot> createState() => MahfouzMascotState();
}

/// Public state class so callers or tests can trigger a playful jump via key.
class MahfouzMascotState extends State<MahfouzMascot>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  Ticker? _ticker;
  Duration? _lastElapsed;
  double _time = 0.0;

  // Mood transition timer (elapsed seconds since last mood switch).
  double _moodTime = 0.0;

  // Real spring-physics jump state (height in logical px, velocity px/s).
  double _jumpY = 0.0;
  double _jumpVel = 0.0;
  double _squash = 0.0; // >0 squash wider, <0 stretch taller
  double _squashVel = 0.0;
  double _tapExcite = 0.0; // transient happy reaction boost on tap

  // Natural randomized blinking state.
  double _blinkValue = 0.0;
  double _blinkTimer = 2.6;
  bool _isBlinking = false;
  double _blinkPhase = 0.0;
  bool _queuedDoubleBlink = false;

  // Smooth continuous gaze & 3D parallax state.
  Offset? _pointerGaze;
  Timer? _pointerResetTimer;
  double _gazeX = 0.0;
  double _gazeY = 0.0;
  double _yaw = 0.0;
  double _pitch = 0.0;
  double _roll = 0.0;
  double _skewX = 0.0;
  double _eyeScale = 1.0;
  double _tapSpin = 0.0;
  double _leftArmAngle = 0.0;
  double _rightArmAngle = 0.0;
  double _cheek = 0.0;
  double _thinkingAlpha = 0.0;
  double _successGlow = 0.0;
  double _idleLookTimer = 3.5;
  Offset _idleLookTarget = Offset.zero;

  final math.Random _rng = math.Random();
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _appInForeground = true;

  final ValueNotifier<Mahfouz3DFrame> _frameNotifier =
      ValueNotifier<Mahfouz3DFrame>(const Mahfouz3DFrame());

  /// Triggers a playful spring-physics jump with anticipation squash & stretch.
  void triggerTapJump() {
    if (_reduceMotion || !_appInForeground) {
      setState(() => _tapExcite = 1.0);
      Future<void>.delayed(const Duration(milliseconds: 260), () {
        if (mounted) setState(() => _tapExcite = 0.0);
      });
      return;
    }
    // Subtle, playful hop with soft anticipation squish (not overly high).
    final sizeScale = (widget.size / 78.0).clamp(0.7, 2.2);
    _squash = 0.15;
    _squashVel = -3.4;
    _jumpVel = math.max(_jumpVel, 160.0 * sizeScale);
    _tapExcite = 1.0;
    _tapSpin = (_rng.nextBool() ? 1.0 : -1.0) * 0.10;
    HapticFeedback.lightImpact();
    _ensureTickerRunning();
  }

  /// Sets an external touch/pointer look target in widget local coordinates.
  void _updatePointerGaze(Offset localPosition) {
    final half = widget.size * 0.5;
    if (half <= 0) return;
    final nx = ((localPosition.dx - half) / half).clamp(-1.0, 1.0);
    final ny = ((localPosition.dy - half) / half).clamp(-1.0, 1.0);
    _pointerGaze = Offset(nx, ny);
    _pointerResetTimer?.cancel();
    _pointerResetTimer = Timer(const Duration(milliseconds: 1400), () {
      _pointerGaze = null;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncTickerState();
    _pushFrame();
  }

  @override
  void didUpdateWidget(covariant MahfouzMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood) {
      _moodTime = 0.0;
      if (!_reduceMotion) {
        if (widget.mood == MahfouzMood.success) {
          final sizeScale = (widget.size / 78.0).clamp(0.7, 2.2);
          _jumpVel = math.max(_jumpVel, 165.0 * sizeScale);
          _squashVel = -2.2;
        } else if (widget.mood == MahfouzMood.photoAdded) {
          final sizeScale = (widget.size / 78.0).clamp(0.7, 2.2);
          _jumpVel = math.max(_jumpVel, 115.0 * sizeScale);
        }
      }
      _pushFrame();
    }
    _syncTickerState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInForeground = state == AppLifecycleState.resumed;
    _syncTickerState();
  }

  void _syncTickerState() {
    final shouldRun = !_reduceMotion && _tickerEnabled && _appInForeground;
    if (shouldRun) {
      _ensureTickerRunning();
    } else {
      _stopTicker();
      _pushFrame();
    }
  }

  void _ensureTickerRunning() {
    final ticker = _ticker;
    if (ticker != null && !ticker.isActive) {
      _lastElapsed = null;
      ticker.start();
    }
  }

  void _stopTicker() {
    final ticker = _ticker;
    if (ticker != null && ticker.isActive) {
      ticker.stop();
    }
    _lastElapsed = null;
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;

    // Clamp dt to keep physics stable across frame drops.
    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _time += dt;
    _moodTime += dt;

    _stepPhysics(dt);
    _stepBlink(dt);
    _stepPose(dt);
    _pushFrame();
  }

  void _stepPhysics(double dt) {
    final sizeScale = (widget.size / 78.0).clamp(0.7, 2.2);
    const gravity = 820.0;

    if (_jumpY > 0 || _jumpVel > 0) {
      _jumpVel -= gravity * sizeScale * dt;
      _jumpY += _jumpVel * dt;

      // Stretch slightly on fast ascent / descent.
      final stretchTarget = (-_jumpVel.abs() / (340.0 * sizeScale)).clamp(
        -0.14,
        0.0,
      );
      _squash += (stretchTarget - _squash) * math.min(1.0, dt * 10.0);

      if (_jumpY <= 0) {
        final impact = (-_jumpVel / (220.0 * sizeScale)).clamp(0.0, 1.0);
        _jumpY = 0;
        _jumpVel = 0;
        // Soft landing squash impulse!
        _squashVel += impact * 4.8;
      }
    }

    // Damped elastic spring returning squash/stretch smoothly to 0 with jelly wobble.
    const springK = 260.0;
    const damping = 13.5;
    final springAcc = -springK * _squash - damping * _squashVel;
    _squashVel += springAcc * dt;
    _squash += _squashVel * dt;
    if (_squash.abs() < 0.001 && _squashVel.abs() < 0.001) {
      _squash = 0.0;
      _squashVel = 0.0;
    }

    // Decay playful mid-air tilt wiggle.
    if (_tapSpin.abs() > 0.001) {
      _tapSpin *= math.exp(-dt * 4.5);
    } else {
      _tapSpin = 0.0;
    }

    // Decay tap excitement smoothly.
    if (_tapExcite > 0) {
      _tapExcite = math.max(0.0, _tapExcite - dt * 1.45);
    }
  }

  void _stepBlink(double dt) {
    if (widget.mood == MahfouzMood.greeting ||
        widget.mood == MahfouzMood.success ||
        _tapExcite > 0.35) {
      _isBlinking = false;
      _blinkValue = 0.0;
      return;
    }

    if (!_isBlinking) {
      _blinkTimer -= dt;
      if (_blinkTimer <= 0) {
        _isBlinking = true;
        _blinkPhase = 0.0;
        // ~22% chance of a charming natural double-blink.
        _queuedDoubleBlink = !_queuedDoubleBlink && _rng.nextDouble() < 0.22;
      }
      return;
    }

    _blinkPhase += dt / 0.165;
    if (_blinkPhase >= 1.0) {
      _isBlinking = false;
      _blinkValue = 0.0;
      if (_queuedDoubleBlink) {
        _queuedDoubleBlink = false;
        _blinkTimer = 0.12;
      } else {
        _blinkTimer = 2.6 + _rng.nextDouble() * 3.1;
      }
    } else {
      _blinkValue = math.sin(_blinkPhase * math.pi);
    }
  }

  void _stepPose(double dt) {
    final rtl = widget.isRtl ?? Directionality.of(context) == TextDirection.rtl;
    final dir = rtl ? -1.0 : 1.0;

    // Subtle organic idle gaze wandering.
    if (widget.mood == MahfouzMood.idle && _pointerGaze == null) {
      _idleLookTimer -= dt;
      if (_idleLookTimer <= 0) {
        _idleLookTimer = 2.4 + _rng.nextDouble() * 3.0;
        if (_rng.nextDouble() < 0.45) {
          _idleLookTarget = Offset.zero;
        } else {
          _idleLookTarget = Offset(
            (_rng.nextDouble() * 2 - 1) * 0.42,
            (_rng.nextDouble() * 2 - 1) * 0.22,
          );
        }
      }
    }

    // Target gaze priority: direct pointer > external gaze > mood gaze > idle.
    Offset targetGaze;
    if (_pointerGaze != null) {
      targetGaze = _pointerGaze!;
    } else if (widget.gazeTarget != null) {
      targetGaze = widget.gazeTarget!;
    } else {
      targetGaze = switch (widget.mood) {
        MahfouzMood.attentive => Offset(0.12 * dir, 0.58),
        MahfouzMood.typing => Offset(
          0.16 * dir + math.sin(_time * 7.0) * 0.08,
          0.74,
        ),
        MahfouzMood.thinking => Offset(
          math.sin(_time * 1.4) * 0.45,
          -0.46 + math.cos(_time * 0.9) * 0.12,
        ),
        MahfouzMood.replying => Offset(0.08 * dir, 0.16),
        MahfouzMood.photoAdded => Offset(0.0, -0.18),
        MahfouzMood.error => Offset(-0.18 * dir, 0.22),
        _ => _idleLookTarget,
      };
    }

    final gazeLerp = math.min(1.0, dt * 10.5);
    _gazeX += (targetGaze.dx - _gazeX) * gazeLerp;
    _gazeY += (targetGaze.dy - _gazeY) * gazeLerp;

    // Subtle 3D head parallax follows gaze + mood posture.
    final targetYaw = (_gazeX * 0.65).clamp(-1.0, 1.0);
    final targetPitch = switch (widget.mood) {
      MahfouzMood.attentive => 0.35 + _gazeY * 0.22,
      MahfouzMood.typing => 0.48 + _gazeY * 0.22 + math.sin(_time * 8.0) * 0.06,
      MahfouzMood.thinking => -0.22 + _gazeY * 0.25,
      _ => (_gazeY * 0.45).clamp(-1.0, 1.0),
    };
    final targetRoll = switch (widget.mood) {
      MahfouzMood.thinking => math.sin(_time * 2.4) * 0.095,
      MahfouzMood.greeting => math.sin(_time * 5.8) * 0.06,
      MahfouzMood.replying => math.sin(_time * 4.8) * 0.042,
      MahfouzMood.error =>
        math.sin(_moodTime * 22.0) * math.exp(-_moodTime * 3.8) * 0.10,
      _ => _gazeX * 0.055 + math.sin(_time * 1.5) * 0.025 + _tapSpin,
    };

    // Dot-like elastic magnetic shear leans body toward touch or active state.
    final targetSkew = _pointerGaze != null
        ? (_pointerGaze!.dx * 0.085)
        : (widget.mood == MahfouzMood.thinking
              ? math.sin(_time * 1.8) * 0.05
              : (widget.mood == MahfouzMood.replying
                    ? math.sin(_time * 4.8) * 0.03
                    : 0.0));

    // Eyes widen slightly with curiosity when touched, typing, or excited.
    final targetEyeScale = (_pointerGaze != null || _tapExcite > 0.15)
        ? 1.12
        : (widget.mood == MahfouzMood.typing
              ? 1.08
              : (widget.mood == MahfouzMood.error ? 0.92 : 1.0));

    final poseLerp = math.min(1.0, dt * 10.0);
    _yaw += (targetYaw - _yaw) * poseLerp;
    _pitch += (targetPitch - _pitch) * poseLerp;
    _roll += (targetRoll - _roll) * poseLerp;
    _skewX += (targetSkew - _skewX) * poseLerp;
    _eyeScale += (targetEyeScale - _eyeScale) * math.min(1.0, dt * 9.0);

    // ONLY greeting waves the left arm up ("Hi!"). Success/tap/replying keep arms
    // relaxed with subtle natural balance so it never looks like waving "Hi" again.
    final targetLeftArm = switch (widget.mood) {
      MahfouzMood.greeting => 2.15 + math.sin(_time * 11.5) * 0.38,
      MahfouzMood.success => 0.34 + math.sin(_time * 7.0) * 0.06,
      MahfouzMood.photoAdded => 0.42,
      MahfouzMood.replying => 0.24 + math.sin(_time * 5.0) * 0.10,
      _ =>
        _jumpY > 4
            ? 0.52
            : 0.12 + math.sin(_time * 1.8) * 0.04,
    };
    final targetRightArm = switch (widget.mood) {
      MahfouzMood.success => -0.28 - math.sin(_time * 7.0) * 0.06,
      MahfouzMood.greeting => -0.22 + math.sin(_time * 5.0) * 0.08,
      _ => _jumpY > 4 ? -0.45 : -0.06 - math.sin(_time * 1.8) * 0.04,
    };

    final armLerp = math.min(1.0, dt * 11.0);
    _leftArmAngle += (targetLeftArm - _leftArmAngle) * armLerp;
    _rightArmAngle += (targetRightArm - _rightArmAngle) * armLerp;

    // Soft blush & overlays.
    final targetCheek =
        (widget.mood == MahfouzMood.greeting ||
            widget.mood == MahfouzMood.success ||
            widget.mood == MahfouzMood.photoAdded ||
            _tapExcite > 0.2)
        ? 1.0
        : 0.28;
    _cheek += (targetCheek - _cheek) * math.min(1.0, dt * 6.0);

    final targetThink = widget.mood == MahfouzMood.thinking ? 1.0 : 0.0;
    _thinkingAlpha += (targetThink - _thinkingAlpha) * math.min(1.0, dt * 7.0);

    _successGlow = 0.0;
  }

  void _pushFrame() {
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rtl = widget.isRtl ?? Directionality.of(context) == TextDirection.rtl;
    final dir = rtl ? -1.0 : 1.0;

    final expression = switch (widget.mood) {
      MahfouzMood.greeting ||
      MahfouzMood.success ||
      MahfouzMood.photoAdded => MahfouzFaceExpression.happy,
      MahfouzMood.thinking => MahfouzFaceExpression.thinking,
      MahfouzMood.replying => MahfouzFaceExpression.responding,
      MahfouzMood.error => MahfouzFaceExpression.gentleError,
      MahfouzMood.attentive || MahfouzMood.typing => MahfouzFaceExpression.curious,
      _ =>
        _tapExcite > 0.15
            ? MahfouzFaceExpression.happy
            : MahfouzFaceExpression.neutral,
    };

    if (_reduceMotion) {
      _frameNotifier.value = Mahfouz3DFrame(
        gazeX: widget.mood == MahfouzMood.thinking ? 0.25 : 0.0,
        gazeY:
            (widget.mood == MahfouzMood.attentive ||
                widget.mood == MahfouzMood.typing)
            ? 0.55
            : (widget.mood == MahfouzMood.thinking ? -0.35 : 0.0),
        pitch:
            (widget.mood == MahfouzMood.attentive ||
                widget.mood == MahfouzMood.typing)
            ? 0.25
            : 0.0,
        leftArmAngle: widget.mood == MahfouzMood.greeting ? 2.15 : 0.12,
        cheekIntensity:
            (widget.mood == MahfouzMood.greeting ||
                widget.mood == MahfouzMood.success ||
                _tapExcite > 0.15)
            ? 1.0
            : 0.25,
        thinkingAlpha: widget.mood == MahfouzMood.thinking ? 0.85 : 0.0,
        mouthOpen: widget.mood == MahfouzMood.success ? 0.55 : 0.0,
        expression: expression,
        isDark: isDark,
      );
      return;
    }

    // Gentle breathing oscillation layered subtly underneath physics.
    final breathRate = widget.mood == MahfouzMood.typing ? 6.2 : 2.3;
    final breath = math.sin(_time * breathRate);
    final breathOffsetY = widget.mood == MahfouzMood.idle
        ? breath * 2.1
        : (widget.mood == MahfouzMood.replying
              ? -math.sin(_time * 5.2).abs() * 2.6
              : (widget.mood == MahfouzMood.thinking
                    ? math.sin(_time * 2.4) * 2.0
                    : breath * 1.2));
    final errorShakeX = widget.mood == MahfouzMood.error
        ? math.sin(_moodTime * 28.0) * math.exp(-_moodTime * 4.0) * 4.0
        : 0.0;

    final sx = 1.0 + _squash + breath * 0.018;
    final sy = 1.0 - _squash * 0.92 - breath * 0.020;

    // Subtle horizontal magnetic pull toward touch pointer (feels super alive like Dot).
    final pullX = _pointerGaze != null ? _pointerGaze!.dx * 4.5 : 0.0;
    final pullY = _pointerGaze != null ? _pointerGaze!.dy * 2.8 : 0.0;

    _frameNotifier.value = Mahfouz3DFrame(
      offsetX:
          errorShakeX +
          pullX +
          (widget.mood == MahfouzMood.typing ? 0.6 * dir : 0),
      offsetY: breathOffsetY + pullY,
      jumpHeight: _jumpY,
      scaleX: sx.clamp(0.78, 1.28),
      scaleY: sy.clamp(0.78, 1.28),
      yaw: _yaw,
      pitch: _pitch,
      roll: _roll,
      skewX: _skewX,
      eyeScale: _eyeScale,
      gazeX: _gazeX,
      gazeY: _gazeY,
      blink: _blinkValue,
      mouthOpen: widget.mood == MahfouzMood.replying
          ? 0.95
          : (widget.mood == MahfouzMood.success ||
                    widget.mood == MahfouzMood.greeting ||
                    _tapExcite > 0.25
                ? 0.65
                : 0.0),
      mouthPhase: _time * 11.5,
      leftArmAngle: _leftArmAngle,
      rightArmAngle: _rightArmAngle,
      cheekIntensity: _cheek,
      thinkingOrbit: (_time * 0.55) % 1.0,
      thinkingAlpha: _thinkingAlpha,
      successGlow: _successGlow,
      expression: expression,
      isDark: isDark,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pointerResetTimer?.cancel();
    _stopTicker();
    _ticker?.dispose();
    _frameNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canvas = RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: ValueListenableBuilder<Mahfouz3DFrame>(
          valueListenable: _frameNotifier,
          builder: (context, frame, _) {
            return CustomPaint(
              painter: Mahfouz3DPainter(frame: frame),
              isComplex: true,
              willChange: !_reduceMotion,
            );
          },
        ),
      ),
    );

    if (!widget.interactive) return canvas;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _updatePointerGaze(event.localPosition),
      onPointerMove: (event) => _updatePointerGaze(event.localPosition),
      onPointerHover: (event) => _updatePointerGaze(event.localPosition),
      onPointerUp: (_) {
        _pointerResetTimer?.cancel();
        _pointerResetTimer = Timer(const Duration(milliseconds: 900), () {
          _pointerGaze = null;
        });
      },
      onPointerCancel: (_) => _pointerGaze = null,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          triggerTapJump();
          widget.onTap?.call();
        },
        child: Semantics(
          label: widget.isRtl == true ? 'محفوظ' : 'Mahfouz',
          button: true,
          child: canvas,
        ),
      ),
    );
  }
}
