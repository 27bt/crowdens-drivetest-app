import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;
  final IconData icon;
  final String? description;

  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.icon,
    this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131929),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label row
          Row(
            children: [
              Icon(icon, size: 12, color: color.withOpacity(0.7)),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 9,
                  color: Colors.white38,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Value
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.ibmPlexMono(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: value == '--' ? Colors.white24 : color,
              ),
            ),
          ),

          // Unit
          Text(
            unit,
            style: GoogleFonts.ibmPlexMono(
              fontSize: 9,
              color: Colors.white24,
            ),
          ),

          if (description != null) ...[
            const SizedBox(height: 6),
            Text(
              description!,
              style: GoogleFonts.ibmPlexMono(
                fontSize: 8,
                color: Colors.white24,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
