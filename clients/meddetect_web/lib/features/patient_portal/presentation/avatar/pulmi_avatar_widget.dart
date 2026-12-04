import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

enum PulmiMood {
  happy,
  listening,
  thinking,
  speaking,
  breathing,
}

class PulmiAvatarWidget extends StatefulWidget {
  final double size;
  final PulmiMood mood;
  final Color primaryColor;
  final Color accentColor;
  final String accessory; // 'none', 'stethoscope', 'glasses', 'scarf'
  final VoidCallback? onTap;
  final bool interactive;
  final bool showInteractiveHud;

  const PulmiAvatarWidget({
    super.key,
    this.size = 380,
    this.mood = PulmiMood.happy,
    this.primaryColor = const Color(0xFF0D9488),
    this.accentColor = const Color(0xFF2DD4BF),
    this.accessory = 'stethoscope',
    this.onTap,
    this.interactive = true,
    this.showInteractiveHud = true,
  });

  @override
  State<PulmiAvatarWidget> createState() => _PulmiAvatarWidgetState();
}

class _PulmiAvatarWidgetState extends State<PulmiAvatarWidget> with TickerProviderStateMixin {
  late AnimationController _floatController;
  late AnimationController _breathController;
  late AnimationController _blinkController;
  late AnimationController _speakController;
  late AnimationController _bounceController;
  late AnimationController _auraController;

  bool _isBlinking = false;
  bool _isHovered = false;
  int _tapCount = 0;
  Offset _lookOffset = Offset.zero; // -1..1 normalized eye tracking
  String? _reactionBadgeText;

  Timer? _blinkTimer;
  Timer? _blinkResetTimer;
  Timer? _reactionTimer;

  static const List<String> _reactions = [
    '¡Estoy escuchándote en vivo! Cuéntame qué sientes 🎤',
    '¡Aquí estoy para orientarte y armar el informe para tu doctora! 💚',
  ];

  @override
  void initState() {
    super.initState();

    // Floating motion
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    // Natural breathing expansion
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat(reverse: true);

    // Speaking mouth & equalizer animation
    _speakController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..repeat(reverse: true);

    // Quick bounce & wave when tapped
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    // Continuous sonar/aura rings & floating oxygen particles
    _auraController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    // Periodic blinking
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    _scheduleNextBlink();
  }

