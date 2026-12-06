import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_point.dart';
import 'location_service.dart';
import 'trip_tracker.dart';

class TrackingController extends ChangeNotifier {
  static const _prefsKey = 'distance_since_checkpoint_m';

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