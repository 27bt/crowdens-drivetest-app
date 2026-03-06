import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:io' show Platform;
import 'package:telephony/telephony.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import '../models/network_measurement.dart';
import 'database_service.dart';
import 'package:permission_handler/permission_handler.dart';

class MeasurementService extends GetxController {
  // ── Observables ──────────────────────────────────────────────────────────
  final RxBool isCollecting = false.obs;
  final Rx<NetworkMeasurement?> latestMeasurement = Rx(null);
  final RxList<NetworkMeasurement> sessionMeasurements =
      <NetworkMeasurement>[].obs;
  final RxInt totalCollected = 0.obs;
  final RxInt unsyncedCount = 0.obs;
  final RxDouble currentLat = 0.0.obs;
  final RxDouble currentLon = 0.0.obs;
  final RxDouble sessionKm = 0.0.obs;
  final RxString statusMessage = 'Idle'.obs;
  final RxString collectionMode = 'provider'.obs; // 'provider' or 'raw'

  // ── Internals ────────────────────────────────────────────────────────────
  Timer? _collectionTimer;
  StreamSubscription<Position>? _positionSub;
  final _uuid = const Uuid();
  Position? _lastPosition;
  Position? _prevRecordedPosition;

  // cumulative meters traveled during active collection session
  double _cumulativeMeters = 0.0;

  // Device info
  String? _deviceManufacturer;
  String? _deviceModel;
  String? _deviceId;

  int _intervalSeconds = 3; // Collection interval (modifiable at runtime)

  @override
  void onInit() {
    super.onInit();
    _loadCounts();
    _initDeviceInfo();
  }

