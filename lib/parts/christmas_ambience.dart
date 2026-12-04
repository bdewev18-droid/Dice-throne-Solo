part of '../main.dart';

class ChristmasAmbienceOverlay extends StatefulWidget {
  const ChristmasAmbienceOverlay({super.key});

  @override
  State<ChristmasAmbienceOverlay> createState() =>
      _ChristmasAmbienceOverlayState();
}

class _ChristmasAmbienceOverlayState extends State<ChristmasAmbienceOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Snowflake> _snowflakes;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    final rng = Random(202612);
    _snowflakes = List.generate(56, (i) {
      final isCrystal = i % 9 == 0;
      return _Snowflake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: isCrystal
            ? (3.2 + rng.nextDouble() * 1.8)
            : (0.9 + rng.nextDouble() * 2.1),
        speed: 0.30 + rng.nextDouble() * 0.65,
        swayAmp: 0.006 + rng.nextDouble() * 0.015,
        swayPhase: rng.nextDouble() * pi * 2,
        opacity: isCrystal
            ? (0.45 + rng.nextDouble() * 0.35)
            : (0.20 + rng.nextDouble() * 0.50),
        isCrystal: isCrystal,
        spinSpeed: (rng.nextBool() ? 1 : -1) * (0.5 + rng.nextDouble() * 1.0),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final isCompact = w < 520;
              final treeWidth = isCompact ? 116.0 : 156.0;
              final treeHeight = isCompact ? 142.0 : 190.0;
              // Anchored cleanly in the dark space below "SOLO QUEST" and above the CTA buttons
              final treeBottom = isCompact ? 174.0 : 186.0;
              final treeRight = isCompact ? 14.0 : max(28.0, w * 0.06);

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Soft winter ambient snow & crystal flakes
                  CustomPaint(
                    painter: _SnowfallPainter(
                      snowflakes: _snowflakes,
                      progress: t,
                    ),
                  ),
                  // Subtle snowy foreground mist behind the bottom CTA stack
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 220,
                    child: CustomPaint(
                      painter: _SnowHorizonPainter(progress: t),
                    ),
                  ),
                  // Top evergreen pine garland with holly berries & warm fairy lights
                  Positioned(
                    top: topInset,
                    left: 0,
                    right: 0,
                    height: 68,
                    child: CustomPaint(
                      painter: _GarlandPainter(progress: t),
                    ),
                  ),
                  // Detailed dark-fantasy Christmas tree, ornaments & gifts
                  Positioned(
                    right: treeRight,
                    bottom: treeBottom,
                    width: treeWidth,
                    height: treeHeight,
                    child: CustomPaint(
                      painter: _ChristmasTreePainter(progress: t),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Wraps a startup action button with polished winter/Christmas accents:
/// frosted snow cap, tiny icicles, holly corner sprig, and subtle festive glow.
class HolidayButtonFrame extends StatelessWidget {
  const HolidayButtonFrame({
    required this.child,
    this.isPrimary = true,
    super.key,
  });

  final Widget child;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GameDesign.buttonRadius + 2),
            boxShadow: isPrimary
                ? [
                    BoxShadow(
                      color: const Color(0xfffbbf24).withValues(alpha: 0.18),
                      blurRadius: 16,
                      spreadRadius: 1,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: const Color(0xff93c5fd).withValues(alpha: 0.08),
                      blurRadius: 10,
                    ),
                  ],
          ),
          child: child,
        ),
        // Non-interactive snow cap, icicles & holly sprig on top edge
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _ButtonHolidayDecorPainter(isPrimary: isPrimary),
            ),
          ),
        ),
      ],
    );
  }
}

class _ButtonHolidayDecorPainter extends CustomPainter {
  const _ButtonHolidayDecorPainter({required this.isPrimary});

  final bool isPrimary;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final r = GameDesign.buttonRadius;

