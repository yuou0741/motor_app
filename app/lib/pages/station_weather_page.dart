import 'package:material_ui/material_ui.dart';
import '../models/fuel_models.dart';
import '../service/notification_service.dart';

/// 單筆時段預報（改存字串 condition，方便對應後端 JSON）
class HourlyWeather {
  final String timeLabel;
  final String condition; // 例如: 'sunny', 'cloudy', 'rain', 'heavy_rain'
  final int temperature;
  final int rainProbability;

  const HourlyWeather({
    required this.timeLabel,
    required this.condition,
    required this.temperature,
    required this.rainProbability,
  });

  /// 依後端傳來的天氣關鍵字自動對應圖示
  IconData get icon {
    if (condition.contains('heavy') || condition.contains('雷') || condition.contains('大雨')) {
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

  /// 之後串接後端 API 時直接用這個解析（欄位名稱到時候對照同學的 JSON 改就好）
  factory HourlyWeather.fromJson(Map<String, dynamic> json) => HourlyWeather(
        timeLabel: json['timeLabel'] as String? ?? '',
        condition: json['condition'] as String? ?? 'cloudy',
        temperature: (json['temperature'] as num?)?.toInt() ?? 0,
        rainProbability: (json['rainProbability'] as num?)?.toInt() ?? 0,
      );
}

/// 整包天氣資料
class WeatherData {
  final String locationName;
  final int currentTemp;
  final int currentRainProb;
  final String weatherDesc;
  final List<HourlyWeather> forecasts;

  const WeatherData({
    required this.locationName,
    required this.currentTemp,
    required this.currentRainProb,
    required this.weatherDesc,
    required this.forecasts,
  });

  factory WeatherData.fromJson(Map<String, dynamic> json) => WeatherData(
        locationName: json['locationName'] as String? ?? '目前位置',
        currentTemp: (json['currentTemp'] as num?)?.toInt() ?? 0,
        currentRainProb: (json['currentRainProb'] as num?)?.toInt() ?? 0,
        weatherDesc: json['weatherDesc'] as String? ?? '',
        forecasts: (json['forecasts'] as List<dynamic>? ?? [])
            .map((e) => HourlyWeather.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// 單筆加油站資料
class GasStation {
  final String name;
  final String brand; // 中油 / 台塑
  final double distanceKm;
  final String address;
  final bool is24Hours;
  final List<String> fuelTypes;
  final double? lat; // 預留經緯度給之後地圖導航用
  final double? lng;

  const GasStation({
    required this.name,
    required this.brand,
    required this.distanceKm,
    required this.address,
    required this.is24Hours,
    required this.fuelTypes,
    this.lat,
    this.lng,
  });

  factory GasStation.fromJson(Map<String, dynamic> json) => GasStation(
        name: json['name'] as String? ?? '',
        brand: json['brand'] as String? ?? '',
        distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0.0,
        address: json['address'] as String? ?? '',
        is24Hours: json['is24Hours'] as bool? ?? false,
        fuelTypes: (json['fuelTypes'] as List<dynamic>? ?? ['92', '95'])
            .map((e) => e.toString())
            .toList(),
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
      );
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

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  /// 之後串接同學 API / OM2M 時，只需要修改這個函式裡面的內容
  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 給 API 網址後，改成：
      // final response = await http.get(Uri.parse('你的網址'));
      // final data = jsonDecode(response.body);
      // final loadedWeather = WeatherData.fromJson(data['weather']);
      // final loadedStations = (data['stations'] as List)
      //     .map((e) => GasStation.fromJson(e))
      //     .toList();

      // 目前先用假資料模擬載入完成
      await Future.delayed(const Duration(milliseconds: 250));

      const mockWeather = WeatherData(
        locationName: '目前位置附近',
        currentTemp: 22,
        currentRainProb: 60,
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

      if (!mounted) return;
      setState(() {
        _weather = mockWeather;
        _stations = mockStations;
        _isLoading = false;
      });

      // 等畫面資料都更新完，再檢查降雨機率是否超過門檻並發通知
      await NotificationService.instance.checkRainAlert(
        rainProbability: mockWeather.currentRainProb,
        rainProbThreshold: widget.settings.rainProbThreshold,
      );

    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '無法取得資料，請檢查網路後重試';
        _isLoading = false;
      });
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
            const Icon(Icons.cloud_off_outlined, size: 48, color: Colors.black45),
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
                '共 ${_filteredStations.length} 站',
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 16, color: colorScheme.primary),
                        const SizedBox(width: 4),
                        Text(
                          weather.locationName,
                          style: const TextStyle(
                              fontSize: 13, color: Colors.black54),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${weather.currentTemp}°C  ${weather.weatherDesc}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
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
                            fontSize: 12, color: Colors.black54),
                      ),
                      const SizedBox(height: 6),
                      Icon(item.icon, size: 22, color: colorScheme.primary),
                      const SizedBox(height: 6),
                      Text(
                        '${item.temperature}°',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${item.rainProbability}%',
                        style: TextStyle(
                            fontSize: 11, color: Colors.blue.shade700),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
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
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('準備導航至「${station.name}」（之後串接外部地圖）')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}