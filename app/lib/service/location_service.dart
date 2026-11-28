import 'package:geolocator/geolocator.dart';
import '../models/location_point.dart';

class LocationService {
  /// 檢查並要求定位權限，成功回傳 true，失敗回傳 false
  Future<bool> requestPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// 取得目前位置一次，包成 LocationPoint 回傳
  Future<LocationPoint> getCurrentPoint() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );

    return LocationPoint(
      latitude: position.latitude,
      longitude: position.longitude,
      timestamp: DateTime.now(),
      accuracy: position.accuracy,
    );
  }

  // 持續追蹤位置，每約 3 秒送出一筆 LocationPoint
  Stream<LocationPoint> trackPoints() {
      final settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 3),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: '機車油量追蹤中',//App 縮到背景時的通知
          notificationText: '正在記錄行駛距離',
          enableWakeLock: true,
        ),
  );

    return Geolocator.getPositionStream(locationSettings: settings).map(
      (position) => LocationPoint(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: DateTime.now(),
        accuracy: position.accuracy,
      ),
    );
  }
}