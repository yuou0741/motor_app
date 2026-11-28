import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/fuel_models.dart';
import 'pages/home_page.dart';
import 'pages/setting_page.dart';
import 'service/location_service.dart';
import 'service/trip_tracker.dart';

// void main() {
//   runApp(const MotorFuelApp());
// }

class MotorFuelApp extends StatelessWidget {
  const MotorFuelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '喔兜邁',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFBBCFDD),
          surface: const Color(0xFFBBDDD5),
        ),
        scaffoldBackgroundColor: const Color(0xFFBBDDD5),
      ),
      home: const MainNavigationPage(),
    );
  }
}

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int _selectedIndex = 0;

  // 預設值（還沒存過檔時顯示）
  UserSettings _settings = const UserSettings(
    userId: 'user_001',
    scooterModel: '自訂車型',
    fuelTankCapacity: 5.5,
    initialFuelConsumption: 45.0,
    initialFuelLevel: 3.2,
    lowFuelDayThreshold: 3,
    rainProbThreshold: 50,
  );

  double _currentFuelLevel = 3.2;
  double _currentFuelConsumption = 45.0;
  String _lastUpdateTime = '2026-11-29 00:20';

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  /// 從本機讀取上次存好的設定
  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    final settingsStr = prefs.getString('user_settings');
    if (settingsStr == null) return;

    final loaded = UserSettings.fromLocalJson(
      jsonDecode(settingsStr) as Map<String, dynamic>,
    );

    setState(() {
      _settings = loaded;
      _currentFuelLevel =
          prefs.getDouble('current_fuel_level') ?? loaded.initialFuelLevel;
      _currentFuelConsumption = prefs.getDouble('current_fuel_consumption') ??
          loaded.initialFuelConsumption;
      _lastUpdateTime = prefs.getString('last_update_time') ?? _lastUpdateTime;
    });
  }

  /// 更新設定並寫入本機
  Future<void> _updateSettings(UserSettings newSettings) async {
    final now = DateTime.now();
    final formattedTime =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _settings = newSettings;
      _currentFuelLevel = newSettings.initialFuelLevel;
      _currentFuelConsumption = newSettings.initialFuelConsumption;
      _lastUpdateTime = formattedTime;
    });

    // 把資料存進本機
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_settings', jsonEncode(newSettings.toLocalJson()));
    await prefs.setDouble('current_fuel_level', _currentFuelLevel);
    await prefs.setDouble('current_fuel_consumption', _currentFuelConsumption);
    await prefs.setString('last_update_time', _lastUpdateTime);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomePage(
        settings: _settings,
        currentFuelLevel: _currentFuelLevel,
        currentFuelConsumption: _currentFuelConsumption,
        lastUpdateTime: _lastUpdateTime,
      ),
      const PlaceholderPage(title: '紀錄加油', icon: Icons.local_gas_station),
      const PlaceholderPage(title: '加油站與天氣', icon: Icons.cloud_outlined),
      SettingPage(
        currentSettings: _settings,
        onSave: _updateSettings,
      ),
    ];

    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '首頁',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_gas_station_outlined),
            selectedIcon: Icon(Icons.local_gas_station),
            label: '加油紀錄',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: '站點天氣',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '設定',
          ),
        ],
      ),
    );
  }
}

/// 還沒完成的兩個分頁暫時用的佔位畫面
class PlaceholderPage extends StatelessWidget {
  final String title;
  final IconData icon;

  const PlaceholderPage({
    super.key,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), centerTitle: true),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text('$title 頁面（開發中）', style: const TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }
}