import 'dart:convert';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/fuel_models.dart';
import 'pages/home_page.dart';
import 'pages/setting_page.dart';
import 'pages/fuel_log_page.dart';
import 'pages/station_weather_page.dart';
import 'service/tracking_controller.dart';
import 'service/notification_service.dart';
import 'service/om2m_calculate_fuel.dart';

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
  double? _remainingDays; // 來自 OM2M MotorStatus 的預估可騎天數
  String _lastUpdateTime = '2026-11-29 00:20';
  List<RefuelRecord> _refuelRecords = [];

  // 本週油價（預設值，連線成功後會被 OM2M 最新牌價覆蓋）
  Map<String, double> _weeklyFuelPrices = {
    '92': 29.0,
    '95': 30.5,
    '98': 32.5,
  };

  final TrackingController _tracking = TrackingController();
  Timer? _notifyTimer;

  @override
  void initState() {
    super.initState();
    _tracking.addListener(() {
      if (mounted) setState(() {});
    });
    _initData();
    _tracking.init(); // 不加 await，不擋畫面

    _notifyTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkOm2mNotify();
    });
  }

  Future<void> _initData() async {
    await _loadSavedData();
    await _syncFromOm2m(); // 讀取完本機後，背景向 OM2M 同步最新狀態與油價
  }

  @override
  void dispose() {
    _notifyTimer?.cancel();
    _tracking.dispose();
    super.dispose();
  }

  /// 從本機讀取上次存好的設定
  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();

    final settingsStr = prefs.getString('user_settings');
    final UserSettings? loadedSettings = settingsStr != null
        ? UserSettings.fromLocalJson(
            jsonDecode(settingsStr) as Map<String, dynamic>,
          )
        : null;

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
      final savedDays = prefs.getDouble('remaining_days');
      if (savedDays != null && savedDays > 0) {
        _remainingDays = savedDays;
      }
      _lastUpdateTime = prefs.getString('last_update_time') ?? _lastUpdateTime;
      _refuelRecords = loadedRecords;
    });
  }

  /// 從 OM2M 抓取最新油價與車輛狀態（若連不上則自動維持本機數值）
  Future<void> _syncFromOm2m() async {
    final prices = await Om2mCalculateFuel.fetchWeeklyFuelPrices();
    final status = await Om2mCalculateFuel.fetchLatestStatus();

    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();

    if (prices != null) {
      setState(() {
        _weeklyFuelPrices = prices;
      });
    }

    if (status != null && status.currentFuelLevel > 0) {
      setState(() {
        _currentFuelLevel = status.currentFuelLevel;
        if (status.currentFuelConsumption > 0) {
          _currentFuelConsumption = status.currentFuelConsumption;
        }
        if (status.remainingDays > 0) {
          _remainingDays = status.remainingDays;
        }
        if (status.updatedAt.isNotEmpty) {
          _lastUpdateTime = status.updatedAt;
        }
      });

      await prefs.setDouble('current_fuel_level', _currentFuelLevel);
      await prefs.setDouble('current_fuel_consumption', _currentFuelConsumption);
      if (_remainingDays != null) {
        await prefs.setDouble('remaining_days', _remainingDays!);
      }

      //await _triggerLowFuelCheck();
      await _checkOm2mNotify();
    }
  }

  //打開 App 或手動下拉整理也重整
  Future<void> _checkOm2mNotify() async {
    final notify = await Om2mCalculateFuel.fetchLatestNotify();
    if (notify != null) {
      await NotificationService.instance.showFromOm2m(notify);
    }
  }

  /*
  /// 依目前油量與天數檢查是否發送低油量通知
  Future<void> _triggerLowFuelCheck() async {
    final double remainingKm = _currentFuelLevel * _currentFuelConsumption;
    final double effectiveDailyKm =
        (_remainingDays != null && _remainingDays! > 0)
            ? (remainingKm / _remainingDays!)
            : 15.0;

    await NotificationService.instance.checkLowFuelAlert(
      currentFuelLevel: _currentFuelLevel,
      fuelConsumption: _currentFuelConsumption,
      lowFuelDayThreshold: _settings.lowFuelDayThreshold,
      dailyKm: effectiveDailyKm,
    );
  }*/

  /// 更新設定並寫入本機 + 上傳 OM2M
  Future<void> _updateSettings(UserSettings newSettings) async {
    final now = DateTime.now();
    final formattedTime =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _settings = newSettings;
      _currentFuelLevel = newSettings.initialFuelLevel;
      _currentFuelConsumption = newSettings.initialFuelConsumption;
      _remainingDays = null;
      _lastUpdateTime = formattedTime;
      _tracking.reset();
    });

    // 把設定存進本機
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_settings', jsonEncode(newSettings.toLocalJson()));
    await prefs.setDouble('current_fuel_level', _currentFuelLevel);
    await prefs.setDouble('current_fuel_consumption', _currentFuelConsumption);
    await prefs.setString('last_update_time', _lastUpdateTime);
    await prefs.remove('remaining_days');

    // 上傳初始設定到 OM2M (MotorApp/UserInit)
    final uploaded = await Om2mCalculateFuel.postUserInit(newSettings);
    if (uploaded) {
      await Future.delayed(const Duration(milliseconds: 800));
      await _syncFromOm2m();
    } else {
      //await _triggerLowFuelCheck();
    }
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

    //await _triggerLowFuelCheck();
  }

  /// 新增加油紀錄（本機儲存 + 上傳 OM2M）
  Future<void> _addRefuelRecord(RefuelRecord record) async {
    _refuelRecords.add(record);
    await _syncAfterRecordChange();

    final uploaded = await Om2mCalculateFuel.postRefuelRecord(record);
    if (uploaded) {
      await Future.delayed(const Duration(milliseconds: 800));
      await _syncFromOm2m();
    }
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
        remainingDays: _remainingDays,
        lastUpdateTime: _lastUpdateTime,
        onRefresh: _syncFromOm2m,
      ),
      FuelLogPage(
        records: _refuelRecords,
        fuelPrices: _weeklyFuelPrices,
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