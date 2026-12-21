import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/fuel_models.dart';

typedef JsonMap = Map<String, dynamic>;
typedef FuelPriceMap = Map<String, double>;

/// 對應 OM2M MotorApp/MotorStatus 的最新計算結果
class MotorStatus {
  final double currentFuelLevel;       // 目前油量 (L)
  final double remainingRange;         // 還能騎多少公里 (km)
  final double remainingDays;          // 還能騎多少天 (天)
  final double currentFuelConsumption; // 目前用於計算的油耗 (km/L)
  final String updatedAt;

  const MotorStatus({
    required this.currentFuelLevel,
    required this.remainingRange,
    required this.remainingDays,
    required this.currentFuelConsumption,
    required this.updatedAt,
  });

  factory MotorStatus.fromJson(JsonMap json) => MotorStatus(
        currentFuelLevel: (json['currentFuelLevel'] as num?)?.toDouble() ?? 0.0,
        remainingRange: (json['remainingRange'] as num?)?.toDouble() ?? 0.0,
        remainingDays: (json['remainingDays'] as num?)?.toDouble() ?? 0.0,
        currentFuelConsumption:
            (json['currentFuelConsumption'] as num?)?.toDouble() ?? 0.0,
        updatedAt: json['updatedAt'] as String? ?? '',
      );
}

class Om2mCalculateFuel {
  // 等組員給伺服器資訊後，只需修改這兩行常數
  // 10.0.2.2 = Android 模擬器連到電腦本機；實機請改成電腦的區網 IP
  //static const String baseUrl = 'http://10.0.2.2:8080/~/in-cse/in-name/MotorApp';
  static const String baseUrl = 'https://dirt-camcorder-maintains-examinations.trycloudflare.com/~/in-cse/in-name/MotorApp';
  //static const String baseUrl = 'http://192.168.137.211:8080/~/in-cse/in-name/MotorApp';
  static const String origin = 'admin:admin';

  static Map<String, String> _headers({bool isPost = false}) => {
        'X-M2M-Origin': origin,
        'X-M2M-RI': DateTime.now().millisecondsSinceEpoch.toString(),
        'Accept': 'application/json',
        'Content-Type': isPost ? 'application/json;ty=4' : 'application/json',
      };

  /// 共用 POST 函式：把 JSON 物件包進 OM2M 規定的 m2m:cin 格式上傳
  static Future<bool> _postContent(
    String containerName,
    JsonMap payload,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/$containerName');
      final body = jsonEncode({
        'm2m:cin': {
          'cnf': 'application/json',
          'con': jsonEncode(payload),
        }
      });

      final response = await http
          .post(uri, headers: _headers(isPost: true), body: body)
          .timeout(const Duration(seconds: 5));

      final ok = response.statusCode == 201 || response.statusCode == 200;
      debugPrint('OM2M POST ($containerName) 狀態碼: ${response.statusCode}');
      return ok;
    } catch (e) {
      debugPrint('OM2M POST ($containerName) 失敗（已切換為離線模式）: $e');
      return false;
    }
  }

  /// 共用 GET 函式：抓取指定容器的最新一筆 (/la) 並解析 con
  static Future<JsonMap?> _getLatestContent(
    String containerName,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/$containerName/la');
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body) as JsonMap;
      final cin = decoded['m2m:cin'] as JsonMap?;
      final con = cin?['con'];

      if (con is String) {
        return jsonDecode(con) as JsonMap;
      } else if (con is JsonMap) {
        return con;
      }
      return null;
    } catch (e) {
      debugPrint('OM2M GET ($containerName/la) 失敗: $e');
      return null;
    }
  }

  /// 上傳初始設定到 MotorApp/UserInit
  static Future<bool> postUserInit(UserSettings settings) {
    return _postContent('UserInit', settings.toJson());
  }

  /// 上傳加油紀錄到 MotorApp/RefuelRecords
  static Future<bool> postRefuelRecord(RefuelRecord record) {
    return _postContent('RefuelRecords', record.toJson());
  }

  /// 上傳目前座標到 MotorApp/gps
  /// 格式對應 Node-RED「getGPS」節點：{ latitude, longitude, gpsTimestamp, recordDistance? }
  static Future<bool> postGps({
    required double latitude,
    required double longitude,
    DateTime? timestamp,
    double? recordDistance,
  }) {
    return _postContent('gps', {
      'latitude': latitude,
      'longitude': longitude,
      'gpsTimestamp': (timestamp ?? DateTime.now()).toIso8601String(),
      'recordDistance': ?recordDistance,
    });
  }

  /// 抓取最新車輛油量狀態 (MotorApp/MotorStatus/la)
  static Future<MotorStatus?> fetchLatestStatus() async {
    final data = await _getLatestContent('MotorStatus');
    if (data == null) return null;
    return MotorStatus.fromJson(data);
  }

  /// 抓取每週油價 (MotorApp/WeeklyFuelPrices/la)
  static Future<FuelPriceMap?> fetchWeeklyFuelPrices() async {
    final data = await _getLatestContent('WeeklyFuelPrices');
    final prices = data?['weeklyFuelPrices'] as JsonMap?;
    if (prices == null) return null;

    return {
      '92': (prices['92'] as num?)?.toDouble() ?? 29.0,
      '95': (prices['95'] as num?)?.toDouble() ?? 30.5,
      '98': (prices['98'] as num?)?.toDouble() ?? 32.5,
    };
  }

  /// 抓取最新通知 (MotorApp/notify/la)
  static Future<JsonMap?> fetchLatestNotify() async {
    return await _getLatestContent('notify');
  }
}