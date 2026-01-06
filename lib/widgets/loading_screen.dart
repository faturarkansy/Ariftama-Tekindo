import 'dart:math' as math;
import 'package:flutter/material.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _curve;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    // Tambahkan efek percepatan & perlambatan (ease in - out)
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Center(
        child: AnimatedBuilder(
          animation: _curve,
          builder: (context, child) {
            return Transform.rotate(
              angle: _curve.value * 2 * math.pi,
              child: CustomPaint(
                size: const Size(120, 120),
                painter: _OrbitPainter(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2.5;

    // warna biru utama
    final paint = Paint()..color = Colors.lightBlueAccent;

    // total lingkaran (5)
    const circleCount = 5;

    for (int i = 0; i < circleCount; i++) {
      final angle = (i / (circleCount - 1)) * math.pi / 1.5; // melengkung
      final circleRadius = 10.0 + (circleCount - i) * 3.0; // besar ke kecil

      final offset = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );

      canvas.drawCircle(offset, circleRadius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
