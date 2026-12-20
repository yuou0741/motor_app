import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/fuel_models.dart';
import '../models/location_point.dart';
import '../service/location_service.dart';
import '../service/nearby_station_service.dart';
import '../service/notification_service.dart';
import '../service/om2m_calculate_fuel.dart';

/// 單筆時段預報（支援組員 Node-RED 的 next36h 格式）
class HourlyWeather {
  final String timeLabel;
  final String condition; // 'sunny', 'cloudy', 'rain', 'heavy_rain'
  final int? temperature; // 組員的氣象 API 僅抓降雨機率，故溫度改為選填
  final int rainProbability;

  const HourlyWeather({
    required this.timeLabel,
    required this.condition,
    this.temperature,
    required this.rainProbability,
  });

  /// 依天氣關鍵字自動對應圖示
  IconData get icon {
    if (condition.contains('heavy') ||
        condition.contains('雷') ||
        condition.contains('大雨')) {
      return Icons.cloudy_snowing;
    }
    if (condition.contains('rain') || condition.contains('雨')) {
      return Icons.grain;
    }
    if (condition.contains('sun') || condition.contains('晴')) {
      return Icons.wb_sunny_outlined;
    }
    return Icons.wb_cloudy_outlined;
  }

  /// 解析組員 Node-RED next36h 陣列中的單筆時段：{ start, end, pop }
  factory HourlyWeather.fromCwaSlot(JsonMap json) {
    final String startStr = json['start'] as String? ?? '';
    final int pop = (json['pop'] as num?)?.toInt() ?? 0;

    // 從 ISO 時間字串取出「HH:mm」（例如 "2026-12-13T18:00:00+08:00" -> "18:00"）
    String label = startStr;
    final dt = DateTime.tryParse(startStr);
    if (dt != null) {
      final local = dt.toLocal();
      label =
          '${local.month}/${local.day} ${local.hour.toString().padLeft(2, '0')}:00';
    } else if (startStr.length >= 16) {
      label = startStr.substring(11, 16);
    }

    // 依降雨機率自動推斷圖示狀態
    String inferredCondition = 'sunny';
    if (pop >= 70) {
      inferredCondition = 'heavy_rain';
    } else if (pop >= 40) {
      inferredCondition = 'rain';
    } else if (pop >= 20) {
      inferredCondition = 'cloudy';
    }

    return HourlyWeather(
      timeLabel: label,
      condition: inferredCondition,
      temperature: null,
      rainProbability: pop,
    );
  }
}

/// 整包天氣資料（對應 OM2M MotorApp/weather/la）
class WeatherData {
  final String locationName;
  final int? currentTemp;
  final int currentRainProb;
  final int? todayMaxRainProb;
  final String weatherDesc;
  final List<HourlyWeather> forecasts;

  const WeatherData({
    required this.locationName,
    this.currentTemp,
    required this.currentRainProb,
    this.todayMaxRainProb,
    required this.weatherDesc,
    required this.forecasts,
  });

  /// 解析組員 Node-RED POST 到 MotorApp/weather 的 JSON
  factory WeatherData.fromOm2mJson(JsonMap json) {
    final today = json['today'] as JsonMap? ?? {};
    final int currentPop = (today['currentPop'] as num?)?.toInt() ??
        (today['maxPop'] as num?)?.toInt() ??
        0;
    final int? maxPop = (today['maxPop'] as num?)?.toInt();

    final rawSlots = json['next36h'] as List<dynamic>? ?? [];
    final parsedForecasts = rawSlots
        .take(4) // 畫面上最多顯示未來 4 個時段，版面最整齊
        .map((e) => HourlyWeather.fromCwaSlot(e as JsonMap))
        .toList();

    String desc = '晴時多雲';
    if (currentPop >= 70) {
      desc = '高機率降雨';
    } else if (currentPop >= 40) {
      desc = '短暫陣雨機率高';
    } else if (currentPop >= 20) {
      desc = '多雲局部短暫雨';
    }

    return WeatherData(
      locationName: json['county'] as String? ?? '目前位置',
      currentTemp: null,
      currentRainProb: currentPop,
      todayMaxRainProb: maxPop,
      weatherDesc: desc,
      forecasts: parsedForecasts,
    );
  }
}

class StationWeatherPage extends StatefulWidget {
  final UserSettings settings;

  const StationWeatherPage({
    super.key,
    required this.settings,
  });

  @override
  State<StationWeatherPage> createState() => _StationWeatherPageState();
}

class _StationWeatherPageState extends State<StationWeatherPage> {
  String _selectedFilter = '全部'; // 全部 / 24H / 中油 / 台塑
  bool _isLoading = false;
  String? _errorMessage;

  WeatherData? _weather;
  List<GasStation> _stations = [];
  bool _stationsAreLive = false; // true = 來自 Google Places，false = 離線預覽

  final LocationService _locationService = LocationService();

