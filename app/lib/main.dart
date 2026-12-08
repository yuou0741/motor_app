import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/fuel_models.dart';
import 'pages/home_page.dart';
import 'pages/setting_page.dart';
import 'pages/fuel_log_page.dart';
import 'pages/station_weather_page.dart';
import 'service/tracking_controller.dart';
import 'service/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  runApp(const MotorFuelApp());
}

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
  List<RefuelRecord> _refuelRecords = [];
  final TrackingController _tracking = TrackingController();

  @override
  void initState() {
    super.initState();
    _tracking.addListener(() {
    if (mounted) setState(() {});
    });
    _loadSavedData();
    _tracking.init(); // 不加 await，不擋畫面
  }

  @override
  void dispose() {
    _tracking.dispose();
    super.dispose();
  }

  /// 從本機讀取上次存好的設定
  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    
    /// 讀取user設定
    final settingsStr = prefs.getString('user_settings');
    final UserSettings? loadedSettings = settingsStr != null
        ? UserSettings.fromLocalJson(
            jsonDecode(settingsStr) as Map<String, dynamic>,
          )
        : null;

    /// 讀取加油紀錄
    final recordsStr = prefs.getString('refuel_records');
    List<RefuelRecord> loadedRecords = [];
    if (recordsStr != null) {
      final List<dynamic> decoded = jsonDecode(recordsStr) as List<dynamic>;
      loadedRecords = decoded
          .map((e) => RefuelRecord.fromLocalJson(e as Map<String, dynamic>))
          .toList();
    }

    setState(() {
      if (loadedSettings != null) {
        _settings = loadedSettings;
        _currentFuelLevel = prefs.getDouble('current_fuel_level') ??
            loadedSettings.initialFuelLevel;
        _currentFuelConsumption =
            prefs.getDouble('current_fuel_consumption') ??
                loadedSettings.initialFuelConsumption;
      } else {
        _currentFuelLevel =
            prefs.getDouble('current_fuel_level') ?? _currentFuelLevel;
      }
      _lastUpdateTime = prefs.getString('last_update_time') ?? _lastUpdateTime;
      _refuelRecords = loadedRecords;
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
      _tracking.reset();
    }
 );

    // 把設定存進本機
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_settings', jsonEncode(newSettings.toLocalJson()));
    await prefs.setDouble('current_fuel_level', _currentFuelLevel);
    await prefs.setDouble('current_fuel_consumption', _currentFuelConsumption);
    await prefs.setString('last_update_time', _lastUpdateTime);
  
    await NotificationService.instance.checkLowFuelAlert(
      currentFuelLevel: _currentFuelLevel,
      fuelConsumption: _currentFuelConsumption,
      lowFuelDayThreshold: _settings.lowFuelDayThreshold,
    );
  }

  Future<void> _syncAfterRecordChange() async {
    final now = DateTime.now();
    final formattedTime =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _recalculateFuelLevel();
      _lastUpdateTime = formattedTime;
    });

    await _saveRefuelRecords();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('current_fuel_level', _currentFuelLevel);
    await prefs.setString('last_update_time', _lastUpdateTime);
    
    await NotificationService.instance.checkLowFuelAlert(
      currentFuelLevel: _currentFuelLevel,
      fuelConsumption: _currentFuelConsumption,
      lowFuelDayThreshold: _settings.lowFuelDayThreshold,
    );
  }

  /// 新增加油紀錄
  Future<void> _addRefuelRecord(RefuelRecord record) async {
    _refuelRecords.add(record);
    await _syncAfterRecordChange();
  }

  /// 編輯加油紀錄
  Future<void> _editRefuelRecord(RefuelRecord updated) async {
    final index =
        _refuelRecords.indexWhere((r) => r.recordId == updated.recordId);
    if (index != -1) {
      _refuelRecords[index] = updated;
      await _syncAfterRecordChange();
    }
  }

  /// 刪除加油紀錄
  Future<void> _deleteRefuelRecord(String recordId) async {
    _refuelRecords.removeWhere((r) => r.recordId == recordId);
    await _syncAfterRecordChange();
  }

  /// 將加油紀錄清單寫入本機
  Future<void> _saveRefuelRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded =
        jsonEncode(_refuelRecords.map((r) => r.toLocalJson()).toList());
    await prefs.setString('refuel_records', encoded);
  }

  /// 依初始油量與現有加油紀錄（由舊到新）重新計算目前油量
  void _recalculateFuelLevel() {
    double level = _settings.initialFuelLevel;

    final sorted = [..._refuelRecords]
      ..sort((a, b) => a.refuelTimestamp.compareTo(b.refuelTimestamp));

    for (final record in sorted) {
      if (record.isFullTank) {
        level = _settings.fuelTankCapacity;
      } else if (record.pricePerLiter != null && record.pricePerLiter! > 0) {
        final addedLiters = record.refuelPrice / record.pricePerLiter!;
        level = (level + addedLiters).clamp(0.0, _settings.fuelTankCapacity);
      }
    }

    _currentFuelLevel = level;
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
      FuelLogPage(
        records: _refuelRecords,
        onAdd: _addRefuelRecord,
        onEdit: _editRefuelRecord,
        onDelete: _deleteRefuelRecord,
      ),
      StationWeatherPage(
        settings: _settings,
      ),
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