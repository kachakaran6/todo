import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Shows a subtle, reduce-motion-safe confetti burst for milestone completions
/// (e.g., Inbox zero or all Today tasks done).
void showTmConfetti(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _TmConfettiOverlay(
      onFinished: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _TmConfettiOverlay extends StatefulWidget {
  const _TmConfettiOverlay({required this.onFinished});
  final VoidCallback onFinished;

  @override
  State<_TmConfettiOverlay> createState() => _TmConfettiOverlayState();
}

class _TmConfettiOverlayState extends State<_TmConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    _particles = List.generate(24, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.4;
      final speed = 180 + rng.nextDouble() * 220;
      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        size: 5 + rng.nextDouble() * 4,
        colorIndex: i % 4,
        rotation: rng.nextDouble() * math.pi,
      );
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onFinished();
        }
      });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final tm = context.tm;
    final palette = [cs.primary, tm.success, tm.warning, tm.info];

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            size: MediaQuery.sizeOf(context),
            painter: _ConfettiPainter(
              progress: _controller.value,
              particles: _particles,
              palette: palette,
            ),
          );
        },
      ),
    );
  }
}

class _Particle {
  const _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.colorIndex,
    required this.rotation,
  });

  final double vx;
  final double vy;
  final double size;
  final int colorIndex;
  final double rotation;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.particles,
    required this.palette,
  });

  final double progress;
  final List<_Particle> particles;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.35);
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    final t = progress * 0.9;
    const gravity = 460.0;

    for (final p in particles) {
      final dx = origin.dx + p.vx * t;
      final dy = origin.dy + p.vy * t + 0.5 * gravity * t * t;
      final paint = Paint()
        ..color = palette[p.colorIndex].withValues(alpha: opacity * 0.85);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.rotation + progress * 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
