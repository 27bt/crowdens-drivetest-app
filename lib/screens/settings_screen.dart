import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/measurement_service.dart';
import '../services/sync_service.dart';
import '../services/database_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _apiUrlCtrl = TextEditingController(text: SyncService.apiBaseUrl);
  final _apiKeyCtrl = TextEditingController(text: SyncService.apiKey);
  int _intervalSec = 3;
  bool _autoSync = true;
  bool _background = false;

  @override
  void initState() {
    super.initState();
    try {
      _intervalSec = Get.find<MeasurementService>().intervalSeconds;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ss = Get.find<SyncService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0E1A),
        title: Text(
          'SETTINGS',
          style: GoogleFonts.ibmPlexMono(
              fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 2),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ── Backend ──────────────────────────────────────────────────
            _section('BACKEND / CLOUD'),
            _inputTile('API Endpoint', _apiUrlCtrl,
                hint: 'https://your-api.com/v1'),
            const SizedBox(height: 10),
            _inputTile('API Key', _apiKeyCtrl,
                hint: 'Bearer token or key', obscure: true),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () {
                // Save into SyncService
                final ss = Get.find<SyncService>();
                SyncService.apiBaseUrl = _apiUrlCtrl.text.trim();
                SyncService.apiKey = _apiKeyCtrl.text.trim();
                ss.autoSync.value = _autoSync;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Backend settings saved')),
                );
              },
              child: const Text('Save Backend Settings'),
            ),
            const SizedBox(height: 10),
            _toggleTile(
              'Auto-sync when online',
              _autoSync,
              (v) => setState(() => _autoSync = v),
              icon: Icons.sync,
            ),
            const SizedBox(height: 20),

            // ── Collection ───────────────────────────────────────────────
            _section('COLLECTION'),
            _sliderTile(
              'Sample interval',
              _intervalSec.toDouble(),
              1,
              30,
              (v) {
                final val = v.round();
                setState(() => _intervalSec = val);
                try {
                  final ms = Get.find<MeasurementService>();
                  ms.setIntervalSeconds(val);
                } catch (_) {}
              },
              unit: 's',
            ),
            const SizedBox(height: 10),
            _toggleTile(
              'Background collection',
              _background,
              (v) async {
                setState(() => _background = v);
                try {
                  final ms = Get.find<MeasurementService>();
                  final ok = await ms.enableBackgroundCollection(v);
                  if (!ok) {
                    setState(() => _background = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Background permission denied')),
                    );
                  }
                } catch (_) {}
              },
              icon: Icons.running_with_errors,
              subtitle: 'Keeps collecting when app is minimized',
            ),
            const SizedBox(height: 20),

            // ── Sync status ──────────────────────────────────────────────
            _section('SYNC STATUS'),
            Obx(() => _infoTile(
                'Connection', ss.isOnline.value ? 'Online' : 'Offline',
                color: ss.isOnline.value
                    ? const Color(0xFF00E5A0)
                    : const Color(0xFFFF4560))),
            const SizedBox(height: 8),
            Obx(() => _infoTile(
                'Last sync', ss.lastSyncTime.value?.toString() ?? 'Never')),
            const SizedBox(height: 8),
            Obx(() => _infoTile('Synced records', '${ss.syncedCount.value}')),
            const SizedBox(height: 20),

            // ── Storage ──────────────────────────────────────────────────
            _section('STORAGE'),
            FutureBuilder<Map<String, dynamic>>(
              future: DatabaseService.getStats(),
              builder: (_, snap) {
                final stats = snap.data ?? {};
                return Column(
                  children: [
                    _infoTile('Total records', '${stats['total'] ?? 0}'),
                    const SizedBox(height: 8),
                    _infoTile('Pending upload', '${stats['unsynced'] ?? 0}',
                        color: const Color(0xFFFF6B35)),
                    const SizedBox(height: 8),
                    _infoTile(
                        'Avg RSRP',
                        stats['avg_rsrp'] != null
                            ? '${(stats['avg_rsrp'] as double).toStringAsFixed(1)} dBm'
                            : '--'),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // ── Danger zone ──────────────────────────────────────────────
            _section('DANGER ZONE'),
            _actionTile(
              'Clear synced records',
              Icons.delete_sweep,
              const Color(0xFFFF6B35),
              () async {
                await DatabaseService.deleteSynced();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Synced records deleted')),
                );
                setState(() {});
              },
            ),
            const SizedBox(height: 8),
            _actionTile(
              'Clear ALL records',
              Icons.delete_forever,
              const Color(0xFFFF4560),
              () async {
                final ok =
                    await _confirm('Delete ALL data? This cannot be undone.');
                if (ok) {
                  await DatabaseService.deleteAll();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All records deleted')),
                  );
                  setState(() {});
                }
              },
            ),
            const SizedBox(height: 30),

            // ── About ─────────────────────────────────────────────────────
            _section('ABOUT'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF131929),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.07)),
              ),
              child: Column(
                children: [
                  Text('Crowdens Drive Test v1.0',
                      style: GoogleFonts.ibmPlexMono(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(
                    'CEF621/MCF621 – Advanced Mobile Communications\n'
                    'Crowdsensed Coverage Prediction Platform',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.ibmPlexMono(
                        fontSize: 10, color: Colors.white38),
                  ),
                  const SizedBox(height: 12),
                  _infoPill('Flutter', const Color(0xFF0084FF)),
                  const SizedBox(height: 6),
                  _infoPill('OpenStreetMap', const Color(0xFF7BE56A)),
                  const SizedBox(height: 6),
                  _infoPill('REST / Firebase Sync', const Color(0xFF00E5A0)),
                ],
              ),
            ),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  // ── Section header ────────────────────────────────────────────────────────

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: GoogleFonts.ibmPlexMono(
            fontSize: 9,
            color: const Color(0xFF00E5A0),
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }

  // ── Tile helpers ──────────────────────────────────────────────────────────

  Widget _inputTile(String label, TextEditingController ctrl,
      {String? hint, bool obscure = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF131929),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: TextField(
        controller: ctrl,
        obscureText: obscure,
        style: GoogleFonts.ibmPlexMono(fontSize: 12, color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle:
              GoogleFonts.ibmPlexMono(fontSize: 10, color: Colors.white38),
          hintText: hint,
          hintStyle:
              GoogleFonts.ibmPlexMono(fontSize: 11, color: Colors.white12),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _toggleTile(String label, bool value, ValueChanged<bool> onChanged,
      {IconData? icon, String? subtitle}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131929),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: Colors.white38),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.ibmPlexMono(
                        fontSize: 13, color: Colors.white)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: GoogleFonts.ibmPlexMono(
                          fontSize: 10, color: Colors.white38)),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFF00E5A0),
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? const Color(0xFF00E5A0).withOpacity(0.3)
                  : Colors.white12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sliderTile(String label, double value, double min, double max,
      ValueChanged<double> onChanged,
      {String unit = ''}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131929),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label,
                  style: GoogleFonts.ibmPlexMono(
                      fontSize: 13, color: Colors.white)),
              const Spacer(),
              Text(
                '${value.round()}$unit',
                style: GoogleFonts.ibmPlexMono(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF00E5A0)),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: (max - min).round(),
            onChanged: onChanged,
            activeColor: const Color(0xFF00E5A0),
            inactiveColor: Colors.white12,
          ),
        ],
      ),
    );
  }

  Widget _infoTile(String label, String value, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131929),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        children: [
          Text(label,
              style:
                  GoogleFonts.ibmPlexMono(fontSize: 12, color: Colors.white54)),
          const Spacer(),
          Text(value,
              style: GoogleFonts.ibmPlexMono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color ?? Colors.white)),
        ],
      ),
    );
  }

  Widget _actionTile(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(label,
                style: GoogleFonts.ibmPlexMono(
                    fontSize: 13, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _infoPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label,
          style: GoogleFonts.ibmPlexMono(fontSize: 11, color: color)),
    );
  }

  Future<bool> _confirm(String msg) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: const Color(0xFF131929),
            content: Text(msg,
                style: GoogleFonts.ibmPlexMono(color: Colors.white70)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel',
                    style: GoogleFonts.ibmPlexMono(color: Colors.white38)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Confirm',
                    style: GoogleFonts.ibmPlexMono(
                        color: const Color(0xFFFF4560))),
              ),
            ],
          ),
        ) ??
        false;
  }
}
