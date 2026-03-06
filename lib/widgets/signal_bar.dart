import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Visual RSRP signal strength bar (like classic signal bars)
class SignalBar extends StatelessWidget {
  final double? rsrp;

  const SignalBar({super.key, this.rsrp});

  @override
  Widget build(BuildContext context) {
    final v = rsrp;
    if (v == null) return _empty();

    // Normalize RSRP (-50 excellent → -120 very poor) to 0..1
    final normalized = ((v + 120) / 70).clamp(0.0, 1.0);
    final color = _colorForRsrp(v);
    final label = _labelForRsrp(v);
    final thresholds = [-80.0, -90.0, -100.0, -110.0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'SIGNAL LEVEL',
              style: GoogleFonts.ibmPlexMono(
                fontSize: 9,
                color: Colors.white38,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                label,
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Bar
        Stack(
          children: [
            // Background track
            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            // Filled portion
            FractionallySizedBox(
              widthFactor: normalized,
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFFF4560),
                      const Color(0xFFFF6B35),
                      const Color(0xFFFFC107),
                      const Color(0xFF7BE56A),
                      const Color(0xFF00E5A0),
                    ],
                    stops: const [0, 0.25, 0.5, 0.75, 1.0],
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
            // Threshold ticks
            ...thresholds.map((t) {
              final pos = ((t + 120) / 70).clamp(0.0, 1.0);
              return FractionallySizedBox(
                widthFactor: pos,
                alignment: Alignment.centerLeft,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 1,
                    height: 10,
                    color: Colors.white.withOpacity(0.3),
                  ),
                ),
              );
            }),
          ],
        ),

        const SizedBox(height: 4),
        // Scale labels
        Row(
          children: [
            Text('-120', style: _scaleStyle()),
            const Spacer(),
            Text('-110', style: _scaleStyle()),
            const Spacer(),
            Text('-100', style: _scaleStyle()),
            const Spacer(),
            Text('-90', style: _scaleStyle()),
            const Spacer(),
            Text('-80', style: _scaleStyle()),
            const Spacer(),
            Text('-50 dBm', style: _scaleStyle()),
          ],
        ),
      ],
    );
  }

  TextStyle _scaleStyle() => GoogleFonts.ibmPlexMono(
        fontSize: 7,
        color: Colors.white12,
      );

  Widget _empty() {
    return Container(
      height: 10,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }

  Color _colorForRsrp(double v) {
    if (v >= -80) return const Color(0xFF00E5A0);
    if (v >= -90) return const Color(0xFF7BE56A);
    if (v >= -100) return const Color(0xFFFFC107);
    if (v >= -110) return const Color(0xFFFF6B35);
    return const Color(0xFFFF4560);
  }

  String _labelForRsrp(double v) {
    if (v >= -80) return 'EXCELLENT';
    if (v >= -90) return 'GOOD';
    if (v >= -100) return 'FAIR';
    if (v >= -110) return 'POOR';
    return 'COVERAGE HOLE';
  }
}
