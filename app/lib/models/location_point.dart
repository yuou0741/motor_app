class LocationPoint {
  final double latitude;    // 緯度
  final double longitude;   // 經度
  final DateTime timestamp; // 取得這個座標的時間
  final double accuracy;    // 定位精度（公尺，數字越小越準）

  const LocationPoint({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.accuracy,
  });

  @override
  String toString() {
    return 'LocationPoint($latitude, $longitude, 精度 ${accuracy}m, $timestamp)';
  }
}