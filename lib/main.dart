import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/history_screen.dart';
import 'screens/settings_screen.dart';
import 'services/measurement_service.dart';
import 'services/sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0A0E1A),
    ),
  );

  // Initialize services
  Get.put(MeasurementService());
  Get.put(SyncService());

  runApp(const DriveTestApp());
}

class DriveTestApp extends StatelessWidget {
  const DriveTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Crowdens Drive Test',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      home: const MainShell(),
    );
  }

  ThemeData _buildTheme() {
    final base = ThemeData.dark();
    return base.copyWith(
      scaffoldBackgroundColor: const Color(0xFF0A0E1A),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF00E5A0),
        secondary: Color(0xFF0084FF),
        surface: Color(0xFF131929),
        error: Color(0xFFFF4560),
      ),
      textTheme: GoogleFonts.ibmPlexMonoTextTheme(base.textTheme).copyWith(
        bodyLarge: GoogleFonts.ibmPlexMono(color: Colors.white),
        bodyMedium: GoogleFonts.ibmPlexMono(color: Colors.white70),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF0A0E1A),
        elevation: 0,
        titleTextStyle: GoogleFonts.ibmPlexMono(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF0F1525),
        selectedItemColor: Color(0xFF00E5A0),
        unselectedItemColor: Colors.white38,
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    MapScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: _buildNavBar(),
    );
  }

  Widget _buildNavBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F1525),
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.06), width: 1),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.transparent,
        elevation: 0,
        selectedLabelStyle:
            GoogleFonts.ibmPlexMono(fontSize: 10, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.ibmPlexMono(fontSize: 10),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.sensors, size: 22), label: 'COLLECT'),
          BottomNavigationBarItem(
              icon: Icon(Icons.map_outlined, size: 22), label: 'MAP'),
          BottomNavigationBarItem(
              icon: Icon(Icons.history, size: 22), label: 'HISTORY'),
          BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined, size: 22), label: 'SETTINGS'),
        ],
      ),
    );
  }
}