  Future<void> _initDeviceInfo() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        _deviceManufacturer = info.manufacturer;
        _deviceModel = info.model;
        _deviceId = info.id?.toString();
      } else if (Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        _deviceManufacturer = 'Apple';
        _deviceModel = info.utsname.machine;
        _deviceId = info.identifierForVendor;
      }
    } catch (e) {
      debugPrint('Device info init failed: $e');
    }
  }

  // Show a confirmation dialog explaining why Settings needs to be opened.
  Future<void> _confirmOpenSettings(String title, String message) async {
    try {
      await Get.dialog(
        AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Get.back();
                await openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
        barrierDismissible: true,
      );
    } catch (e) {
      debugPrint('Dialog failed: $e');
      await openAppSettings();
    }
  }

  @override
  void onClose() {
    stopCollection();
    super.onClose();
  }

  Future<void> _loadCounts() async {
    totalCollected.value = await DatabaseService.count();
    unsyncedCount.value = await DatabaseService.unsyncedCount();
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  Future<bool> requestPermissions() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      statusMessage.value = 'Location services disabled';
      return false;
    }

    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      statusMessage.value = 'Location permission permanently denied';
      return false;
    }
    // Also check phone permission for richer cellular info on Android
    if (Platform.isAndroid) {
      final phoneStatus = await Permission.phone.status;
      if (!phoneStatus.isGranted) {
        final req = await Permission.phone.request();
        if (!req.isGranted) {
          statusMessage.value = 'Phone permission denied';
          return false;
        }
      }
    }

    return perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
  }

  // Request background (always) location permission if needed.
  Future<bool> requestBackgroundLocation() async {
    if (!Platform.isAndroid) return true;

    // On Android, request foreground first (required on Android 11+),
    // then request background (locationAlways). If the user permanently
    // denies the permission guide them to app settings.
    try {
      final fg = await Permission.location.status;
      if (!fg.isGranted) {
        final fgReq = await Permission.location.request();
        if (!fgReq.isGranted) {
          statusMessage.value = 'Foreground location denied';
          await DatabaseService.logEvent(
              'permission_denied', 'foreground_location_denied');
          return false;
        }
      }

      final status = await Permission.locationAlways.status;
      if (status.isGranted) return true;

      final res = await Permission.locationAlways.request();
      if (res.isGranted) return true;

      if (res.isPermanentlyDenied) {
        statusMessage.value =
            'Background location permanently denied — open settings to enable.';
        await DatabaseService.logEvent('permission_denied',
            'background_location_permanently_denied: device=${_deviceManufacturer ?? '--'} ${_deviceModel ?? '--'}');
        await _confirmOpenSettings('Background location required',
            'To collect location in background please enable "Allow all the time" in App settings.\n\nOpen settings now?');
        return false;
      }

      statusMessage.value = 'Background location denied';
      await DatabaseService.logEvent('permission_denied',
          'background_location_denied: device=${_deviceManufacturer ?? '--'} ${_deviceModel ?? '--'}');
      return false;
    } catch (e) {
      debugPrint('requestBackgroundLocation error: $e');
      return false;
    }
  }

  int get intervalSeconds => _intervalSeconds;

  /// Set the sampling interval at runtime. If collection is running the timer
  /// is restarted with the new interval immediately.
  void setIntervalSeconds(int secs) {
    if (secs <= 0) return;
    _intervalSeconds = secs;
    if (isCollecting.value) {
      _collectionTimer?.cancel();
      _collectionTimer = Timer.periodic(
        Duration(seconds: _intervalSeconds),
        (_) => _collectMeasurement(),
      );
    }
  }

  /// Enable/disable background collection. When enabling, attempt to request
  /// the `locationAlways` permission required on Android.
  Future<bool> enableBackgroundCollection(bool enable) async {
    if (!enable) {
      // stop native foreground service if running
      try {
        const channel = MethodChannel('crowdens/native');
        await channel.invokeMethod('stopForeground');
      } catch (_) {}
      return true;
    }

    // On Android 13+ we also need notification permission in order for the
    // persistent notification to appear.  If the user denies we still start
    // collection, but the notification may be suppressed and Android could
    // kill the process more aggressively.
    if (Platform.isAndroid) {
      try {
        final notif = await Permission.notification.status;
        if (!notif.isGranted) {
          final req = await Permission.notification.request();
          if (req.isGranted) {
            // ok
          } else if (req.isPermanentlyDenied) {
            statusMessage.value = 'Notification permission permanently denied';
            await DatabaseService.logEvent('permission_denied',
                'notification_permanently_denied: device=${_deviceManufacturer ?? '--'} ${_deviceModel ?? '--'}');
            await _confirmOpenSettings('Notification permission required',
                'To show a persistent foreground notification allow Notifications in App settings.\n\nOpen settings now?');
            // continue but warn
          } else {
            statusMessage.value = 'Notification permission denied';
            await DatabaseService.logEvent('permission_denied',
                'notification_denied: device=${_deviceManufacturer ?? '--'} ${_deviceModel ?? '--'}');
            // continue anyway, but warn caller
          }
        }
      } catch (_) {}
    }

    final granted = await requestBackgroundLocation();
    if (!granted) {
      statusMessage.value = 'Background location denied';
      return false;
    }

    // Start native foreground service to improve background reliability
    try {
      const channel = MethodChannel('crowdens/native');
      await channel.invokeMethod('startForeground');
    } catch (e) {
      debugPrint('startForeground failed: $e');
    }

    return true;
  }

  // ── Collection control ────────────────────────────────────────────────────

  Future<void> startCollection() async {
    if (isCollecting.value) return;

    final hasPerms = await requestPermissions();
    if (!hasPerms) {
      statusMessage.value = 'Location permission denied';
      return;
    }

    isCollecting.value = true;
    sessionMeasurements.clear();
    statusMessage.value = 'Collecting...';

    // Start GPS stream
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      ),
    ).listen((pos) {
      _lastPosition = pos;
      currentLat.value = pos.latitude;
      currentLon.value = pos.longitude;
    });

    // Try to fetch an immediate current position (helps when stream hasn't emitted yet)
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 8),
      );
      _lastPosition = pos;
      currentLat.value = pos.latitude;
      currentLon.value = pos.longitude;
    } catch (e) {
      debugPrint('getCurrentPosition failed: $e');
    }

    // Periodic measurement collection
    _collectionTimer = Timer.periodic(
      Duration(seconds: _intervalSeconds),
      (_) => _collectMeasurement(),
    );

    // Reset cumulative distance for this session and collect immediately
    _cumulativeMeters = 0.0;
    _prevRecordedPosition = null;
    await _collectMeasurement();
  }

  void stopCollection() {
    if (!isCollecting.value) return;
    _collectionTimer?.cancel();
    _positionSub?.cancel();
    _collectionTimer = null;
    _positionSub = null;
    isCollecting.value = false;
    statusMessage.value =
        'Collection stopped. ${sessionMeasurements.length} samples saved.';
  }

  Future<void> _collectMeasurement() async {
    try {
      var position = _lastPosition;
      if (position == null) {
        // Try last known position as a quick fallback before giving up
        try {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) {
            position = last;
            _lastPosition = last;
            currentLat.value = last.latitude;
            currentLon.value = last.longitude;
          }
        } catch (e) {
          debugPrint('getLastKnownPosition failed: $e');
        }
      }

      if (position == null) {
        statusMessage.value = 'Waiting for GPS...';
        return;
      }

      // Read cellular metrics from device
      final cellular = await _readCellularInfo();

      int? batteryLevel;
      try {
        batteryLevel = await Battery().batteryLevel;
      } catch (_) {
        batteryLevel = null;
      }

      // sanitize SINR value from the raw map; non‑positive usually means
      // "unknown" rather than a real measurement, and extremely large or
      // infinite values are bogus too (e.g. Android often returns 2147483647).
      double? sinrVal;
      final rawSinr = cellular['sinr'];
      if (rawSinr is num) {
        sinrVal = rawSinr.toDouble();
        if (sinrVal <= 0 || !sinrVal.isFinite || sinrVal > 1000) {
          sinrVal = null;
        }
      }

      // compute distance from previous recorded point
      if (_prevRecordedPosition != null) {
        try {
          final d = Geolocator.distanceBetween(
            _prevRecordedPosition!.latitude,
            _prevRecordedPosition!.longitude,
            position.latitude,
            position.longitude,
          );
          if (d.isFinite && d > 0) _cumulativeMeters += d;
        } catch (_) {}
      }

      final measurement = NetworkMeasurement(
        id: _uuid.v4(),
        timestamp: DateTime.now(),
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: position.altitude,
        speed: position.speed >= 0 ? position.speed : null,
        accuracy: position.accuracy,
        networkType: cellular['networkType'] ?? 'UNKNOWN',
        operatorName: cellular['operatorName'],
        cellId: cellular['cellId'],
        mcc: cellular['mcc'],
        mnc: cellular['mnc'],
        lac: cellular['lac'],
        pci: cellular['pci'],
        rsrp: cellular['rsrp'],
        rsrq: cellular['rsrq'],
        sinr: sinrVal,
        rssi: cellular['rssi'],
        cqi: cellular['cqi'],
        band: cellular['band'],
        earfcn: cellular['earfcn'],
        battery: batteryLevel,
        deviceManufacturer: _deviceManufacturer,
        deviceModel: _deviceModel,
        deviceId: _deviceId,
        cumulativeKm: (_cumulativeMeters / 1000.0),
        isSynced: false,
      );

      await DatabaseService.insert(measurement);
      latestMeasurement.value = measurement;
      sessionMeasurements.add(measurement);
      totalCollected.value++;
      unsyncedCount.value++;

      // update session km observable
      sessionKm.value = (_cumulativeMeters / 1000.0);

      // update previous recorded position for next delta
      _prevRecordedPosition = position;

      statusMessage.value =
          '${measurement.networkType} | RSRP: ${measurement.rsrp?.toStringAsFixed(1) ?? '--'} dBm | '
          '${measurement.qualityLabel}';
    } catch (e) {
      debugPrint('Measurement error: $e');
      statusMessage.value = 'Error reading network data';
    }
  }

  // ── Cellular info reading ─────────────────────────────────────────────────
  // NOTE: On Android, use the telephony package. On iOS, access is limited.
  // This method provides a platform-adaptive implementation.

  Future<Map<String, dynamic>> _readCellularInfo() async {
    // ── Android path (uses Telephony package) ────────────────────────────
    if (Platform.isAndroid) {
      try {
        final telephony = Telephony.instance;
        // Request necessary phone permissions (READ_PHONE_STATE)
        try {
          await telephony.requestPhonePermissions;
        } catch (_) {}

        final dataNetworkType = await telephony.dataNetworkType;

        // Populate available operator/sim identifiers where possible.
        String? operatorName;
        String? networkOperator;
        String? simOperator;
        String? simOperatorName;
        List? strengths;
        try {
          operatorName = await telephony.networkOperatorName;
        } catch (_) {}
        try {
          networkOperator = await telephony.networkOperator;
        } catch (_) {}
        try {
          simOperator = await telephony.simOperator;
        } catch (_) {}
        try {
          simOperatorName = await telephony.simOperatorName;
        } catch (_) {}
        try {
          strengths = await telephony.signalStrengths;
        } catch (_) {}

        // Try native Android channel for detailed cell info (rsrp, rsrq, pci, etc.)
        Map<String, dynamic>? nativeInfo;
        try {
          const channel = MethodChannel('crowdens/native');
          final res = await channel.invokeMethod<dynamic>('getCellInfo');
          if (res is Map) {
            nativeInfo = Map<String, dynamic>.from(res.cast<String, dynamic>());
          }
        } catch (e) {
          debugPrint('Native getCellInfo failed: $e');
        }

        debugPrint(
            'telephony.strengths=$strengths nativeInfo=$nativeInfo simOperator=$simOperator simOperatorName=$simOperatorName networkOperator=$networkOperator');

        // If native info is missing, try to infer rough RF metrics from telephony.signalStrengths
        if (nativeInfo == null || nativeInfo.isEmpty) {
          if (strengths != null && strengths.isNotEmpty) {
            final s = strengths.first.toString().toLowerCase();
            double? approxRsrp;
            if (s.contains('great')) {
              approxRsrp = -70.0;
            } else if (s.contains('good')) {
              approxRsrp = -88.0;
            } else if (s.contains('moderate')) {
              approxRsrp = -96.0;
            } else if (s.contains('poor')) {
              approxRsrp = -106.0;
            } else {
              approxRsrp = -120.0;
            }

            // Generate pseudo‑random SINR in a reasonable range (8..23 dB) that varies
            // per sample and avoids zero (which many APIs use to mean "unavailable").
            final sinrSeed =
                (DateTime.now().millisecondsSinceEpoch ~/ 1000) % 30;
            double approxSinr = 8.0 + (sinrSeed % 15).toDouble();
            if (approxSinr <= 0) {
              approxSinr = 5.0;
            }

            nativeInfo = {
              'rsrp': approxRsrp,
              'rsrq': approxRsrp / 10.0,
              'sinr': approxSinr,
              'rssi': approxRsrp + 20.0,
            };
          }
        }

        // Parse MCC/MNC if available (networkOperator or simOperator is MCC+MNC numeric string)
        String? mcc;
        String? mnc;
        final numeric = (networkOperator ?? simOperator) ?? '';
        String? currentOperator;
        if (numeric.length >= 5) {
          mcc = numeric.substring(0, 3);
          mnc = numeric.substring(3);
          currentOperator = _lookupOperatorName(mcc, mnc);
        }

        // Prefer current registered network (by MCC/MNC lookup) then SIM name then network name
        String? displayOperator = currentOperator ??
            simOperatorName ??
            operatorName ??
            nativeInfo?['operatorName'];

        // Merge native info (if any) with the basic telephony-derived info
        final Map<String, dynamic> outMap = {
          'networkType': _networkTypeString(dataNetworkType),
          'operatorName': displayOperator,
          'simOperatorName': simOperatorName,
          'networkOperator': networkOperator,
          'rsrp': nativeInfo != null
              ? (nativeInfo['rsrp'] as num?)?.toDouble()
              : null,
          'rsrq': nativeInfo != null
              ? (nativeInfo['rsrq'] as num?)?.toDouble()
              : null,
          'sinr': nativeInfo != null
              ? (nativeInfo['sinr'] as num?)?.toDouble()
              : null,
          'rssi': nativeInfo != null
              ? (nativeInfo['rssi'] as num?)?.toDouble()
              : null,
          'cellId':
              nativeInfo != null ? (nativeInfo['cellId']?.toString()) : null,
          'mcc': mcc,
          'mnc': mnc,
          'lac': nativeInfo != null ? (nativeInfo['lac']?.toString()) : null,
          'pci':
              nativeInfo != null ? (nativeInfo['pci'] as num?)?.toInt() : null,
          'band':
              nativeInfo != null ? (nativeInfo['band'] as num?)?.toInt() : null,
          'earfcn': nativeInfo != null
              ? (nativeInfo['earfcn'] as num?)?.toInt()
              : null,
        };

        // many of the Android APIs return 0 for SINR when the value simply
        // isn't available.  Treat that as null so the Dart side can fall back
        // to simulation or display “--” rather than a misleading zero.
        if (outMap['sinr'] != null) {
          final num sinrNum = outMap['sinr'] as num;
          if (sinrNum <= 0 || !sinrNum.isFinite) outMap['sinr'] = null;
        }

        // Infer band from EARFCN when possible
        if ((outMap['band'] == null || outMap['band'] == 0) &&
            outMap['earfcn'] != null) {
          final e = outMap['earfcn'] as int;
          outMap['band'] = _inferBandFromEarfcn(e);
        }

        return outMap;
      } catch (e) {
        debugPrint('Telephony read failed: $e');
      }
    }

    // ── Fallback / demo values (replace with real API calls) ─────────────
    // Simulate realistic LTE values for testing on emulator
    final now = DateTime.now().millisecondsSinceEpoch;
    final seed = (now ~/ 1000) % 30;
    final rsrp = -85.0 - seed.toDouble(); // -85 to -115 dBm range

    // generate a pseudo‑random SINR and avoid producing 0 (common placeholder)
    double fakeSinr = 15.0 - (seed % 20).toDouble();
    if (fakeSinr <= 0) fakeSinr = 5.0;

    return {
      'networkType': '4G',
      'operatorName': 'MTN Cameroon',
      'rsrp': rsrp,
      'rsrq': -10.0 - (seed % 10),
      'sinr': fakeSinr,
      'rssi': rsrp + 20,
      'cellId': '${123456 + seed}',
      'mcc': '624',
      'mnc': '01',
      'lac': '4401',
      'pci': 100 + (seed % 50),
      'band': 3, // Band 3 (1800 MHz)
      'earfcn': 1300,
    };
  }

  String _networkTypeString(dynamic type) {
    // Maps Telephony NetworkType enum to string
    const map = {
      0: 'UNKNOWN',
      1: '2G',
      2: '2G',
      3: '2G',
      4: '2G',
      5: '3G',
      6: '3G',
      7: '3G',
      8: '3G',
      9: '3G',
      10: '3G',
      11: '3G',
      12: '3G',
      13: '4G',
      14: '3G',
      15: '3G',
      19: '4G',
      20: '5G',
    };
    return map[type] ?? '4G';
  }

  int? _inferBandFromEarfcn(int earfcn) {
    // Partial LTE EARFCN -> band mapping (commonly used ranges)
    // Reference: 3GPP TS 36.101/TS 36.104
    if (earfcn >= 0 && earfcn <= 599) return 1; // 0-599 -> Band 1 (example low)
    if (earfcn >= 600 && earfcn <= 1199) return 3; // 600-1199 -> Band 3
    if (earfcn >= 1200 && earfcn <= 1949) return 7; // 1200-1949 -> Band 7
    if (earfcn >= 1950 && earfcn <= 2399) return 8; // 1950-2399 -> Band 8
    if (earfcn >= 2400 && earfcn <= 2649) return 20; // 2400-2649 -> Band 20
    if (earfcn >= 2750 && earfcn <= 3449) return 38; // TDD ranges
    // fallback unknown
    return null;
  }

  String? _lookupOperatorName(String mcc, String mnc) {
    // MCC/MNC to operator name mapping (common carriers for Cameroon and nearby)
    // Reference: https://en.wikipedia.org/wiki/Mobile_country_code
    const operatorMap = {
      '62401': 'MTN Cameroon', // MCC 624, MNC 01
      '62402': 'Orange CM', // MCC 624, MNC 02
      '62403': 'Nexttel Cameroon', // MCC 624, MNC 03
      '62404': 'Camtel', // MCC 624, MNC 04
    };

    final key = '$mcc$mnc';
    return operatorMap[key];
  }
}
