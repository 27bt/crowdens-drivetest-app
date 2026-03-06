import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../services/measurement_service.dart';
import '../services/database_service.dart';
import '../models/network_measurement.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late final MapController _mapController;
  List<NetworkMeasurement> _allMeasurements = [];
  bool _loading = true;
  bool _followGps = false;
  SignalQuality? _filter;

  final Map<String, bool> _layerVisibility = {
    'heatmap': true,
    'path': true,
    'markers': true,
  };

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _loadMeasurements();

    // Listen for new measurements from the service
    final ms = Get.find<MeasurementService>();
    ever(ms.sessionMeasurements, (_) {
      setState(() {
        if (ms.sessionMeasurements.isNotEmpty) {
          _allMeasurements = [
            ..._allMeasurements,
            ms.sessionMeasurements.last,
          ];
          if (_followGps) {
            final last = ms.sessionMeasurements.last;
            final zoom = (_mapController.camera.zoom > 0)
                ? _mapController.camera.zoom
                : 15.0;
            _mapController.move(
              LatLng(last.latitude, last.longitude),
              zoom,
            );
          }
        }
      });
    });
  }

  Future<void> _loadMeasurements() async {
    setState(() => _loading = true);
    _allMeasurements = await DatabaseService.getAll(limit: 2000);
    setState(() => _loading = false);
  }

  List<NetworkMeasurement> get _filtered {
    if (_filter == null) return _allMeasurements;
    return _allMeasurements.where((m) => m.quality == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ms = Get.find<MeasurementService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: Stack(
        children: [
          _buildMap(ms),
          _buildTopBar(),
          _buildLegend(),
          _buildLayerControl(),
          _buildFilterBar(),
          if (_loading)
            const Center(
                child: CircularProgressIndicator(color: Color(0xFF00E5A0))),
        ],
      ),
    );
  }

  // ── Map ───────────────────────────────────────────────────────────────────

  Widget _buildMap(MeasurementService ms) {
    final measurements = _filtered;
    final ms2 = Get.find<MeasurementService>();

    // Default center – Douala, Cameroon or last known position
    final center = measurements.isNotEmpty
        ? LatLng(measurements.last.latitude, measurements.last.longitude)
        : LatLng(4.0483, 9.7043);

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 15,
        maxZoom: 19,
        minZoom: 5,
      ),
      children: [
        // ── Base tile layer (OpenStreetMap, free) ───────────────────────
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.drivetest.app',
          subdomains: const [],
          // Dark map overlay
          tileProvider: NetworkTileProvider(),
        ),

        // ── Coverage path polyline ──────────────────────────────────────
        if (_layerVisibility['path']! && measurements.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: measurements
                    .map((m) => LatLng(m.latitude, m.longitude))
                    .toList(),
                color: Colors.white.withOpacity(0.15),
                strokeWidth: 2.5,
                isDotted: false,
              ),
            ],
          ),

        // ── Coverage circles (heatmap-style) ──────────────────────────
        if (_layerVisibility['heatmap']!)
          CircleLayer(
            circles: measurements.map((m) {
              final color = Color(m.qualityColor);
              return CircleMarker(
                point: LatLng(m.latitude, m.longitude),
                radius: 8,
                color: color.withOpacity(0.5),
                borderColor: color.withOpacity(0.8),
                borderStrokeWidth: 1.5,
                useRadiusInMeter: false,
              );
            }).toList(),
          ),

        // ── Measurement point markers ─────────────────────────────────
        if (_layerVisibility['markers']!)
          MarkerLayer(
            markers: measurements.map((m) {
              final isCovHole = m.quality == SignalQuality.coverageHole;
              return Marker(
                point: LatLng(m.latitude, m.longitude),
                width: isCovHole ? 20 : 12,
                height: isCovHole ? 20 : 12,
                child: Tooltip(
                  message: 'RSRP: ${m.rsrp?.toStringAsFixed(1) ?? '--'} dBm\n'
                      'SINR: ${m.sinr?.toStringAsFixed(1) ?? '--'} dB\n'
                      '${m.qualityLabel}',
                  child: Container(
                    decoration: BoxDecoration(
                      color: Color(m.qualityColor),
                      shape: isCovHole ? BoxShape.rectangle : BoxShape.circle,
                      borderRadius: isCovHole ? BorderRadius.circular(4) : null,
                    ),
                    child: isCovHole
                        ? const Icon(Icons.close, size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),

        // ── Live GPS position marker ──────────────────────────────────
        Obx(() {
          final lat = ms2.currentLat.value;
          final lon = ms2.currentLon.value;
          if (lat == 0 && lon == 0) return const SizedBox.shrink();
          return MarkerLayer(
            markers: [
              Marker(
                point: LatLng(lat, lon),
                width: 28,
                height: 28,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF0084FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.my_location,
                      size: 16, color: Colors.white),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  // ── Top bar ───────────────────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xE60A0E1A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Text(
                'COVERAGE MAP',
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 1.5,
                ),
              ),
              const Spacer(),
              // Sample count
              Text(
                '${_filtered.length} pts',
                style: GoogleFonts.ibmPlexMono(
                  fontSize: 11,
                  color: const Color(0xFF00E5A0),
                ),
              ),
              const SizedBox(width: 12),
              // Follow GPS toggle
              GestureDetector(
                onTap: () => setState(() => _followGps = !_followGps),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _followGps
                        ? const Color(0xFF0084FF).withOpacity(0.2)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color:
                          _followGps ? const Color(0xFF0084FF) : Colors.white24,
                    ),
                  ),
                  child: Icon(
                    Icons.gps_fixed,
                    size: 16,
                    color:
                        _followGps ? const Color(0xFF0084FF) : Colors.white38,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Refresh
              GestureDetector(
                onTap: _loadMeasurements,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(Icons.refresh,
                      size: 16, color: Colors.white38),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Legend ────────────────────────────────────────────────────────────────

  Widget _buildLegend() {
    const items = [
      ('≥ -80 Excellent', 0xFF00E5A0),
      ('≥ -90 Good', 0xFF7BE56A),
      ('≥ -100 Fair', 0xFFFFC107),
      ('≥ -110 Poor', 0xFFFF6B35),
      ('< -110 Cov. Hole', 0xFFFF4560),
    ];

    return Positioned(
      top: 90,
      right: 12,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xE60A0E1A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: items.map((item) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Color(item.$2),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    item.$1,
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 9,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── Layer control ─────────────────────────────────────────────────────────

  Widget _buildLayerControl() {
    return Positioned(
      bottom: 90,
      right: 12,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xE60A0E1A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Column(
          children: [
            _layerBtn('heatmap', Icons.bubble_chart),
            const SizedBox(height: 6),
            _layerBtn('path', Icons.timeline),
            const SizedBox(height: 6),
            _layerBtn('markers', Icons.place),
          ],
        ),
      ),
    );
  }

  Widget _layerBtn(String key, IconData icon) {
    final active = _layerVisibility[key] ?? true;
    return GestureDetector(
      onTap: () => setState(() => _layerVisibility[key] = !active),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF00E5A0).withOpacity(0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? const Color(0xFF00E5A0) : Colors.white24,
          ),
        ),
        child: Icon(icon,
            size: 16, color: active ? const Color(0xFF00E5A0) : Colors.white38),
      ),
    );
  }

  // ── Filter bar ────────────────────────────────────────────────────────────

  Widget _buildFilterBar() {
    return Positioned(
      bottom: 16,
      left: 12,
      right: 60,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xE60A0E1A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _filterChip(null, 'ALL', Colors.white),
            _filterChip(
                SignalQuality.excellent, 'EXC', const Color(0xFF00E5A0)),
            _filterChip(SignalQuality.good, 'GOOD', const Color(0xFF7BE56A)),
            _filterChip(SignalQuality.fair, 'FAIR', const Color(0xFFFFC107)),
            _filterChip(SignalQuality.poor, 'POOR', const Color(0xFFFF6B35)),
            _filterChip(
                SignalQuality.coverageHole, 'HOLES', const Color(0xFFFF4560)),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(SignalQuality? q, String label, Color color) {
    final selected = _filter == q;
    return GestureDetector(
      onTap: () => setState(() => _filter = q),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? color : Colors.white12),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.ibmPlexMono(
              fontSize: 10,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? color : Colors.white38,
            ),
          ),
        ),
      ),
    );
  }
}
