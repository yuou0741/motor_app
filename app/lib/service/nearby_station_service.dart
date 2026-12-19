import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef _Json = Map<String, dynamic>;

/// 單筆加油站資料
class GasStation {
  final String name;
  final String brand; // 中油 / 台塑 / 其他
  final double distanceKm;
  final String address;
  final bool is24Hours;
  final bool? openNow;
  final List<String> fuelTypes;
  final double? lat;
  final double? lng;

  const GasStation({
    required this.name,
    required this.brand,
    required this.distanceKm,
    required this.address,
    required this.is24Hours,
    this.openNow,
    required this.fuelTypes,
    this.lat,
    this.lng,
  });
}

/// 透過 Google Places API (New) Nearby Search 查詢附近加油站
///
/// API Key 不寫死在程式碼裡，執行時用 --dart-define 帶入：
///   flutter run --dart-define=GOOGLE_MAPS_API_KEY=你的金鑰
/// Google Cloud 端需啟用「Places API (New)」。
class NearbyStationService {
  static const String apiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');
  static const String _endpoint =
      'https://places.googleapis.com/v1/places:searchNearby';

  // 只要求需要的欄位，Google 依欄位計費
  static const String _fieldMask = 'places.id,'
      'places.displayName,'
      'places.shortFormattedAddress,'
      'places.formattedAddress,'
      'places.location,'
      'places.regularOpeningHours,'
      'places.currentOpeningHours.openNow';

  static bool get hasApiKey => apiKey.isNotEmpty;

  /// 以 (lat, lng) 為中心，搜尋半徑 [radiusMeters] 內的加油站（依距離排序）
  /// 失敗時回傳 null，讓畫面退回離線資料
  static Future<List<GasStation>?> fetchNearby({
    required double lat,
    required double lng,
    double radiusMeters = 3000,
    int maxResults = 20,
  }) async {
    if (!hasApiKey) {
      debugPrint('未設定 GOOGLE_MAPS_API_KEY，改用離線加油站資料');
      return null;
    }

    try {
      final response = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': apiKey,
              'X-Goog-FieldMask': _fieldMask,
            },
            body: jsonEncode({
              'includedTypes': ['gas_station'],
              'maxResultCount': maxResults,
              'rankPreference': 'DISTANCE',
              'languageCode': 'zh-TW',
              'regionCode': 'TW',
              'locationRestriction': {
                'circle': {
                  'center': {'latitude': lat, 'longitude': lng},
                  'radius': radiusMeters,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        debugPrint(
            'Google Places 失敗 ${response.statusCode}: ${response.body}');
        return null;
      }

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as _Json;
      final places = decoded['places'] as List<dynamic>? ?? [];

      final stations = places
          .map((p) => _parsePlace(p as _Json, lat, lng))
          .whereType<GasStation>()
          .toList()
        ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      return stations;
    } catch (e) {
      debugPrint('Google Places 例外（改用離線資料）: $e');
      return null;
    }
  }

  static GasStation? _parsePlace(_Json p, double originLat, double originLng) {
    final loc = p['location'] as _Json?;
    final pLat = (loc?['latitude'] as num?)?.toDouble();
    final pLng = (loc?['longitude'] as num?)?.toDouble();
    if (pLat == null || pLng == null) return null;

    final name =
        (p['displayName'] as _Json?)?['text'] as String? ?? '加油站';
    final address = p['shortFormattedAddress'] as String? ??
        p['formattedAddress'] as String? ??
        '';
    final brand = _detectBrand(name);

    return GasStation(
      name: name,
      brand: brand,
      distanceKm: _haversineKm(originLat, originLng, pLat, pLng),
      address: address,
      is24Hours: _is24Hours(p['regularOpeningHours'] as _Json?),
      openNow: (p['currentOpeningHours'] as _Json?)?['openNow'] as bool?,
      // Google 沒有提供油品種類，依台灣一般加油站預設
      fuelTypes: const ['92', '95', '98'],
      lat: pLat,
      lng: pLng,
    );
  }

  /// 由站名判斷品牌（Google 沒有品牌欄位）
  static String _detectBrand(String name) {
    if (name.contains('中油') || name.contains('CPC')) return '中油';
    if (name.contains('台塑') ||
        name.contains('臺塑') ||
        name.contains('Formosa')) {
      return '台塑';
    }
    return '其他';
  }

  /// Google 表示 24 小時營業的方式：唯一一個 period，open 在 day 0 00:00 且沒有 close
  static bool _is24Hours(_Json? hours) {
    final periods = hours?['periods'] as List<dynamic>?;
    if (periods == null || periods.isEmpty) return false;
    if (periods.length == 1) {
      final period = periods.first as _Json;
      final open = period['open'] as _Json?;
      if (period['close'] == null &&
          (open?['hour'] ?? 0) == 0 &&
          (open?['minute'] ?? 0) == 0) {
        return true;
      }
    }
    return false;
  }

  static double _haversineKm(
      double lat1, double lng1, double lat2, double lng2) {
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * 6371 * math.asin(math.sqrt(h));
  }
}
