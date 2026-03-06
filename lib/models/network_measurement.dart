import 'dart:convert';

enum SignalQuality { excellent, good, fair, poor, coverageHole }

class NetworkMeasurement {
  final String id;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? speed;
  final double? accuracy;

  // Cellular metrics
  final String networkType; // 2G, 3G, 4G, 5G
  final String? operatorName;
  final String? cellId;
  final String? mcc;
  final String? mnc;
  final String? lac;
  final int? pci; // Physical Cell ID

  final double? rsrp; // dBm  (4G/5G)
  final double? rsrq; // dB   (4G/5G)
  final double? sinr; // dB   (4G/5G)
  final double? rssi; // dBm  (all)
  final double? cqi; // Channel Quality Indicator
  final int? band; // LTE Band number
  final int? earfcn; // E-ARFCN
  final int? battery; // device battery percentage (0-100)
  // Device identification
  final String? deviceManufacturer;
  final String? deviceModel;
  final String? deviceId; // platform-specific id (AndroidId when available)

  // Cumulative distance covered in kilometers since session start
  final double? cumulativeKm;

  // Upload status
  bool isSynced;

  NetworkMeasurement({
    required this.id,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.speed,
    this.accuracy,
    required this.networkType,
    this.operatorName,
    this.cellId,
    this.mcc,
    this.mnc,
    this.lac,
    this.pci,
    this.rsrp,
    this.rsrq,
    this.sinr,
    this.rssi,
    this.cqi,
    this.band,
    this.earfcn,
    this.battery,
    this.deviceManufacturer,
    this.deviceModel,
    this.deviceId,
    this.cumulativeKm,
    this.isSynced = false,
  });

  SignalQuality get quality {
    if (rsrp == null) return SignalQuality.poor;
    if (rsrp! >= -80) return SignalQuality.excellent;
    if (rsrp! >= -90) return SignalQuality.good;
    if (rsrp! >= -100) return SignalQuality.fair;
    if (rsrp! >= -110) return SignalQuality.poor;
    return SignalQuality.coverageHole;
  }

  String get qualityLabel {
    switch (quality) {
      case SignalQuality.excellent:
        return 'EXCELLENT';
      case SignalQuality.good:
        return 'GOOD';
      case SignalQuality.fair:
        return 'FAIR';
      case SignalQuality.poor:
        return 'POOR';
      case SignalQuality.coverageHole:
        return 'COVERAGE HOLE';
    }
  }

  /// Color-coded by RSRP thresholds (3GPP TS 38.133)
  static const Map<SignalQuality, int> qualityColors = {
    SignalQuality.excellent: 0xFF00E5A0,
    SignalQuality.good: 0xFF7BE56A,
    SignalQuality.fair: 0xFFFFC107,
    SignalQuality.poor: 0xFFFF6B35,
    SignalQuality.coverageHole: 0xFFFF4560,
  };

  int get qualityColor => qualityColors[quality] ?? 0xFFFF4560;

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'altitude': altitude,
        'speed': speed,
        'accuracy': accuracy,
        'networkType': networkType,
        'operatorName': operatorName,
        'cellId': cellId,
        'mcc': mcc,
        'mnc': mnc,
        'lac': lac,
        'pci': pci,
        'rsrp': rsrp,
        'rsrq': rsrq,
        'sinr': sinr,
        'rssi': rssi,
        'cqi': cqi,
        'band': band,
        'earfcn': earfcn,
        'battery': battery,
        'deviceManufacturer': deviceManufacturer,
        'deviceModel': deviceModel,
        'deviceId': deviceId,
        'cumulativeKm': cumulativeKm,
        'isSynced': isSynced ? 1 : 0,
      };

  factory NetworkMeasurement.fromMap(Map<String, dynamic> map) {
    return NetworkMeasurement(
      id: map['id'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      altitude: (map['altitude'] as num?)?.toDouble(),
      speed: (map['speed'] as num?)?.toDouble(),
      accuracy: (map['accuracy'] as num?)?.toDouble(),
      networkType: map['networkType'] as String? ?? 'UNKNOWN',
      operatorName: map['operatorName'] as String?,
      cellId: map['cellId'] as String?,
      mcc: map['mcc'] as String?,
      mnc: map['mnc'] as String?,
      lac: map['lac'] as String?,
      pci: map['pci'] as int?,
      rsrp: (map['rsrp'] as num?)?.toDouble(),
      rsrq: (map['rsrq'] as num?)?.toDouble(),
      sinr: (map['sinr'] as num?)?.toDouble(),
      rssi: (map['rssi'] as num?)?.toDouble(),
      cqi: (map['cqi'] as num?)?.toDouble(),
      band: map['band'] as int?,
      earfcn: map['earfcn'] as int?,
      battery: map['battery'] as int?,
      deviceManufacturer: map['deviceManufacturer'] as String?,
      deviceModel: map['deviceModel'] as String?,
      deviceId: map['deviceId'] as String?,
      cumulativeKm: (map['cumulativeKm'] as num?)?.toDouble(),
      isSynced: (map['isSynced'] as int?) == 1,
    );
  }

  /// For cloud upload (Firestore / REST)
  Map<String, dynamic> toCloudMap() => {
        ...toMap(),
        'isSynced': true,
        'timestamp': timestamp.toIso8601String(),
        'devicePlatform': 'mobile',
      };

  String toJson() => jsonEncode(toMap());

  @override
  String toString() =>
      'NetworkMeasurement(id=$id, lat=$latitude, lon=$longitude, '
      'net=$networkType, rsrp=$rsrp, sinr=$sinr, quality=$qualityLabel)';
}