    if (isPrimary) {
      // Subtle warm golden frost border highlight
      final rimPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xfffef08a).withValues(alpha: 0.65),
            const Color(0xffffffff).withValues(alpha: 0.45),
            const Color(0xfff59e0b).withValues(alpha: 0.55),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, size.height))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5, 0.5, w - 1, size.height - 1),
          Radius.circular(r),
        ),
        rimPaint,
      );

      // Left frosted snow drift sitting cleanly on top shoulder
      final leftSnow = Path()
        ..moveTo(r * 0.6, 1.5)
        ..cubicTo(
          w * 0.08,
          -4.5,
          w * 0.16,
          -3.5,
          w * 0.24,
          0.5,
        )
        ..cubicTo(
          w * 0.28,
          2.5,
          w * 0.20,
          5.0,
          w * 0.12,
          3.2,
        )
        ..cubicTo(
          w * 0.06,
          2.0,
          r * 0.5,
          4.2,
          r * 0.4,
          1.5,
        )
        ..close();
      canvas.drawPath(
        leftSnow,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.96),
              const Color(0xffdbeafe).withValues(alpha: 0.85),
            ],
          ).createShader(Rect.fromLTWH(0, -5, w * 0.3, 12)),
      );

      // Delicate crystal icicles hanging from left drift
      _drawIcicle(canvas, Offset(w * 0.085, 2.2), 6.5);
      _drawIcicle(canvas, Offset(w * 0.145, 2.6), 4.5);

      // Right frosted snow drift
      final rightSnow = Path()
        ..moveTo(w * 0.76, 1.0)
        ..cubicTo(
          w * 0.84,
          -4.2,
          w * 0.93,
          -3.5,
          w - r * 0.55,
          1.5,
        )
        ..cubicTo(
          w - r * 0.7,
          4.0,
          w * 0.86,
          2.8,
          w * 0.79,
          3.2,
        )
        ..close();
      canvas.drawPath(
        rightSnow,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.94),
              const Color(0xffdbeafe).withValues(alpha: 0.80),
            ],
          ).createShader(Rect.fromLTWH(w * 0.7, -5, w * 0.3, 12)),
      );

      // Miniature holly & crimson berry sprig on the top-right corner
      final hollyAnchor = Offset(w - 14, 2);
      _drawHollyLeaf(
        canvas,
        hollyAnchor,
        angle: -0.55,
        length: 11,
        color: const Color(0xff14532d),
      );
      _drawHollyLeaf(
        canvas,
        hollyAnchor,
        angle: 0.25,
        length: 10,
        color: const Color(0xff166534),
      );
      for (final offset in const [
        Offset(-2.0, 0.5),
        Offset(1.8, -0.8),
        Offset(0.5, 2.5),
      ]) {
        final bp = hollyAnchor + offset;
        canvas.drawCircle(bp, 2.3, Paint()..color = const Color(0xffdc2626));
        canvas.drawCircle(
          bp + const Offset(-0.6, -0.6),
          0.7,
          Paint()..color = Colors.white.withValues(alpha: 0.75),
        );
      }
    } else {
      // Secondary button: subtle frost-blue top rim & light snow corner dusting
      final frostRim = Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xffbae6fd).withValues(alpha: 0.40),
            Colors.white.withValues(alpha: 0.14),
            const Color(0xffbae6fd).withValues(alpha: 0.28),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, size.height))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5, 0.5, w - 1, size.height - 1),
          Radius.circular(r),
        ),
        frostRim,
      );

      // Small corner snow dusting on top-left
      final dust = Path()
        ..moveTo(r * 0.65, 1.0)
        ..cubicTo(w * 0.06, -2.5, w * 0.11, -1.5, w * 0.16, 1.2)
        ..cubicTo(w * 0.12, 2.6, w * 0.07, 2.0, r * 0.55, 2.2)
        ..close();
      canvas.drawPath(
        dust,
        Paint()..color = Colors.white.withValues(alpha: 0.62),
      );
    }
  }

  void _drawIcicle(Canvas canvas, Offset topCenter, double length) {
    final path = Path()
      ..moveTo(topCenter.dx - 1.6, topCenter.dy)
      ..lineTo(topCenter.dx, topCenter.dy + length)
      ..lineTo(topCenter.dx + 1.6, topCenter.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.85),
            const Color(0xffbae6fd).withValues(alpha: 0.45),
          ],
        ).createShader(
          Rect.fromLTWH(
            topCenter.dx - 2,
            topCenter.dy,
            4,
            length,
          ),
        ),
    );
  }

  void _drawHollyLeaf(
    Canvas canvas,
    Offset origin, {
    required double angle,
    required double length,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angle);
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(length * 0.45, -4.5, length, -0.5)
      ..quadraticBezierTo(length * 0.45, 4.5, 0, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawLine(
      Offset.zero,
      Offset(length * 0.85, -0.3),
      Paint()
        ..color = const Color(0xff86efac).withValues(alpha: 0.45)
        ..strokeWidth = 0.7,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ButtonHolidayDecorPainter oldDelegate) =>
      oldDelegate.isPrimary != isPrimary;
}

class _Snowflake {
  const _Snowflake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.swayAmp,
    required this.swayPhase,
    required this.opacity,
    required this.isCrystal,
    required this.spinSpeed,
  });

  final double x;
  final double y;
  final double radius;
  final double speed;
  final double swayAmp;
  final double swayPhase;
  final double opacity;
  final bool isCrystal;
  final double spinSpeed;
}

