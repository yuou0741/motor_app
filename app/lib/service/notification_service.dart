import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String enabledPrefsKey = 'notification_enabled';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// App 啟動時呼叫一次，完成初始化並向手機請求通知權限
  Future<void> init() async {
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );

    // 新版改為具名參數 settings:
    await _plugin.initialize(settings: initSettings);

    // Android 13+ 主動跳出「是否允許通知」視窗
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    _initialized = true;
  }

  /// 檢查使用者在設定頁是否有開啟通知
  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(enabledPrefsKey) ?? true;
  }

  /// 顯示來自 OM2M / Node-RED 的最新通知（ createdAt 避免重複跳出）
  Future<void> showFromOm2m(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final createdAt = data['createdAt'] as String? ?? '';
    final lastShown = prefs.getString('last_notify_at') ?? '';

    // 如果沒有時間戳記，或這則已經跳過了，就不重複顯示
    if (createdAt.isEmpty || createdAt == lastShown) return;

    await showNotification(
      id: (data['id'] as num?)?.toInt() ?? 1,
      title: data['title'] as String? ?? '提醒',
      body: data['body'] as String? ?? '',
    );

    await prefs.setString('last_notify_at', createdAt);
  }

  /// 發送通知底層方法
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    bool ignoreSwitch = false,
  }) async {
    if (!ignoreSwitch && !(await isEnabled())) return;

    const androidDetails = AndroidNotificationDetails(
      'motor_fuel_alerts',
      '喔兜邁加油提醒',
      channelDescription: '低油量與降雨提前加油提醒',
      importance: Importance.high,
      priority: Priority.high,
    );

    const darwinDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    // 新版改為具名參數 id / title / body / notificationDetails
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

/*
  /// 檢查低油量提醒（id 固定為 1，避免重複洗版）
  Future<void> checkLowFuelAlert({
    required double currentFuelLevel,
    required double fuelConsumption,
    required int lowFuelDayThreshold,
    double dailyKm = 15.0, // 預設每日通勤公里數，之後串接 OM2M 時可改為後端算出的 remainingDays
  }) async {
    final double remainingKm = currentFuelLevel * fuelConsumption;
    final double estimatedDays = dailyKm > 0 ? (remainingKm / dailyKm) : 0;

    if (estimatedDays > 0 && estimatedDays <= lowFuelDayThreshold) {
      await showNotification(
        id: 1,
        title: '⛽ 喔兜邁低油量提醒',
        body:
            '預估油量僅剩約 ${estimatedDays.toStringAsFixed(1)} 天（約 ${remainingKm.toStringAsFixed(0)} km），記得找時間加油！',
      );
    }
  }

  /// 檢查雨天提前加油提醒（id 固定為 2）
  Future<void> checkRainAlert({
    required int rainProbability,
    required int rainProbThreshold,
  }) async {
    if (rainProbability >= rainProbThreshold) {
      await showNotification(
        id: 2,
        title: '🌧️ 雨天提前加油提醒',
        body:
            '目前降雨機率達 $rainProbability%（已達設定門檻 $rainProbThreshold%），建議趁雨勢不大時先去加油。',
      );
    }
  }*/
}