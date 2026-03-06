import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';
import '../services/measurement_service.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';
import '../models/network_measurement.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  List<NetworkMeasurement> _measurements = [];
  Map<String, dynamic> _stats = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _load();
    // Refresh history automatically when new session measurements are added
    try {
      final ms = Get.find<MeasurementService>();
      ms.sessionMeasurements.listen((_) {
        if (mounted) _load();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _measurements = await DatabaseService.getAll(limit: 500);
    _stats = await DatabaseService.getStats();
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0E1A),
        title: Text(
          'HISTORY',
          style: GoogleFonts.ibmPlexMono(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share, color: Colors.white54),
            onPressed: _exportCsv,
            tooltip: 'Export CSV',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.white54),
            onPressed: _confirmDelete,
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          indicatorColor: const Color(0xFF00E5A0),
          labelStyle: GoogleFonts.ibmPlexMono(fontSize: 11, letterSpacing: 1),
          tabs: const [Tab(text: 'RECORDS'), Tab(text: 'ANALYTICS')],
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00E5A0)))
          : TabBarView(
              controller: _tab,
              children: [
                _buildRecordsList(),
                _buildAnalytics(),
              ],
            ),
    );
  }

  // ── Records list ──────────────────────────────────────────────────────────

  Widget _buildRecordsList() {
    if (_measurements.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sensors_off, size: 48, color: Colors.white12),
            const SizedBox(height: 16),
            Text(
              'No measurements yet',
              style: GoogleFonts.ibmPlexMono(color: Colors.white38),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFF00E5A0),
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: _measurements.length,
        itemBuilder: (_, i) => _recordTile(_measurements[i]),
      ),
    );
  }

  Widget _recordTile(NetworkMeasurement m) {
    final color = Color(m.qualityColor);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // colored left strip
          Container(
            width: 3,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                bottomLeft: Radius.circular(12),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF131929),
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.06)),
                  right: BorderSide(color: Colors.white.withOpacity(0.06)),
                  bottom: BorderSide(color: Colors.white.withOpacity(0.06)),
                ),
              ),
              child: Row(
                children: [
                  // Signal quality dot
                  Container(
                    width: 10,
                    height: 10,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _tag(m.networkType, color),
                            const SizedBox(width: 6),
                            Text(
                              m.operatorName ?? 'Unknown operator',
                              style: GoogleFonts.ibmPlexMono(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'RSRP ${m.rsrp?.toStringAsFixed(1) ?? '--'} dBm  '
                          'SINR ${m.sinr?.toStringAsFixed(1) ?? '--'} dB  '
                          'RSRQ ${m.rsrq?.toStringAsFixed(1) ?? '--'} dB',
                          style: GoogleFonts.ibmPlexMono(
                              fontSize: 10, color: color),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${m.latitude.toStringAsFixed(5)}, ${m.longitude.toStringAsFixed(5)}  '
                          '· ${_fmtTime(m.timestamp)} ${m.battery != null ? '· ${m.battery}%' : ''}',
                          style: GoogleFonts.ibmPlexMono(
                              fontSize: 9, color: Colors.white24),
                        ),
                      ],
                    ),
                  ),
                  // Sync status
                  Icon(
                    m.isSynced ? Icons.cloud_done : Icons.cloud_off,
                    size: 14,
                    color:
                        m.isSynced ? const Color(0xFF00E5A0) : Colors.white24,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
    );
  }

  // ── Analytics tab ─────────────────────────────────────────────────────────

  Widget _buildAnalytics() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildStatSummary(),
          const SizedBox(height: 16),
          _buildQualityDistribution(),
          const SizedBox(height: 16),
          _buildRsrpChart(),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildStatSummary() {
    final total = _stats['total'] ?? 0;
    final synced = _stats['synced'] ?? 0;
    final unsynced = _stats['unsynced'] ?? 0;
    final avgRsrp = _stats['avg_rsrp'];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.5,
      children: [
        _statBox('TOTAL', '$total', const Color(0xFF0084FF)),
        _statBox('SYNCED', '$synced', const Color(0xFF00E5A0)),
        _statBox('PENDING', '$unsynced', const Color(0xFFFF6B35)),
        _statBox(
          'AVG RSRP',
          avgRsrp != null
              ? '${(avgRsrp as double).toStringAsFixed(1)} dBm'
              : '--',
          const Color(0xFFFFC107),
        ),
      ],
    );
  }

  Widget _statBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131929),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label,
              style: GoogleFonts.ibmPlexMono(
                  fontSize: 9, color: Colors.white38, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(value,
              style: GoogleFonts.ibmPlexMono(
                  fontSize: 18, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Widget _buildQualityDistribution() {
    final counts = <SignalQuality, int>{};
    for (final m in _measurements) {
      counts[m.quality] = (counts[m.quality] ?? 0) + 1;
    }
    final total = _measurements.length;
    if (total == 0) return const SizedBox.shrink();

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
          Text('SIGNAL QUALITY DISTRIBUTION',
              style: GoogleFonts.ibmPlexMono(
                  fontSize: 10, color: Colors.white38, letterSpacing: 1.5)),
          const SizedBox(height: 16),
          ...SignalQuality.values.map((q) {
            final count = counts[q] ?? 0;
            final pct = count / total;
            final color = Color(NetworkMeasurement.qualityColors[q]!);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(q.name.toUpperCase(),
                          style: GoogleFonts.ibmPlexMono(
                              fontSize: 10, color: color)),
                      const Spacer(),
                      Text('$count (${(pct * 100).toStringAsFixed(1)}%)',
                          style: GoogleFonts.ibmPlexMono(
                              fontSize: 10, color: Colors.white54)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 6,
                      backgroundColor: Colors.white.withOpacity(0.05),
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRsrpChart() {
    final pts = _measurements
        .where((m) => m.rsrp != null)
        .toList()
        .reversed
        .take(100)
        .toList();
    if (pts.isEmpty) return const SizedBox.shrink();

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
          Text('RSRP TREND (last 100 samples)',
              style: GoogleFonts.ibmPlexMono(
                  fontSize: 10, color: Colors.white38, letterSpacing: 1.5)),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                      color: Colors.white.withOpacity(0.05), strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (v, _) => Text(
                        '${v.toInt()}',
                        style: GoogleFonts.ibmPlexMono(
                            fontSize: 8, color: Colors.white24),
                      ),
                    ),
                  ),
                  bottomTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: pts
                        .asMap()
                        .entries
                        .map((e) => FlSpot(e.key.toDouble(), e.value.rsrp!))
                        .toList(),
                    isCurved: true,
                    color: const Color(0xFF00E5A0),
                    barWidth: 2,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF00E5A0).withOpacity(0.08),
                    ),
                  ),
                  // Reference lines
                  LineChartBarData(
                    spots: List.generate(
                        pts.length, (i) => FlSpot(i.toDouble(), -100)),
                    color: const Color(0xFFFF4560).withOpacity(0.4),
                    barWidth: 1,
                    dashArray: [5, 5],
                    dotData: FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _chartLegendItem('RSRP', const Color(0xFF00E5A0)),
              const SizedBox(width: 12),
              _chartLegendItem('-100 dBm threshold', const Color(0xFFFF4560)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chartLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(width: 16, height: 2, color: color),
        const SizedBox(width: 5),
        Text(label,
            style: GoogleFonts.ibmPlexMono(fontSize: 9, color: Colors.white38)),
      ],
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _exportCsv() async {
    final ss = Get.find<SyncService>();
    final csv = await ss.exportToCsv();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/drivetest_export.csv');
    await file.writeAsString(csv);
    await Share.shareXFiles([XFile(file.path)], subject: 'Drive Test Export');
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF131929),
        title: Text('Delete Records',
            style: GoogleFonts.ibmPlexMono(color: Colors.white)),
        content: Text(
          'Delete synced records to free space?',
          style: GoogleFonts.ibmPlexMono(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel',
                style: GoogleFonts.ibmPlexMono(color: Colors.white38)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete Synced',
                style: GoogleFonts.ibmPlexMono(color: const Color(0xFFFF4560))),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await DatabaseService.deleteSynced();
      await _load();
    }
  }

  String _fmtTime(DateTime t) {
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}:'
        '${t.second.toString().padLeft(2, '0')}';
  }
}
