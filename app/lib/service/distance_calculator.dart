import 'dart:math';
import '../models/location_point.dart';

class DistanceCalculator {
  static const double _earthRadiusMeters = 6371000; // 地球半徑（公尺）

  /// 計算兩個定位點之間的距離，單位：公尺
  static double haversine(LocationPoint a, LocationPoint b) {
    final dLat = _toRadians(b.latitude - a.latitude);
    final dLon = _toRadians(b.longitude - a.longitude);
    final lat1 = _toRadians(a.latitude);
    final lat2 = _toRadians(b.latitude);

    final sinLat = sin(dLat / 2);
    final sinLon = sin(dLon / 2);
    final h = sinLat * sinLat + cos(lat1) * cos(lat2) * sinLon * sinLon;

    return 2 * _earthRadiusMeters * asin(sqrt(h));
  }

  /// 角度轉弧度（三角函式需要弧度）
  static double _toRadians(double degrees) => degrees * pi / 180;
}