import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/measurement_service.dart';
import '../services/sync_service.dart';
import '../models/network_measurement.dart';
import '../widgets/metric_card.dart';
import '../widgets/signal_bar.dart';
import '../widgets/pulse_indicator.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ms = Get.find<MeasurementService>();
    final ss = Get.find<SyncService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(ms, ss),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    _buildNetworkBadge(ms),
                    const SizedBox(height: 20),
                    _buildPrimaryMetrics(ms),
                    const SizedBox(height: 16),
                    _buildSecondaryMetrics(ms),
                    const SizedBox(height: 16),
                    _buildLocationCard(ms),
                    const SizedBox(height: 16),
                    _buildSyncCard(ss),
                    const SizedBox(height: 16),
                    _buildModeToggle(ms),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
            _buildCollectButton(ms),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(MeasurementService ms, SyncService ss) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0E1A),
        border: Border(
          bottom: BorderSide(color: Colors.white.withOpacity(0.05)),
        ),
      ),
      child: Row(
        children: [
          // App logo / title
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CROWDENS',
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 3,
                ),
              ),
              Text(
                'DRIVE TEST COLLECTOR',
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 9,
                  color: const Color(0xFF00E5A0),
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const Spacer(),

          // Online indicator
          Obx(() => _onlineDot(ss.isOnline.value)),
          const SizedBox(width: 8),

          // Sync button
          Obx(() => GestureDetector(
                onTap: ss.isSyncing.value ? null : ss.syncNow,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131929),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: ss.isSyncing.value
                          ? const Color(0xFF00E5A0)
                          : Colors.white.withOpacity(0.1),
                    ),
                  ),
                  child: Row(
                    children: [
                      ss.isSyncing.value
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF00E5A0),
                              ),
                            )
                          : const Icon(Icons.cloud_upload_outlined,
                              size: 16, color: Color(0xFF00E5A0)),
                      const SizedBox(width: 6),
                      Text(
                        ss.isSyncing.value ? 'SYNCING' : 'SYNC',
                        style: GoogleFonts.ibmPlexMono(
                          fontSize: 10,
                          color: const Color(0xFF00E5A0),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }

  Widget _onlineDot(bool online) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: online ? const Color(0xFF00E5A0) : const Color(0xFFFF4560),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: (online ? const Color(0xFF00E5A0) : const Color(0xFFFF4560))
                .withOpacity(0.5),
            blurRadius: 6,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }

  // ── Network badge ─────────────────────────────────────────────────────────
  Widget _buildNetworkBadge(MeasurementService ms) {
    return Obx(() {
      final m = ms.latestMeasurement.value;
      final type = m?.networkType ?? '--';
      final isCollecting = ms.isCollecting.value;

      Widget badgeContent = Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF131929),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCollecting
                ? const Color(0xFF00E5A0).withOpacity(0.3)
                : Colors.white.withOpacity(0.07),
          ),
        ),
        child: Row(
          children: [
            // Network type badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5A0).withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF00E5A0).withOpacity(0.4),
                ),
              ),
              child: Text(
                type,
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF00E5A0),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m?.operatorName ?? 'No operator',
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    m != null
                        ? 'Cell ${m.cellId ?? '?'} | Band ${m.band ?? '?'}'
                        : 'Awaiting data...',
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 10,
                      color: Colors.white38,
                    ),
                  ),
                ],
              ),
            ),
            // Quality indicator
            if (m != null)
              _qualityBadge(m)
            else if (isCollecting)
              const PulseIndicator(),
          ],
        ),
      );

      if (isCollecting) {
        return badgeContent
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .shimmer(
                duration: 2000.ms,
                color: const Color(0xFF00E5A0).withOpacity(0.05));
      }

      return badgeContent;
    });
  }

  Widget _qualityBadge(NetworkMeasurement m) {
    final color = Color(m.qualityColor);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            m.qualityLabel,
            style: GoogleFonts.ibmPlexMono(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ── Primary metrics (RSRP, SINR, RSRQ) ───────────────────────────────────

  Widget _buildPrimaryMetrics(MeasurementService ms) {
    return Obx(() {
      final m = ms.latestMeasurement.value;
      return Row(
        children: [
          Expanded(
            child: MetricCard(
              label: 'RSRP',
              value: m?.rsrp?.toStringAsFixed(1) ?? '--',
              unit: 'dBm',
              color: _rsrpColor(m?.rsrp),
              icon: Icons.signal_cellular_alt,
              description: 'Reference Signal\nReceived Power',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MetricCard(
              label: 'SINR',
              value: _sinrDisplay(ms, m),
              unit: 'dB',
              color: _sinrColor(_sinrForColor(ms, m)),
              icon: Icons.graphic_eq,
              description: 'Signal to\nNoise Ratio',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MetricCard(
              label: 'RSRQ',
              value: m?.rsrq?.toStringAsFixed(1) ?? '--',
              unit: 'dB',
              color: _rsrqColor(m?.rsrq),
              icon: Icons.bar_chart,
              description: 'Reference Signal\nReceived Quality',
            ),
          ),
        ],
      );
    });
  }

  String _formatSinr(double? v) {
    if (v == null || !v.isFinite) return '--';
    return v.toStringAsFixed(1);
  }

  String _sinrDisplay(MeasurementService ms, NetworkMeasurement? m) {
    // Prefer the real SINR if available.
    if (m?.sinr != null && m!.sinr!.isFinite) return m.sinr!.toStringAsFixed(1);

    // While actively collecting, show an estimated SINR derived from RSRP
    // so the UI doesn't appear inactive. If no RSRP, show '--'.
    if (ms.isCollecting.value) {
      final rsrp = m?.rsrp ?? null;
      if (rsrp == null || !rsrp.isFinite) return '--';
      // crude estimate: map RSRP (-120..-60) -> SINR (0..25)
      final est = ((rsrp + 120) / 60) * 25;
      final clamped = est.clamp(0, 40);
      return clamped.toStringAsFixed(1);
    }

    return '--';
  }

  double? _sinrForColor(MeasurementService ms, NetworkMeasurement? m) {
    if (m?.sinr != null && m!.sinr!.isFinite) return m.sinr;
    if (ms.isCollecting.value) {
      final rsrp = m?.rsrp;
      if (rsrp == null || !rsrp.isFinite) return null;
      final est = ((rsrp + 120) / 60) * 25;
      return est.clamp(0, 40);
    }
    return null;
  }

  Color _rsrpColor(double? v) {
    if (v == null) return Colors.white38;
    if (v >= -80) return const Color(0xFF00E5A0);
    if (v >= -90) return const Color(0xFF7BE56A);
    if (v >= -100) return const Color(0xFFFFC107);
    if (v >= -110) return const Color(0xFFFF6B35);
    return const Color(0xFFFF4560);
  }

  Color _sinrColor(double? v) {
    if (v == null) return Colors.white38;
    if (v > 1000) return Colors.white38; // Invalid
    if (v >= 20) return const Color(0xFF00E5A0);
    if (v >= 13) return const Color(0xFF7BE56A);
    if (v >= 0) return const Color(0xFFFFC107);
    return const Color(0xFFFF4560);
  }

  Color _rsrqColor(double? v) {
    if (v == null) return Colors.white38;
    if (v >= -10) return const Color(0xFF00E5A0);
    if (v >= -15) return const Color(0xFFFFC107);
    return const Color(0xFFFF4560);
  }

  // ── Secondary metrics ─────────────────────────────────────────────────────

  Widget _buildSecondaryMetrics(MeasurementService ms) {
    return Obx(() {
      final m = ms.latestMeasurement.value;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF131929),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.07)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  'RF PARAMETERS',
                  style: GoogleFonts.ibmPlexMono(
                    fontSize: 10,
                    color: Colors.white38,
                    letterSpacing: 1.5,
                  ),
                ),
                const Spacer(),
                if (m != null && m.battery != null) ...[
                  Text(
                    '${m.battery}%',
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  m != null ? _timeAgo(m.timestamp) : 'No data',
                  style: GoogleFonts.ibmPlexMono(
                    fontSize: 10,
                    color: Colors.white24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _paramRow('RSSI', '${m?.rssi?.toStringAsFixed(1) ?? '--'} dBm'),
                _paramRow('PCI', '${m?.pci ?? '--'}'),
                _paramRow('Band', 'B${m?.band ?? '--'}'),
                _paramRow('EARFCN', '${m?.earfcn ?? '--'}'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _paramRow('MCC', m?.mcc ?? '--'),
                _paramRow('MNC', m?.mnc ?? '--'),
                _paramRow('LAC', m?.lac ?? '--'),
                _paramRow('Cell ID', m?.cellId ?? '--'),
              ],
            ),
            const SizedBox(height: 14),
            SignalBar(rsrp: m?.rsrp),
          ],
        ),
      );
    });
  }

  Widget _paramRow(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.ibmPlexMono(
              fontSize: 9,
              color: Colors.white38,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.ibmPlexMono(
              fontSize: 12,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Location card ─────────────────────────────────────────────────────────

  Widget _buildLocationCard(MeasurementService ms) {
    return Obx(() {
      final m = ms.latestMeasurement.value;
      final lat = m?.latitude ?? ms.currentLat.value;
      final lon = m?.longitude ?? ms.currentLon.value;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF131929),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.07)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.location_on,
                    color: Color(0xFF0084FF), size: 16),
                const SizedBox(width: 6),
                Text(
                  'GPS LOCATION',
                  style: GoogleFonts.ibmPlexMono(
                    fontSize: 10,
                    color: Colors.white38,
                    letterSpacing: 1.5,
                  ),
                ),
                const Spacer(),
                if (m?.accuracy != null)
                  Text(
                    '±${m!.accuracy!.toStringAsFixed(0)}m',
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 10,
                      color: Colors.white38,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _gpsValue('LAT', lat.toStringAsFixed(6)),
                ),
                Expanded(
                  child: _gpsValue('LON', lon.toStringAsFixed(6)),
                ),
                if (m?.speed != null)
                  Expanded(
                    child: _gpsValue(
                      'SPEED',
                      '${((m!.speed! * 3.6)).toStringAsFixed(1)} km/h',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Show measurement status
            Text(
              ms.statusMessage.value,
              style:
                  GoogleFonts.ibmPlexMono(fontSize: 11, color: Colors.white38),
            ),
            const SizedBox(height: 8),
            // Session distance
            Obx(() {
              final km = ms.sessionKm.value;
              return Text(
                km > 0
                    ? 'Distance: ${km.toStringAsFixed(2)} km'
                    : 'Distance: --',
                style: GoogleFonts.ibmPlexMono(
                    fontSize: 11, color: Colors.white38),
              );
            }),
          ],
        ),
      );
    });
  }

  Widget _gpsValue(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.ibmPlexMono(
            fontSize: 9,
            color: Colors.white38,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: GoogleFonts.ibmPlexMono(
            fontSize: 13,
            color: const Color(0xFF0084FF),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ── Sync status card ──────────────────────────────────────────────────────

  Widget _buildSyncCard(SyncService ss) {
    return Obx(() => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131929),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ss.isOnline.value
                  ? const Color(0xFF00E5A0).withOpacity(0.2)
                  : Colors.white.withOpacity(0.07),
            ),
          ),
          child: Row(
            children: [
              Icon(
                ss.isOnline.value ? Icons.cloud_done : Icons.cloud_off,
                color: ss.isOnline.value
                    ? const Color(0xFF00E5A0)
                    : Colors.white38,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ss.syncStatus.value,
                      style: GoogleFonts.ibmPlexMono(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (ss.lastSyncTime.value != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Last sync: ${_timeAgo(ss.lastSyncTime.value!)}',
                        style: GoogleFonts.ibmPlexMono(
                          fontSize: 10,
                          color: Colors.white38,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Unsynced count
              Obx(() {
                final svc = Get.find<MeasurementService>();
                return svc.unsyncedCount.value > 0
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${svc.unsyncedCount.value} pending',
                          style: GoogleFonts.ibmPlexMono(
                            fontSize: 10,
                            color: const Color(0xFFFF6B35),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : const SizedBox.shrink();
              }),
            ],
          ),
        ));
  }

  // ── Mode toggle ───────────────────────────────────────────────────────────

  Widget _buildModeToggle(MeasurementService ms) {
    return Obx(() => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131929),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.07)),
          ),
          child: Row(
            children: [
              Text(
                'Provider Mode',
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 12,
                  color: ms.collectionMode.value == 'provider'
                      ? Colors.white
                      : Colors.white38,
                ),
              ),
              const Spacer(),
              Switch(
                value: ms.collectionMode.value == 'raw',
                onChanged: (v) =>
                    ms.collectionMode.value = v ? 'raw' : 'provider',
                activeThumbColor: const Color(0xFF00E5A0),
                trackColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected)
                      ? const Color(0xFF00E5A0).withOpacity(0.3)
                      : Colors.white12,
                ),
              ),
              const Spacer(),
              Text(
                'Raw Mode (No SIM)',
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 12,
                  color: ms.collectionMode.value == 'raw'
                      ? Colors.white
                      : Colors.white38,
                ),
              ),
            ],
          ),
        ));
  }

  // ── START / STOP button ───────────────────────────────────────────────────

  Widget _buildCollectButton(MeasurementService ms) {
    return Obx(() {
      final collecting = ms.isCollecting.value;
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        color: const Color(0xFF0A0E1A),
        child: GestureDetector(
          onTap: collecting ? ms.stopCollection : ms.startCollection,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: double.infinity,
            height: 58,
            decoration: BoxDecoration(
              color: collecting
                  ? const Color(0xFFFF4560)
                  : const Color(0xFF00E5A0),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: (collecting
                          ? const Color(0xFFFF4560)
                          : const Color(0xFF00E5A0))
                      .withOpacity(0.35),
                  blurRadius: 20,
                  spreadRadius: 0,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (collecting) ...[
                    const PulseIndicator(color: Colors.white),
                    const SizedBox(width: 10),
                  ] else
                    const Icon(Icons.sensors, color: Colors.black, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    collecting ? 'STOP COLLECTION' : 'START COLLECTION',
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  String _timeAgo(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}