  /// 取得目前位置（沒有權限或定位失敗時回傳 null）
  Future<LocationPoint?> _getCurrentLocation() async {
    try {
      final granted = await _locationService.requestPermission();
      if (!granted) return null;
      return await _locationService
          .getCurrentPoint()
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('取得目前位置失敗: $e');
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  /// 從 OM2M 抓取 MotorApp/weather/la（連不上時自動退回預設模擬資料）
  Future<WeatherData?> _fetchWeatherFromOm2m() async {
    try {
      final uri = Uri.parse('${Om2mCalculateFuel.baseUrl}/weather/la');
      final response = await http.get(
        uri,
        headers: {
          'X-M2M-Origin': Om2mCalculateFuel.origin,
          'X-M2M-RI': DateTime.now().millisecondsSinceEpoch.toString(),
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body) as JsonMap;
      final cin = decoded['m2m:cin'] as JsonMap?;
      final con = cin?['con'];

      JsonMap? weatherJson;
      if (con is String) {
        weatherJson = jsonDecode(con) as JsonMap;
      } else if (con is JsonMap) {
        weatherJson = con;
      }

      if (weatherJson == null) return null;
      return WeatherData.fromOm2mJson(weatherJson);
    } catch (e) {
      debugPrint('OM2M GET (weather/la) 失敗（已切換為離線模擬資料）: $e');
      return null;
    }
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. 先取得目前位置
      final point = await _getCurrentLocation();

      // 2. 座標回傳 OM2M (MotorApp/gps)，Node-RED 會依此更新天氣縣市；
      //    同時用 Google Places 查附近加油站。兩者並行，不互相等待
      final gpsUpload = point == null
          ? Future.value(false)
          : Om2mCalculateFuel.postGps(
              latitude: point.latitude,
              longitude: point.longitude,
              timestamp: point.timestamp,
            );
      final stationsFuture = point == null
          ? Future<List<GasStation>?>.value(null)
          : NearbyStationService.fetchNearby(
              lat: point.latitude,
              lng: point.longitude,
            );

      await gpsUpload;

      // 3. 從 OM2M 抓取組員 Node-RED 整理好的真實天氣資料
      final om2mWeather = await _fetchWeatherFromOm2m();
      final liveStations = await stationsFuture;

      // 離線備援天氣資料
      const mockWeather = WeatherData(
        locationName: '基隆市中正區（離線預覽）',
        currentTemp: 22,
        currentRainProb: 60,
        todayMaxRainProb: 70,
        weatherDesc: '多雲短暫陣雨',
        forecasts: [
          HourlyWeather(
            timeLabel: '現在',
            condition: 'rain',
            temperature: 22,
            rainProbability: 60,
          ),
          HourlyWeather(
            timeLabel: '3小時後',
            condition: 'heavy_rain',
            temperature: 21,
            rainProbability: 70,
          ),
          HourlyWeather(
            timeLabel: '明早',
            condition: 'cloudy',
            temperature: 20,
            rainProbability: 30,
          ),
          HourlyWeather(
            timeLabel: '明午',
            condition: 'sunny',
            temperature: 24,
            rainProbability: 20,
          ),
        ],
      );

      // 離線備援加油站（沒有定位權限、沒有 API Key 或 Google 查詢失敗時使用）
      const mockStations = [
        GasStation(
          name: '中油 祥豐站',
          brand: '中油',
          distanceKm: 0.6,
          address: '中正區祥豐街 120 號',
          is24Hours: true,
          fuelTypes: ['92', '95', '98'],
        ),
        GasStation(
          name: '中油 中正路站',
          brand: '中油',
          distanceKm: 1.2,
          address: '中正區中正路 388 號',
          is24Hours: false,
          fuelTypes: ['92', '95'],
        ),
        GasStation(
          name: '台塑 濱海加油站',
          brand: '台塑',
          distanceKm: 1.8,
          address: '中正區北寧路 55 號',
          is24Hours: true,
          fuelTypes: ['92', '95', '98'],
        ),
        GasStation(
          name: '中油 八斗子站',
          brand: '中油',
          distanceKm: 2.5,
          address: '中正區北寧路 242 號',
          is24Hours: false,
          fuelTypes: ['92', '95', '98'],
        ),
      ];

      final finalWeather = om2mWeather ?? mockWeather;

      if (!mounted) return;
      setState(() {
        _weather = finalWeather;
        _stationsAreLive = liveStations != null;
        _stations = liveStations ?? mockStations;
        _isLoading = false;
      });

      /*// 等畫面資料都更新完，再檢查降雨機率是否超過門檻並發通知
      await NotificationService.instance.checkRainAlert(
        rainProbability: finalWeather.currentRainProb,
        rainProbThreshold: widget.settings.rainProbThreshold,
      );*/
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '無法取得資料，請檢查網路後重試';
        _isLoading = false;
      });
    }
  }

