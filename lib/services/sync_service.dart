import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/network_measurement.dart';
import 'database_service.dart';

/// SyncService handles uploading locally-stored measurements to the cloud.
/// Supports:
///  - REST API backend (configure [apiBaseUrl])
///  - Firebase Firestore (enable the firebase bloc below)
class SyncService extends GetxController {
  // ── Config ────────────────────────────────────────────────────────────────
  // Replace with your actual backend URL or update from Settings at runtime
  static String apiBaseUrl = 'https://your-backend-api.com/api/v1';
  static String apiKey = 'YOUR_API_KEY_HERE';
  // Toggle automatic sync when online
  final RxBool autoSync = true.obs;
  // If true the service will attempt to upload to Firestore. Requires
  // Firebase to be configured (google-services.json / GoogleService-Info.plist
  // and firebase_options.dart or native platform config).
  static const bool useFirestore = true;

  bool _firebaseReady = false;

  // ── Observables ──────────────────────────────────────────────────────────
  final RxBool isSyncing = false.obs;
  final RxBool isOnline = false.obs;
  final RxInt syncedCount = 0.obs;
  final RxInt failedCount = 0.obs;
  final RxString syncStatus = 'Not synced'.obs;
  final Rx<DateTime?> lastSyncTime = Rx(null);

  @override
  void onInit() {
    super.onInit();
    if (useFirestore) _initFirebase();
    _listenConnectivity();
  }

  Future<void> _initFirebase() async {
    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
      debugPrint('Firebase initialized');
    } catch (e) {
      _firebaseReady = false;
      debugPrint('Firebase init failed: $e');
    }
  }

  void _listenConnectivity() {
    Connectivity().onConnectivityChanged.listen((results) {
      final connected = results.any((r) => r != ConnectivityResult.none);
      isOnline.value = connected;
      if (connected && !isSyncing.value) {
        _autoSync();
      }
    });

    // Check current status
    Connectivity().checkConnectivity().then((results) {
      isOnline.value = results.any((r) => r != ConnectivityResult.none);
    });
  }

  Future<void> _autoSync() async {
    final count = await DatabaseService.unsyncedCount();
    if (count > 0) {
      await syncNow();
    }
  }

  // ── Manual sync ───────────────────────────────────────────────────────────

  Future<void> syncNow() async {
    if (isSyncing.value) return;
    if (!isOnline.value) {
      syncStatus.value = 'Offline – sync pending';
      return;
    }

    isSyncing.value = true;
    syncStatus.value = 'Syncing...';
    int uploaded = 0;
    int failed = 0;

    try {
      final unsynced = await DatabaseService.getUnsynced();
      if (unsynced.isEmpty) {
        syncStatus.value = 'All data synced ✓';
        isSyncing.value = false;
        return;
      }

      // Upload in batches of 50
      const batchSize = 50;
      for (int i = 0; i < unsynced.length; i += batchSize) {
        final batch = unsynced.skip(i).take(batchSize).toList();
        final success = (useFirestore && _firebaseReady)
            ? await _uploadToFirestore(batch)
            : await _uploadBatch(batch);
        if (success) {
          final ids = batch.map((m) => m.id).toList();
          await DatabaseService.markAsSynced(ids);
          uploaded += batch.length;
          syncStatus.value = 'Uploading... $uploaded/${unsynced.length}';
        } else {
          failed += batch.length;
        }
      }

      syncedCount.value += uploaded;
      failedCount.value = failed;
      lastSyncTime.value = DateTime.now();
      syncStatus.value = failed == 0
          ? 'Synced $uploaded records ✓'
          : 'Synced $uploaded, $failed failed';
    } catch (e) {
      syncStatus.value = 'Sync error: $e';
      debugPrint('Sync error: $e');
    } finally {
      isSyncing.value = false;
    }
  }

  // ── REST API upload ────────────────────────────────────────────────────────

  Future<bool> _uploadBatch(List<NetworkMeasurement> batch) async {
    try {
      final payload = jsonEncode({
        'measurements': batch.map((m) => m.toCloudMap()).toList(),
        'deviceId': 'flutter_app',
        'uploadedAt': DateTime.now().toIso8601String(),
      });

      final response = await http
          .post(
            Uri.parse('$apiBaseUrl/measurements'),
            headers: {
              'Content-Type': 'application/json',
              'X-API-Key': apiKey,
            },
            body: payload,
          )
          .timeout(const Duration(seconds: 30));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('Upload error: $e');
      return false;
    }
  }

  // ── Firestore upload (alternative) ─────────────────────────────────────
  Future<bool> _uploadToFirestore(List<NetworkMeasurement> batch) async {
    try {
      final firestore = FirebaseFirestore.instance;
      final writeBatch = firestore.batch();
      for (final m in batch) {
        final docRef = firestore.collection('measurements').doc(m.id);
        writeBatch.set(docRef, m.toCloudMap());
      }
      await writeBatch.commit();
      return true;
    } catch (e) {
      debugPrint('Firestore error: $e');
      return false;
    }
  }

  // ── Firebase Firestore (alternative) ─────────────────────────────────────
  // Uncomment and configure if using Firebase:
  //
  // Future<bool> _uploadToFirestore(List<NetworkMeasurement> batch) async {
  //   try {
  //     final firestore = FirebaseFirestore.instance;
  //     final writeBatch = firestore.batch();
  //     for (final m in batch) {
  //       final docRef = firestore.collection('measurements').doc(m.id);
  //       writeBatch.set(docRef, m.toCloudMap());
  //     }
  //     await writeBatch.commit();
  //     return true;
  //   } catch (e) {
  //     debugPrint('Firestore error: $e');
  //     return false;
  //   }
  // }

  // ── Export to CSV ─────────────────────────────────────────────────────────

  Future<String> exportToCsv() async {
    final all = await DatabaseService.getAll();
    final header = [
      'id',
      'timestamp',
      'latitude',
      'longitude',
      'altitude',
      'speed',
      'battery',
      'deviceManufacturer',
      'deviceModel',
      'deviceId',
      'cumulativeKm',
      'networkType',
      'operatorName',
      'cellId',
      'mcc',
      'mnc',
      'lac',
      'pci',
      'rsrp',
      'rsrq',
      'sinr',
      'rssi',
      'band',
      'earfcn',
    ].join(',');

    final rows = all
        .map((m) => [
              m.id,
              m.timestamp.toIso8601String(),
              m.latitude,
              m.longitude,
              m.altitude ?? '',
              m.speed ?? '',
              m.battery ?? '',
              m.deviceManufacturer ?? '',
              m.deviceModel ?? '',
              m.deviceId ?? '',
              m.cumulativeKm ?? '',
              m.networkType,
              m.operatorName ?? '',
              m.cellId ?? '',
              m.mcc ?? '',
              m.mnc ?? '',
              m.lac ?? '',
              m.pci ?? '',
              m.rsrp ?? '',
              m.rsrq ?? '',
              m.sinr ?? '',
              m.rssi ?? '',
              m.band ?? '',
              m.earfcn ?? '',
            ].join(','))
        .join('\n');

    return '$header\n$rows';
  }
}