class _SnowfallPainter extends CustomPainter {
  const _SnowfallPainter({
    required this.snowflakes,
    required this.progress,
  });

  final List<_Snowflake> snowflakes;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final flake in snowflakes) {
      final dy = (flake.y + progress * flake.speed) % 1.0;
      final dx =
          (flake.x +
              sin(progress * pi * 2 + flake.swayPhase) * flake.swayAmp) %
          1.0;
      final cx = dx * size.width;
      final cy = dy * size.height;

      if (flake.isCrystal) {
        _drawCrystalFlake(
          canvas,
          Offset(cx, cy),
          flake.radius,
          progress * pi * 2 * flake.spinSpeed + flake.swayPhase,
          flake.opacity,
        );
      } else {
        paint.color = Colors.white.withValues(alpha: flake.opacity * 0.85);
        canvas.drawCircle(Offset(cx, cy), flake.radius, paint);
        if (flake.radius > 2.2) {
          paint.color = const Color(
            0xffe0f2fe,
          ).withValues(alpha: flake.opacity * 0.22);
          canvas.drawCircle(Offset(cx, cy), flake.radius * 2.0, paint);
        }
      }
    }
  }

  void _drawCrystalFlake(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    double opacity,
  ) {
    final linePaint = Paint()
      ..color = const Color(0xffe0f2fe).withValues(alpha: opacity)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    for (var i = 0; i < 3; i++) {
      final a = i * pi / 3;
      final dx = cos(a) * radius;
      final dy = sin(a) * radius;
      canvas.drawLine(Offset(-dx, -dy), Offset(dx, dy), linePaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SnowfallPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _SnowHorizonPainter extends CustomPainter {
  const _SnowHorizonPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final mist = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          const Color(0xff0f172a).withValues(alpha: 0.45),
          const Color(0xff020617).withValues(alpha: 0.85),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), mist);
  }

  @override
  bool shouldRepaint(covariant _SnowHorizonPainter oldDelegate) => false;
}

class _GarlandPainter extends CustomPainter {
  const _GarlandPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final swags = (size.width / 120).ceil().clamp(3, 10);
    final swagWidth = size.width / swags;

    final darkPine = Paint()
      ..color = const Color(0xff072917).withValues(alpha: 0.94)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;

    final midPine = Paint()
      ..color = const Color(0xff14532d).withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final needlePaint = Paint()
      ..color = const Color(0xff166534).withValues(alpha: 0.72)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final path = Path();
    for (var i = 0; i < swags; i++) {
      final x0 = i * swagWidth;
      final x1 = x0 + swagWidth;
      final xm = (x0 + x1) * 0.5;
      path.moveTo(x0, 2);
      path.quadraticBezierTo(xm, 26, x1, 2);
    }

    canvas.drawPath(path, darkPine);
    canvas.drawPath(path, midPine);

    // Subtle pine needle tufts + twinkling fairy lights + crimson holly berries
    const lightColors = [
      Color(0xffffd166),
      Color(0xffef4444),
      Color(0xfffbbf24),
      Color(0xff34d399),
    ];

