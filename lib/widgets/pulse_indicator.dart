import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class PulseIndicator extends StatelessWidget {
  final Color color;
  final double size;

  const PulseIndicator({
    super.key,
    this.color = const Color(0xFF00E5A0),
    this.size = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Outer ring pulse
        Container(
          width: size * 2,
          height: size * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(0.4), width: 1.5),
          ),
        )
            .animate(onPlay: (c) => c.repeat())
            .scaleXY(begin: 0.6, end: 1.4, duration: 900.ms)
            .fadeOut(begin: 0.8, duration: 900.ms),

        // Inner solid dot
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}
