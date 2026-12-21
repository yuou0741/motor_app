import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_point.dart';
import 'location_service.dart';
import 'om2m_calculate_fuel.dart';
import 'trip_tracker.dart';

class TrackingController extends ChangeNotifier {
  static const _prefsKey = 'distance_since_checkpoint_m';
  static const _uploadInterval = Duration(seconds: 10); // 有移動時，每 10 秒上傳一次 GPS

  // GPS 上傳 OM2M 用
  DateTime? _lastUploadAt;   // 上次嘗試上傳的時間
  double _uploadedMeters = 0; // 已成功上傳到 OM2M 的累計距離
  bool _uploading = false;    // 避免同一段距離同時送兩次
  int _resetGeneration = 0;   // reset() 後作廢進行中的上傳結果

  final LocationService _service = LocationService();
  final TripTracker _tracker = TripTracker();
  StreamSubscription<LocationPoint>? _sub;

  double _offsetMeters = 0;     // 上次關閉 App 前已累計的距離
  double _lastSavedMeters = 0;
  bool _isTracking = false;
  LocationPoint? _lastPoint;

  bool get isTracking => _isTracking;
  LocationPoint? get lastPoint => _lastPoint; // 之後傳 OM2M 要用
  double get totalMeters => _offsetMeters + _tracker.totalMeters;
  double get totalKm => totalMeters / 1000;

  /// 讀回上次累計的距離，然後開始追蹤
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _offsetMeters = prefs.getDouble(_prefsKey) ?? 0;
    _lastSavedMeters = _offsetMeters;
    _uploadedMeters = _offsetMeters; // 上次 App 關閉前的距離不重送
    notifyListeners();
    await start();
  }

  Future<bool> start() async {
    if (_isTracking) return true;
    final ok = await _service.requestPermission();
    if (!ok) {
      debugPrint('沒有定位權限');
      return false;
    }
    _sub = _service.trackPoints().listen(
      (point) {
        _lastPoint = point;
        final used = _tracker.addPoint(point);
        
        //確認是否採用
        //debugPrint('${DateTime.now().toIso8601String().substring(11, 19)}｜${used ? "採用" : "略過"}｜精度 ${point.accuracy.toStringAsFixed(0)} m｜累計 ${totalMeters.toStringAsFixed(1)} m');
        
        if (used) {
          notifyListeners();
          _saveIfNeeded();
          _uploadGpsIfDue(point);
        }
      },
      onError: (e) => debugPrint('定位錯誤: $e'),
    );
    _isTracking = true;
    return true;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _isTracking = false;
  }

  /// 每多 50 公尺才存一次，避免一直寫入
  Future<void> _saveIfNeeded() async {
    if ((totalMeters - _lastSavedMeters).abs() < 50) return;
    _lastSavedMeters = totalMeters;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefsKey, totalMeters);
  }

  /// 有移動且距上次上傳滿 10 秒，就把座標與這段距離上傳到 OM2M (MotorApp/gps)
  /// 上傳失敗時距離不會丟，會併入下一次一起送
  Future<void> _uploadGpsIfDue(LocationPoint point) async {
    if (_uploading) return;

    final now = DateTime.now();
    final last = _lastUploadAt;
    if (last != null && now.difference(last) < _uploadInterval) return;

    final snapshotMeters = totalMeters;
    final pendingMeters = snapshotMeters - _uploadedMeters;
    if (pendingMeters <= 0) return; // 沒有移動，不上傳

    _uploading = true;
    _lastUploadAt = now; // 失敗也算一次，避免每 3 秒狂打 OM2M
    final generation = _resetGeneration;

    try {
      final ok = await Om2mCalculateFuel.postGps(
        latitude: point.latitude,
        longitude: point.longitude,
        timestamp: point.timestamp,
        recordDistance: pendingMeters / 1000, // km
      );
      // 上傳期間若被 reset()，這次結果作廢
      if (ok && generation == _resetGeneration) {
        _uploadedMeters = snapshotMeters;
      }
    } finally {
      _uploading = false;
    }
  }

  /// 估計油量 = 起點油量 − 行駛公里 ÷ 平均油耗
  double estimateFuel({
    required double startLevel,
    required double consumption,
    required double tankCapacity,
  }) {
    if (consumption <= 0) return startLevel;
    return (startLevel - totalKm / consumption)
        .clamp(0.0, tankCapacity)
        .toDouble();
  }

  /// 設定或加油之後，距離從 0 重新累計
  Future<void> reset() async {
    _offsetMeters = 0;
    _lastSavedMeters = 0;
    _uploadedMeters = 0;
    _resetGeneration++;
    _tracker.reset();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefsKey, 0);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}