    final glowPaint = Paint()..style = PaintingStyle.fill;
    final bulbPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < swags; i++) {
      final x0 = i * swagWidth;
      // Needle tufts along the curve
      for (var n = 1; n <= 9; n++) {
        final u = n / 10.0;
        final px = x0 + swagWidth * u;
        final py = 2 * (1 - u) * (1 - u) * 2 + 2 * (1 - u) * u * 26 + u * u * 2;
        canvas.drawLine(
          Offset(px, py),
          Offset(px - 4, py + 7),
          needlePaint,
        );
        canvas.drawLine(
          Offset(px, py),
          Offset(px + 4, py + 7),
          needlePaint,
        );
      }

      // Fairy lights
      for (var j = 1; j <= 3; j++) {
        final u = j / 4.0;
        final px = x0 + swagWidth * u;
        final py = 2 * (1 - u) * (1 - u) * 2 + 2 * (1 - u) * u * 26 + u * u * 2;
        final color = lightColors[(i * 3 + j) % lightColors.length];
        final pulse =
            0.50 +
            0.50 * sin(progress * pi * 4 + (i * 1.3 + j * 0.9));

        glowPaint.color = color.withValues(alpha: 0.34 * pulse);
        canvas.drawCircle(Offset(px, py + 5), 9.0, glowPaint);

        bulbPaint.color = color.withValues(alpha: 0.85 + 0.15 * pulse);
        canvas.drawCircle(Offset(px, py + 5), 2.5, bulbPaint);
      }

      // Crimson berry cluster at swag junctions
      if (i > 0) {
        final bx = x0;
        for (final off in const [
          Offset(-2.2, 5),
          Offset(2.2, 5),
          Offset(0, 8),
        ]) {
          canvas.drawCircle(
            Offset(bx, 2) + off,
            2.4,
            Paint()..color = const Color(0xffdc2626),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GarlandPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _ChristmasTreePainter extends CustomPainter {
  const _ChristmasTreePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final baseY = size.height * 0.90;

    // Warm golden ambient aura behind tree
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xfffbbf24).withValues(alpha: 0.18),
          const Color(0xff064e3b).withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCenter(
          center: Offset(cx, size.height * 0.52),
          width: size.width * 1.15,
          height: size.height * 0.95,
        ),
      );
    canvas.drawCircle(
      Offset(cx, size.height * 0.52),
      size.width * 0.55,
      auraPaint,
    );

    // Soft snow base mound
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, baseY + 4),
        width: size.width * 0.72,
        height: size.height * 0.08,
      ),
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.40),
            const Color(0xff94a3b8).withValues(alpha: 0.12),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCenter(
            center: Offset(cx, baseY + 4),
            width: size.width * 0.72,
            height: size.height * 0.08,
          ),
        ),
    );

    // Tree trunk with bark shading
    final trunkRect = Rect.fromLTWH(
      cx - size.width * 0.06,
      baseY - size.height * 0.10,
      size.width * 0.12,
      size.height * 0.11,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trunkRect, const Radius.circular(3)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff5c3419), Color(0xff2d180a)],
        ).createShader(trunkRect),
    );

    // Organic scalloped pine bough tiers (dark fantasy shading + warm left rim light)
    final tiers = [
      (topY: 0.54, botY: 0.82, halfW: 0.43),
      (topY: 0.39, botY: 0.66, halfW: 0.35),
      (topY: 0.25, botY: 0.50, halfW: 0.27),
      (topY: 0.12, botY: 0.34, halfW: 0.19),
    ];

    for (final tier in tiers) {
      final top = Offset(cx, size.height * tier.topY);
      final left = Offset(
        cx - size.width * tier.halfW,
        size.height * tier.botY,
      );
      final right = Offset(
        cx + size.width * tier.halfW,
        size.height * tier.botY,
      );

      final path = Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(
          cx - size.width * tier.halfW * 0.52,
          (top.dy + left.dy) * 0.52,
          left.dx,
          left.dy,
        )
        ..quadraticBezierTo(
          cx - size.width * tier.halfW * 0.45,
          left.dy + 7,
          cx,
          left.dy + 5,
        )
        ..quadraticBezierTo(
          cx + size.width * tier.halfW * 0.45,
          right.dy + 7,
          right.dx,
          right.dy,
        )
        ..quadraticBezierTo(
          cx + size.width * tier.halfW * 0.52,
          (top.dy + right.dy) * 0.52,
          top.dx,
          top.dy,
        )
        ..close();

      // Deep pine shadow with subtle warm rim on upper-left
      final boughPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [
            Color(0xff227a4d),
            Color(0xff104529),
            Color(0xff062314),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromPoints(top, right));

      canvas.drawPath(path, boughPaint);

      // Soft snow-dusted highlight along tips
      final snowTips = Paint()
        ..color = const Color(0xffe2e8f0).withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      final tipPath = Path()
        ..moveTo(left.dx + 4, left.dy + 1)
        ..quadraticBezierTo(
          cx - size.width * tier.halfW * 0.45,
          left.dy + 7,
          cx,
          left.dy + 5,
        )
        ..quadraticBezierTo(
          cx + size.width * tier.halfW * 0.45,
          right.dy + 7,
          right.dx - 4,
          right.dy + 1,
        );
      canvas.drawPath(tipPath, snowTips);
    }

    // Delicate golden bead garlands
    final beadPaint = Paint()..color = const Color(0xfffcd34d).withValues(alpha: 0.72);
    for (final (y0, y1, hw, count) in [
      (0.32, 0.37, 0.14, 7),
      (0.47, 0.53, 0.22, 10),
      (0.64, 0.71, 0.31, 13),
    ]) {
      for (var k = 0; k <= count; k++) {
        final u = k / count;
        final x0 = cx - size.width * hw;
        final x1 = cx + size.width * hw;
        final bx = x0 + (x1 - x0) * u;
        final by =
            (1 - u) * (1 - u) * (size.height * y0) +
            2 * (1 - u) * u * (size.height * y1) +
            u * u * (size.height * y0);
        canvas.drawCircle(Offset(bx, by), 1.4, beadPaint);
      }
    }

    // Twinkling fairy lights with soft bokeh
    const lights = [
      (0.0, 0.23, Color(0xffffd166)),
      (-0.07, 0.29, Color(0xffef4444)),
      (0.08, 0.31, Color(0xff38bdf8)),
      (-0.13, 0.42, Color(0xfffbbf24)),
      (0.03, 0.44, Color(0xffef4444)),
      (0.15, 0.47, Color(0xffffd166)),
      (-0.19, 0.58, Color(0xff38bdf8)),
      (-0.04, 0.61, Color(0xffffd166)),
      (0.12, 0.60, Color(0xffef4444)),
      (0.22, 0.63, Color(0xfffbbf24)),
      (-0.27, 0.74, Color(0xffef4444)),
      (-0.11, 0.76, Color(0xff38bdf8)),
      (0.07, 0.75, Color(0xffffd166)),
      (0.26, 0.77, Color(0xffef4444)),
    ];

    final haloPaint = Paint()..style = PaintingStyle.fill;
    final bulbPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < lights.length; i++) {
      final (ox, oy, color) = lights[i];
      final pos = Offset(cx + size.width * ox, size.height * oy);
      final pulse =
          0.45 + 0.55 * sin(progress * pi * 4 + i * 0.85).abs();

      haloPaint.color = color.withValues(alpha: 0.38 * pulse);
      canvas.drawCircle(pos, 7.0, haloPaint);

      bulbPaint.color = color.withValues(alpha: 0.80 + 0.20 * pulse);
      canvas.drawCircle(pos, 2.3, bulbPaint);
    }

    // Glossy ornaments
    const ornaments = [
      (-0.05, 0.36, Color(0xffdc2626)),
      (0.10, 0.52, Color(0xfff59e0b)),
      (-0.15, 0.66, Color(0xffdc2626)),
      (0.18, 0.70, Color(0xffe2e8f0)),
      (-0.02, 0.70, Color(0xfff59e0b)),
    ];
    for (final (ox, oy, color) in ornaments) {
      final pos = Offset(cx + size.width * ox, size.height * oy);
      canvas.drawCircle(pos, 3.6, Paint()..color = color);
      canvas.drawCircle(
        pos + const Offset(-1.0, -1.0),
        1.1,
        Paint()..color = Colors.white.withValues(alpha: 0.78),
      );
    }

    // Glowing fantasy star topper
    final starCenter = Offset(cx, size.height * 0.105);
    final starPulse = 0.75 + 0.25 * sin(progress * pi * 2);
    canvas.drawCircle(
      starCenter,
      15,
      Paint()
        ..color = const Color(0xfffbbf24).withValues(alpha: 0.28 * starPulse),
    );
    _drawStar(
      canvas,
      starCenter,
      outerRadius: 8.5,
      innerRadius: 3.6,
      paint: Paint()..color = const Color(0xfffef08a),
    );

    // Small wrapped gifts under the tree
    _drawGift(
      canvas,
      Rect.fromLTWH(
        cx - size.width * 0.28,
        baseY - size.height * 0.075,
        size.width * 0.17,
        size.height * 0.095,
      ),
      boxColor: const Color(0xff991b1b),
      ribbonColor: const Color(0xfffbbf24),
    );
    _drawGift(
      canvas,
      Rect.fromLTWH(
        cx + size.width * 0.11,
        baseY - size.height * 0.055,
        size.width * 0.15,
        size.height * 0.08,
      ),
      boxColor: const Color(0xff1e3a8a),
      ribbonColor: const Color(0xfff8fafc),
    );
  }

  void _drawGift(
    Canvas canvas,
    Rect rect, {
    required Color boxColor,
    required Color ribbonColor,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(2.5));
    canvas.drawRRect(rrect, Paint()..color = boxColor);

    final ribbonPaint = Paint()..color = ribbonColor;
    canvas.drawRect(
      Rect.fromLTWH(rect.center.dx - 1.4, rect.top, 2.8, rect.height),
      ribbonPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.center.dy - 1.4, rect.width, 2.8),
      ribbonPaint,
    );
  }

  void _drawStar(
    Canvas canvas,
    Offset center, {
    required double outerRadius,
    required double innerRadius,
    required Paint paint,
  }) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -pi / 2 + i * pi / 5;
      final r = i.isEven ? outerRadius : innerRadius;
      final pt = Offset(
        center.dx + cos(angle) * r,
        center.dy + sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ChristmasTreePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
