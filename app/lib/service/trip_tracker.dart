import '../models/location_point.dart';
import 'distance_calculator.dart';

class TripTracker {
  static const double maxAccuracyMeters = 20; // 精度超過 20 公尺的點丟掉
  static const double minMoveMeters = 3;      // 移動不到 3 公尺視為原地飄移
  static const double maxSpeedMps = 33.3;     // 速度上限，約 120 km/h（公尺/秒）
  static const int maxConsecutiveJumps = 3;   // 連續幾次跳點後，重設起點

  LocationPoint? _lastPoint; // 上一個「有被採用」的點
  double _totalMeters = 0;   // 累計行駛距離（公尺）
  int _jumpCount = 0;        // 連續跳點的次數

  double get totalMeters => _totalMeters;
  double get totalKm => _totalMeters / 1000;

  /// 收到一個新座標，回傳 true 表示有被採用
  bool addPoint(LocationPoint point) {
    // 1. 精度太差：不可信，直接丟掉
    if (point.accuracy > maxAccuracyMeters) {
      return false;
    }

    // 2. 第一個有效的點：只當作起點，不算距離
    final last = _lastPoint;
    if (last == null) {
      _lastPoint = point;
      return true;
    }

    // 3. 算距離與經過的秒數
    final d = DistanceCalculator.haversine(last, point);
    final seconds =
        point.timestamp.difference(last.timestamp).inMilliseconds / 1000;

    // 4. 異常跳點：速度不合理，不累加
    if (seconds > 0 && d / seconds > maxSpeedMps) {
      _jumpCount++;
      if (_jumpCount >= maxConsecutiveJumps) {
        // 連續好幾次都在新位置，表示不是一次性的雜訊，
        // 把新位置當作新起點（不累加距離）
        _lastPoint = point;
        _jumpCount = 0;
      }
      return false;
    }
    _jumpCount = 0;

    // 5. 移動太少：視為 GPS 飄移，不累加
    if (d < minMoveMeters) {
      return false;
    }

    _totalMeters += d;
    _lastPoint = point;
    return true;
  }

  /// 開始新的行程時，歸零
  void reset() {
    _lastPoint = null;
    _totalMeters = 0;
    _jumpCount = 0;
  }
}