  /// 開啟 Google 地圖機車導航（有裝 App 開 App，沒裝開網頁版）
  Future<void> _navigateTo(GasStation station) async {
    // 有座標用座標；離線假資料沒座標，改用「站名 地址」搜尋
    final destination = (station.lat != null && station.lng != null)
        ? '${station.lat},${station.lng}'
        : '${station.name} ${station.address}';

    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
      'travelmode': 'two-wheeler',
    });

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('無法開啟地圖，請確認已安裝 Google 地圖或瀏覽器')),
      );
    }
  }

  List<GasStation> get _filteredStations {
    if (_selectedFilter == '24H') {
      return _stations.where((s) => s.is24Hours).toList();
    }
    if (_selectedFilter == '中油') {
      return _stations.where((s) => s.brand == '中油').toList();
    }
    if (_selectedFilter == '台塑') {
      return _stations.where((s) => s.brand == '台塑').toList();
    }
    return _stations;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('站點與天氣'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '重新整理',
            onPressed: _isLoading ? null : _fetchData,
          ),
        ],
      ),
      body: _buildBody(colorScheme),
    );
  }

  Widget _buildBody(ColorScheme colorScheme) {
    if (_isLoading && _weather == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _weather == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_outlined,
                size: 48, color: Colors.black45),
            const SizedBox(height: 12),
            Text(_errorMessage!, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _fetchData,
              child: const Text('重新嘗試'),
            ),
          ],
        ),
      );
    }

    final weather = _weather!;
    final bool isRainAlert =
        weather.currentRainProb >= widget.settings.rainProbThreshold;

    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          // 天氣概況與雨天提醒卡片
          _buildWeatherCard(weather, colorScheme, isRainAlert),
          const SizedBox(height: 20),

          // 附近加油站標題與篩選列
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '附近加油站',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              Text(
                _stationsAreLive
                    ? '共 ${_filteredStations.length} 站'
                    : '共 ${_filteredStations.length} 站（離線預覽）',
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: ['全部', '24H', '中油', '台塑'].map((label) {
              final isSelected = _selectedFilter == label;
              return ChoiceChip(
                label: Text(label),
                selected: isSelected,
                onSelected: (_) {
                  setState(() {
                    _selectedFilter = label;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          // 加油站卡片清單
          ..._filteredStations.map(
            (station) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildStationCard(context, station, colorScheme),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeatherCard(
    WeatherData weather,
    ColorScheme colorScheme,
    bool isRainAlert,
  ) {
    // 若有溫度就顯示「22°C 多雲短暫陣雨」，若來自 OM2M 僅有降雨資料則顯示「短暫陣雨機率高」
    final String mainTitle = weather.currentTemp != null
        ? '${weather.currentTemp}°C  ${weather.weatherDesc}'
        : weather.weatherDesc;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colorScheme.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 16, color: colorScheme.primary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              weather.locationName,
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.black54),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        mainTitle,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (weather.todayMaxRainProb != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '今日最高降雨機率 ${weather.todayMaxRainProb}%',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black45),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Icon(
                      Icons.water_drop_outlined,
                      color: isRainAlert
                          ? Colors.blue.shade700
                          : colorScheme.primary,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '降雨 ${weather.currentRainProb}%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isRainAlert
                            ? Colors.blue.shade700
                            : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 雨天加油提醒條（連動設定頁門檻）
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:
                    isRainAlert ? Colors.amber.shade50 : Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isRainAlert
                      ? Colors.amber.shade200
                      : Colors.green.shade200,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isRainAlert
                        ? Icons.umbrella_outlined
                        : Icons.check_circle_outline,
                    size: 18,
                    color: isRainAlert
                        ? Colors.orange.shade800
                        : Colors.green.shade700,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isRainAlert
                          ? '降雨機率已達設定門檻（${widget.settings.rainProbThreshold}%），建議趁雨勢不大時提前加油。'
                          : '目前降雨機率低於提醒門檻（${widget.settings.rainProbThreshold}%），天氣適合騎車外出。',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isRainAlert
                            ? Colors.orange.shade900
                            : Colors.green.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (weather.forecasts.isNotEmpty) ...[
              const SizedBox(height: 16),
              // 未來時段預報列
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: weather.forecasts.map((item) {
                  return Expanded(
                    child: Column(
                      children: [
                        Text(
                          item.timeLabel,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.black54),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Icon(item.icon, size: 22, color: colorScheme.primary),
                        const SizedBox(height: 6),
                        if (item.temperature != null)
                          Text(
                            '${item.temperature}°',
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        Text(
                          '${item.rainProbability}%',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStationCard(
    BuildContext context,
    GasStation station,
    ColorScheme colorScheme,
  ) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colorScheme.primary.withValues(alpha: 0.15),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor:
                  colorScheme.primaryContainer.withValues(alpha: 0.5),
              child: Icon(
                Icons.local_gas_station,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          station.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (station.is24Hours) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '24H',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '距離約 ${station.distanceKm.toStringAsFixed(1)} km · ${station.address}',
                    style:
                        const TextStyle(fontSize: 12.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: station.fuelTypes.map((type) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$type 無鉛',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.black87),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.directions_outlined, color: colorScheme.primary),
              tooltip: '導航前往',
              onPressed: () => _navigateTo(station),
            ),
          ],
        ),
      ),
    );
  }
}