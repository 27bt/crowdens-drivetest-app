# Crowdens — Crowdsensed Drive Test App
### CEF621/MCF621 – Advanced Mobile Communications | 2025–2026

A Flutter-based hybrid mobile application (Android + iOS) for crowdsensed cellular network coverage collection, real-time signal visualization, and cloud synchronization.

---

## Features

| Feature | Status |
|---------|--------|
| Collect RSRP, RSRQ, SINR, RSSI, Cell ID, PCI, Band | ✅ |
| GPS geo-tagging with accuracy, altitude, speed | ✅ |
| OpenStreetMap coverage heatmap | ✅ |
| Local SQLite offline storage | ✅ |
| Cloud sync (REST API or Firebase) | ✅ |
| Signal quality thresholds (3GPP TS 38.133) | ✅ |
| RSRP trend chart | ✅ |
| CSV export & share | ✅ |
| Android + iOS | ✅ |

---

## Project Structure

```
lib/
├── main.dart                  # App entry, theme, navigation shell
├── models/
│   └── network_measurement.dart  # Data model + quality thresholds
├── services/
│   ├── database_service.dart  # SQLite CRUD (sqflite)
│   ├── measurement_service.dart  # GPS + cellular collection (GetX)
│   └── sync_service.dart      # Cloud upload + offline queue
├── screens/
│   ├── home_screen.dart       # Main metrics dashboard
│   ├── map_screen.dart        # OpenStreetMap + coverage circles
│   ├── history_screen.dart    # Records list + analytics charts
│   └── settings_screen.dart  # Backend config, data management
└── widgets/
    ├── metric_card.dart       # RSRP/SINR/RSRQ tile
    ├── signal_bar.dart        # Gradient RSRP bar
    └── pulse_indicator.dart   # Animated recording dot
```

---

## Quick Setup

### 1. Install Flutter
```bash
flutter --version  # Ensure ≥3.10.0
```

### 2. Get dependencies
```bash
cd drivetest_app
flutter pub get
```

### 3. Configure backend

Open `lib/services/sync_service.dart` and set:
```dart
static const String apiBaseUrl = 'https://YOUR-BACKEND-URL/api/v1';
static const String apiKey    = 'YOUR_API_KEY';
```

**Firebase alternative:** Uncomment the Firestore block in `sync_service.dart`
and add `google-services.json` (Android) / `GoogleService-Info.plist` (iOS).

### 4. Run on device
```bash
# Android
flutter run -d android

# iOS
cd ios && pod install && cd ..
flutter run -d ios
```

---

## Enable Real Cellular Data (Android)

The `telephony` package reads live LTE/5G values on Android ≥ API 22.
Uncomment the Android path in `lib/services/measurement_service.dart`:

```dart
// 1. Uncomment the telephony block in _readCellularInfo()
// 2. Ensure AndroidManifest.xml has READ_PHONE_STATE permission
// 3. Runtime permission is handled by permission_handler
```

### Parameters collected per sample

| Parameter | Source | Unit |
|-----------|--------|------|
| RSRP | `LteCellInfo.lteDbm` | dBm |
| RSRQ | `LteCellInfo.lteLevel` | dB |
| SINR | `SignalStrength.lteCqi` | dB |
| RSSI | Derived | dBm |
| Cell ID | `CellIdentityLte.ci` | - |
| PCI | `CellIdentityLte.pci` | - |
| LTE Band | `CellIdentityLte.bands` | - |
| EARFCN | `CellIdentityLte.earfcn` | - |
| MCC/MNC | `CellIdentityLte.mccString` | - |
| Latitude | `Geolocator` | degrees |
| Longitude | `Geolocator` | degrees |
| Speed | `Geolocator` | m/s |

---

## Signal Quality Thresholds (3GPP TS 38.133)

| Quality | RSRP (dBm) | Color |
|---------|------------|-------|
| Excellent | ≥ -80 | 🟢 `#00E5A0` |
| Good | -80 to -90 | 🟢 `#7BE56A` |
| Fair | -90 to -100 | 🟡 `#FFC107` |
| Poor | -100 to -110 | 🟠 `#FF6B35` |
| Coverage Hole | < -110 | 🔴 `#FF4560` |

---

## Backend API Contract

The app POSTs to `{apiBaseUrl}/measurements` with:

```json
{
  "measurements": [
    {
      "id": "uuid-v4",
      "timestamp": "2025-10-15T14:23:01.123Z",
      "latitude": 4.048312,
      "longitude": 9.704351,
      "networkType": "4G",
      "operatorName": "MTN Cameroon",
      "rsrp": -97.2,
      "rsrq": -11.5,
      "sinr": 8.3,
      "rssi": -77.0,
      "cellId": "12345678",
      "mcc": "624",
      "mnc": "01",
      "pci": 142,
      "band": 3,
      "earfcn": 1300
    }
  ],
  "deviceId": "flutter_app",
  "uploadedAt": "2025-10-15T14:23:05Z"
}
```

Expected response: `HTTP 200–299`.

---

## Offline Operation

Measurements are always written to SQLite first.
When connectivity returns, `SyncService` automatically uploads all
unsynced records (batches of 50). The `isSynced` flag prevents duplicates.

```
Device                  SQLite             Cloud API
  |──[measurement]──────►|                   |
  |                      |──[sync trigger]───►|
  |                      |◄──[200 OK]─────────|
  |                      |──[mark synced]     |
```

---

## Map Layers (OpenStreetMap)

| Layer | Description | Toggle |
|-------|-------------|--------|
| Heatmap circles | Colour-coded RSRP at each sample point | ✅ |
| Drive path | Polyline joining all samples in order | ✅ |
| Markers | Dot / cross per sample | ✅ |
| Live GPS | Blue dot at current device position | Always on |

No API key required – uses the free OSM tile server.

---

## Dependencies

| Package | Purpose |
|---------|---------|
| `flutter_map` | OpenStreetMap rendering |
| `geolocator` | GPS location stream |
| `telephony` | Android cellular API |
| `sqflite` | Local SQLite database |
| `http` | REST cloud upload |
| `connectivity_plus` | Network state monitoring |
| `fl_chart` | RSRP trend charts |
| `get` | State management + DI |
| `share_plus` | CSV export |
| `flutter_animate` | UI animations |

---

## Academic Context

This app fulfils outcomes 1–4 of the CEF621/MCF621 project specification:

- **Outcome 1** – Requirements covered by SQLite schema + permission model  
- **Outcome 2** – Architecture: App → SQLite → REST/Firebase → Dashboard  
- **Outcome 3** – Implemented Android/iOS app with offline-first sync  
- **Outcome 4** – Field-deployable on real devices, validates data on backend  

The collected RSRP/SINR/GPS data can be fed into ML pipelines (e.g. kriging,
random forest) for coverage prediction and coverage-hole identification.