  void _scheduleNextBlink() {
    if (!mounted) return;
    _blinkTimer?.cancel();
    _blinkTimer = Timer(Duration(milliseconds: 2600 + math.Random().nextInt(1800)), () {
      if (!mounted) return;
      if (widget.mood != PulmiMood.listening) {
        setState(() => _isBlinking = true);
        _blinkResetTimer?.cancel();
        _blinkResetTimer = Timer(const Duration(milliseconds: 140), () {
          if (mounted) {
            setState(() => _isBlinking = false);
            _scheduleNextBlink();
          }
        });
      } else {
        _scheduleNextBlink();
      }
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blinkResetTimer?.cancel();
    _reactionTimer?.cancel();
    _floatController.dispose();
    _breathController.dispose();
    _blinkController.dispose();
    _speakController.dispose();
    _bounceController.dispose();
    _auraController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.interactive) return;
    _bounceController.forward(from: 0.0);
    setState(() {
      _tapCount++;
      _reactionBadgeText = widget.mood == PulmiMood.speaking
          ? '¡Te escucho atentamente! Dime tu consulta 🎤'
          : _reactions[_tapCount % _reactions.length];
    });
    _reactionTimer?.cancel();
    _reactionTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _reactionBadgeText = null);
    });
    widget.onTap?.call();
  }

  void _updateLookOffset(Offset localPosition) {
    if (!widget.interactive) return;
    final center = Offset(widget.size / 2, widget.size / 2);
    final dx = ((localPosition.dx - center.dx) / (widget.size * 0.5)).clamp(-1.0, 1.0);
    final dy = ((localPosition.dy - center.dy) / (widget.size * 0.5)).clamp(-1.0, 1.0);
    setState(() {
      _lookOffset = Offset(dx, dy);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _floatController,
        _breathController,
        _speakController,
        _bounceController,
        _auraController,
      ]),
      builder: (context, child) {
        final floatY = math.sin(_floatController.value * math.pi * 2) * (widget.size * 0.028);

        double breathScale = 1.0 + (_breathController.value * 0.055);
        if (widget.mood == PulmiMood.breathing) {
          breathScale = 1.0 + (_breathController.value * 0.16);
        }

        final bounce = math.sin(_bounceController.value * math.pi) * 0.14;
        final hoverScale = _isHovered ? 0.04 : 0.0;
        final totalScale = breathScale + bounce + hoverScale;

        final mouthOpen = widget.mood == PulmiMood.speaking
            ? (0.25 + _speakController.value * 0.75)
            : (widget.mood == PulmiMood.listening
                ? 0.38
                : (_bounceController.isAnimating ? 0.65 : (_isHovered ? 0.22 : 0.0)));

        final waveAmount = _bounceController.isAnimating
            ? math.sin(_bounceController.value * math.pi * 4)
            : (_isHovered ? math.sin(_floatController.value * math.pi * 2) * 0.5 : 0.0);

        return GestureDetector(
          onTap: _handleTap,
          onPanUpdate: (details) => _updateLookOffset(details.localPosition),
          onPanEnd: (_) => setState(() => _lookOffset = Offset.zero),
          child: MouseRegion(
            cursor: widget.interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() {
              _isHovered = false;
              _lookOffset = Offset.zero;
            }),
            onHover: (event) => _updateLookOffset(event.localPosition),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: widget.size,
                  height: widget.size,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // 1. Dynamic Interactive Sonar / Aura Rings behind Pulmi
                      CustomPaint(
                        size: Size(widget.size, widget.size),
                        painter: _PulmiAuraPainter(
                          primaryColor: widget.primaryColor,
                          accentColor: widget.accentColor,
                          mood: widget.mood,
                          auraPhase: _auraController.value,
                          speakPhase: _speakController.value,
                          isHovered: _isHovered || _bounceController.isAnimating,
                        ),
                      ),

                      // 2. Ground Shadow underneath Pulmi
                      Positioned(
                        bottom: 4,
                        child: Transform.scale(
                          scale: 1.0 - (_floatController.value * 0.12),
                          child: Container(
                            width: widget.size * 0.62,
                            height: widget.size * 0.07,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(100),
                              boxShadow: [
                                BoxShadow(
                                  color: widget.accentColor.withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // 3. Main Pulmi Interactive Character + Holographic Lungs
                      Transform.translate(
                        offset: Offset(_lookOffset.dx * 6, floatY + _lookOffset.dy * 5),
                        child: Transform.scale(
                          scale: totalScale,
                          child: CustomPaint(
                            size: Size(widget.size, widget.size),
                            painter: _PulmiPainter(
                              primaryColor: widget.primaryColor,
                              accentColor: widget.accentColor,
                              mood: widget.mood,
                              isBlinking: _isBlinking,
                              mouthOpen: mouthOpen,
                              accessory: widget.accessory,
                              floatPhase: _floatController.value,
                              breathPhase: _breathController.value,
                              waveAmount: waveAmount,
                              lookOffset: _lookOffset,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 4. Interactive Reaction Pill / Touch Prompt below the canvas (zero overlap with Pulmi)
                if (widget.showInteractiveHud && widget.size >= 170) ...[
                  const SizedBox(height: 8),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: _reactionBadgeText != null
                          ? const Color(0xFF0F172A)
                          : Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: widget.accentColor,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.mood == PulmiMood.listening
                              ? Icons.graphic_eq_rounded
                              : widget.mood == PulmiMood.speaking
                                  ? Icons.volume_up_rounded
                                  : Icons.touch_app_rounded,
                          size: 14,
                          color: _reactionBadgeText != null
                              ? widget.accentColor
                              : widget.primaryColor,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: widget.size * 0.85),
                          child: Text(
                            _reactionBadgeText ??
                                (widget.mood == PulmiMood.listening
                                    ? 'Escuchando tu voz...'
                                    : widget.mood == PulmiMood.speaking
                                        ? 'Pulmi respondiendo...'
                                        : '¡Tócame o mueve el cursor! 👋'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _reactionBadgeText != null
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PulmiAuraPainter extends CustomPainter {
  final Color primaryColor;
  final Color accentColor;
  final PulmiMood mood;
  final double auraPhase;
  final double speakPhase;
  final bool isHovered;

  _PulmiAuraPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.mood,
    required this.auraPhase,
    required this.speakPhase,
    required this.isHovered,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.52);
    final baseRadius = size.width * 0.41;

    // 1. Expanding Sonar / Bio-feedback Rings
    for (int i = 0; i < 3; i++) {
      final progress = (auraPhase + i * 0.33) % 1.0;
      final radius = baseRadius + (progress * size.width * 0.14);
      final alpha = (1.0 - progress) * (mood == PulmiMood.listening || mood == PulmiMood.speaking || isHovered ? 0.45 : 0.25);

      final ringPaint = Paint()
        ..color = accentColor.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = mood == PulmiMood.speaking ? 3.5 : 2.2;

      canvas.drawCircle(center, radius, ringPaint);
    }

    // 2. Floating Oxygen (O2) & Health Sparkles around Pulmi
    final particlePaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 6; i++) {
      final angle = (i * math.pi / 3) + (auraPhase * math.pi * 2 * 0.5);
      final dist = size.width * (0.45 + 0.05 * math.sin(auraPhase * math.pi * 2 + i));
      final px = center.dx + math.cos(angle) * dist;
      final py = center.dy + math.sin(angle) * dist * 0.85;
      final r = (size.width * 0.020) * (0.7 + 0.4 * math.sin(auraPhase * math.pi * 2 + i * 2));

      particlePaint.color = (i.isEven ? accentColor : Colors.white).withValues(alpha: 0.72);
      canvas.drawCircle(Offset(px, py), r, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PulmiAuraPainter oldDelegate) => true;
}

class _PulmiPainter extends CustomPainter {
  final Color primaryColor;
  final Color accentColor;
  final PulmiMood mood;
  final bool isBlinking;
  final double mouthOpen;
  final String accessory;
  final double floatPhase;
  final double breathPhase;
  final double waveAmount;
  final Offset lookOffset;

  _PulmiPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.mood,
    required this.isBlinking,
    required this.mouthOpen,
    required this.accessory,
    required this.floatPhase,
    required this.breathPhase,
    required this.waveAmount,
    required this.lookOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.save();
    canvas.translate(w / 2, h * 0.52);
    canvas.scale(1.15, 1.15);
    canvas.translate(-w / 2, -h * 0.52);

    // 1. Soft Ears / Antennas (Sway with floatPhase & waveAmount)
    final earSway = math.sin(floatPhase * math.pi * 2) * 4 + (waveAmount * 5);
    _drawEars(canvas, w, h, earSway);

    // 2. Main Body with 3D-like lighting & shadow
    _drawBody(canvas, w, h);

    // 3. Belly Patch + Interactive Holographic Lungs
    _drawBellyAndHolographicLungs(canvas, w, h);

    // 4. Cheeks (Soft glowing blush)
    _drawCheeks(canvas, w, h);

    // 5. Eyes (Interactive eye-tracking + kawaii catchlights)
    _drawEyes(canvas, w, h);

    // 6. Mouth (Animated & expressive)
    _drawMouth(canvas, w, h);

    // 7. Interactive Waving Hands
    _drawHands(canvas, w, h);

    // 8. Medical Accessory (Stethoscope, glasses, or scarf)
    if (accessory == 'stethoscope') {
      _drawStethoscope(canvas, w, h);
    } else if (accessory == 'glasses') {
      _drawGlasses(canvas, w, h);
    } else if (accessory == 'scarf') {
      _drawScarf(canvas, w, h);
    }

    // 9. Mood Equalizer Waves or Thought Sparkles
    if (mood == PulmiMood.listening || mood == PulmiMood.speaking) {
      _drawListeningWaves(canvas, w, h);
    } else if (mood == PulmiMood.thinking) {
      _drawThinkingDots(canvas, w, h);
    }

    canvas.restore();
  }

  void _drawEars(Canvas canvas, double w, double h, double sway) {
    final earPaint = Paint()
      ..shader = LinearGradient(
        colors: [accentColor, primaryColor],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final leftEar = Path()
      ..moveTo(w * 0.27, h * 0.30)
      ..quadraticBezierTo(w * 0.17 + sway, h * 0.05, w * 0.36 + sway, h * 0.10)
      ..quadraticBezierTo(w * 0.41, h * 0.21, w * 0.38, h * 0.27)
      ..close();
    canvas.drawPath(leftEar, earPaint);

    final rightEar = Path()
      ..moveTo(w * 0.73, h * 0.30)
      ..quadraticBezierTo(w * 0.83 - sway, h * 0.05, w * 0.64 - sway, h * 0.10)
      ..quadraticBezierTo(w * 0.59, h * 0.21, w * 0.62, h * 0.27)
      ..close();
    canvas.drawPath(rightEar, earPaint);

    // Glowing tips on ears
    final tipPaint = Paint()..color = Colors.white.withValues(alpha: 0.75);
    canvas.drawCircle(Offset(w * 0.30 + sway * 0.7, h * 0.12), w * 0.022, tipPaint);
    canvas.drawCircle(Offset(w * 0.70 - sway * 0.7, h * 0.12), w * 0.022, tipPaint);
  }

  void _drawBody(Canvas canvas, double w, double h) {
    final bodyPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.4),
        radius: 1.1,
        colors: [
          Color.lerp(accentColor, Colors.white, 0.28)!,
          accentColor,
          primaryColor,
          Color.lerp(primaryColor, const Color(0xFF0F172A), 0.28)!,
        ],
        stops: const [0.0, 0.35, 0.78, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22);
    canvas.drawCircle(Offset(w / 2, h * 0.52), w * 0.42, glowPaint);

    final bodyPath = Path()
      ..moveTo(w * 0.5, h * 0.19)
      ..cubicTo(w * 0.85, h * 0.19, w * 0.93, h * 0.55, w * 0.84, h * 0.80)
      ..cubicTo(w * 0.73, h * 0.94, w * 0.27, h * 0.94, w * 0.16, h * 0.80)
      ..cubicTo(w * 0.07, h * 0.55, w * 0.15, h * 0.19, w * 0.5, h * 0.19)
      ..close();

    canvas.drawPath(bodyPath, bodyPaint);

    // Subtle 3D rim highlight on top-left
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.018
      ..strokeCap = StrokeCap.round;
    final highlightPath = Path()
      ..moveTo(w * 0.24, h * 0.34)
      ..quadraticBezierTo(w * 0.32, h * 0.23, w * 0.46, h * 0.22);
    canvas.drawPath(highlightPath, highlightPaint);
  }

  void _drawBellyAndHolographicLungs(Canvas canvas, double w, double h) {
    final bellyRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.68),
      width: w * 0.48,
      height: h * 0.33,
    );
    final bellyPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.82),
          Colors.white.withValues(alpha: 0.25),
        ],
      ).createShader(bellyRect);

    canvas.drawOval(bellyRect, bellyPaint);

    // Interactive Holographic Lungs inside Pulmi's chest that expand with breathing!
    final lungScale = 0.92 + (breathPhase * 0.18);
    final lungAlpha = mood == PulmiMood.breathing ? 0.55 : 0.36;
    final lungPaint = Paint()
      ..color = primaryColor.withValues(alpha: lungAlpha)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(w * 0.5, h * 0.67);
    canvas.scale(lungScale, lungScale);

    // Left & Right lung lobes
    final rightLobe = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(-w * 0.075, 0), width: w * 0.11, height: h * 0.15),
      topLeft: const Radius.circular(24),
      topRight: const Radius.circular(10),
      bottomLeft: const Radius.circular(16),
      bottomRight: const Radius.circular(12),
    );
    final leftLobe = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset(w * 0.075, 0), width: w * 0.11, height: h * 0.15),
      topLeft: const Radius.circular(10),
      topRight: const Radius.circular(24),
      bottomLeft: const Radius.circular(12),
      bottomRight: const Radius.circular(16),
    );
    canvas.drawRRect(rightLobe, lungPaint);
    canvas.drawRRect(leftLobe, lungPaint);

    // Bronchial tree lines
    final treePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, -h * 0.08), const Offset(0, -2), treePaint);
    canvas.drawLine(const Offset(0, -2), Offset(-w * 0.06, h * 0.02), treePaint);
    canvas.drawLine(const Offset(0, -2), Offset(w * 0.06, h * 0.02), treePaint);
    canvas.restore();
  }

  void _drawCheeks(Canvas canvas, double w, double h) {
    final cheekPaint = Paint()
      ..color = const Color(0xFFF43F5E).withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.26, h * 0.51), width: w * 0.13, height: h * 0.075),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.74, h * 0.51), width: w * 0.13, height: h * 0.075),
      cheekPaint,
    );
  }

  void _drawEyes(Canvas canvas, double w, double h) {
    final trackX = lookOffset.dx * (w * 0.028);
    final trackY = lookOffset.dy * (h * 0.022);
    final eyeCenterY = h * 0.42 + trackY;
    final leftEyeX = w * 0.35 + trackX;
    final rightEyeX = w * 0.65 + trackX;

    if (isBlinking) {
      final blinkPaint = Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round;

      final leftArc = Path()
        ..moveTo(leftEyeX - w * 0.055, eyeCenterY)
        ..quadraticBezierTo(leftEyeX, eyeCenterY - h * 0.035, leftEyeX + w * 0.055, eyeCenterY);
      canvas.drawPath(leftArc, blinkPaint);

      final rightArc = Path()
        ..moveTo(rightEyeX - w * 0.055, eyeCenterY)
        ..quadraticBezierTo(rightEyeX, eyeCenterY - h * 0.035, rightEyeX + w * 0.055, eyeCenterY);
      canvas.drawPath(rightArc, blinkPaint);
      return;
    }

    final eyeWidth = w * 0.125;
    final eyeHeight = h * 0.15;
    final eyePaint = Paint()..color = const Color(0xFF0F172A);

    canvas.drawOval(Rect.fromCenter(center: Offset(leftEyeX, eyeCenterY), width: eyeWidth, height: eyeHeight), eyePaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(rightEyeX, eyeCenterY), width: eyeWidth, height: eyeHeight), eyePaint);

    // Iris colored ring
    final irisPaint = Paint()..color = accentColor.withValues(alpha: 0.45);
    canvas.drawCircle(Offset(leftEyeX, eyeCenterY + h * 0.02), eyeWidth * 0.32, irisPaint);
    canvas.drawCircle(Offset(rightEyeX, eyeCenterY + h * 0.02), eyeWidth * 0.32, irisPaint);

    // Big shiny catchlights
    final sparkPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(leftEyeX - w * 0.022, eyeCenterY - h * 0.032), eyeWidth * 0.29, sparkPaint);
    canvas.drawCircle(Offset(rightEyeX - w * 0.022, eyeCenterY - h * 0.032), eyeWidth * 0.29, sparkPaint);

    canvas.drawCircle(Offset(leftEyeX + w * 0.025, eyeCenterY + h * 0.022), eyeWidth * 0.15, sparkPaint);
    canvas.drawCircle(Offset(rightEyeX + w * 0.025, eyeCenterY + h * 0.022), eyeWidth * 0.15, sparkPaint);
  }

  void _drawMouth(Canvas canvas, double w, double h) {
    final mouthY = h * 0.51 + (lookOffset.dy * h * 0.015);
    final mouthX = w * 0.50 + (lookOffset.dx * w * 0.018);

    if (mouthOpen > 0.05) {
      final openHeight = (h * 0.095) * mouthOpen;
      final mouthPaint = Paint()..color = const Color(0xFF0F172A);

      final openPath = Path()
        ..moveTo(mouthX - w * 0.065, mouthY)
        ..quadraticBezierTo(mouthX, mouthY + openHeight * 1.55, mouthX + w * 0.065, mouthY)
        ..close();
      canvas.drawPath(openPath, mouthPaint);

      final tonguePaint = Paint()..color = const Color(0xFFFB7185);
      canvas.drawCircle(Offset(mouthX, mouthY + openHeight * 0.88), w * 0.034, tonguePaint);
    } else {
      final smilePaint = Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round;

      final smilePath = Path()
        ..moveTo(mouthX - w * 0.068, mouthY)
        ..quadraticBezierTo(mouthX, mouthY + h * 0.05, mouthX + w * 0.068, mouthY);
      canvas.drawPath(smilePath, smilePaint);
    }
  }

  void _drawHands(Canvas canvas, double w, double h) {
    final handPaint = Paint()
      ..shader = LinearGradient(
        colors: [accentColor, primaryColor],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final waveOffsetY = waveAmount * (h * 0.08);

    // Left hand (waves up when tapped/hovered)
    canvas.save();
    canvas.translate(w * 0.16, h * 0.60 - waveOffsetY);
    canvas.rotate(-0.35 + waveAmount * 0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.12, height: h * 0.085),
      handPaint,
    );
    canvas.restore();

    // Right hand
    canvas.save();
    canvas.translate(w * 0.84, h * 0.60 + waveOffsetY * 0.5);
    canvas.rotate(0.35 - waveAmount * 0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.12, height: h * 0.085),
      handPaint,
    );
    canvas.restore();
  }

  void _drawStethoscope(Canvas canvas, double w, double h) {
    final stethPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    final stethPath = Path()
      ..moveTo(w * 0.30, h * 0.42)
      ..quadraticBezierTo(w * 0.22, h * 0.72, w * 0.50, h * 0.78)
      ..quadraticBezierTo(w * 0.78, h * 0.72, w * 0.70, h * 0.42);
    canvas.drawPath(stethPath, stethPaint);

    final bellPaint = Paint()..color = const Color(0xFFE2E8F0);
    canvas.drawCircle(Offset(w * 0.50, h * 0.78), w * 0.056, bellPaint);

    final innerBellPaint = Paint()..color = accentColor;
    canvas.drawCircle(Offset(w * 0.50, h * 0.78), w * 0.034, innerBellPaint);
  }

  void _drawGlasses(Canvas canvas, double w, double h) {
    final glassesPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final eyeCenterY = h * 0.42 + (lookOffset.dy * h * 0.02);
    canvas.drawCircle(Offset(w * 0.35, eyeCenterY), w * 0.088, glassesPaint);
    canvas.drawCircle(Offset(w * 0.65, eyeCenterY), w * 0.088, glassesPaint);
    canvas.drawLine(Offset(w * 0.438, eyeCenterY), Offset(w * 0.562, eyeCenterY), glassesPaint);
  }

  void _drawScarf(Canvas canvas, double w, double h) {
    final scarfPaint = Paint()..color = const Color(0xFFF97316);
    final scarfRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.57), width: w * 0.56, height: h * 0.095),
      const Radius.circular(14),
    );
    canvas.drawRRect(scarfRect, scarfPaint);

    final tailPaint = Paint()..color = const Color(0xFFEA580C);
    final tailPath = Path()
      ..moveTo(w * 0.58, h * 0.61)
      ..lineTo(w * 0.69, h * 0.79)
      ..lineTo(w * 0.60, h * 0.81)
      ..lineTo(w * 0.53, h * 0.61)
      ..close();
    canvas.drawPath(tailPath, tailPaint);
  }

  void _drawListeningWaves(Canvas canvas, double w, double h) {
    final wavePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.12, h * 0.36), radius: w * 0.085),
      -math.pi / 2,
      math.pi,
      false,
      wavePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.88, h * 0.36), radius: w * 0.085),
      math.pi / 2,
      math.pi,
      false,
      wavePaint,
    );
  }

  void _drawThinkingDots(Canvas canvas, double w, double h) {
    final dotPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(w * 0.76, h * 0.16), 4.5, dotPaint);
    canvas.drawCircle(Offset(w * 0.83, h * 0.11), 6.5, dotPaint);
    canvas.drawCircle(Offset(w * 0.91, h * 0.05), 9.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _PulmiPainter oldDelegate) => true;
}
