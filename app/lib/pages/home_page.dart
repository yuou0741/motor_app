import 'package:material_ui/material_ui.dart';
import '../models/fuel_models.dart';

class HomePage extends StatelessWidget {
  final UserSettings settings;
  final double currentFuelLevel;
  final double currentFuelConsumption;
  final double? remainingDays;
  final String lastUpdateTime;
  final Future<void> Function()? onRefresh;

  const HomePage({
    super.key,
    required this.settings,
    required this.currentFuelLevel,
    required this.currentFuelConsumption,
    this.remainingDays,
    required this.lastUpdateTime,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final double fuelTankCapacity = settings.fuelTankCapacity;

    // 公式計算
    final double fuelRatio =
        (currentFuelLevel / fuelTankCapacity).clamp(0.0, 1.0);
    final double reserveFuel = fuelTankCapacity / 10;
    final double remainingKm =
        ((currentFuelLevel - reserveFuel) * currentFuelConsumption)
            .clamp(0.0, double.infinity);

    // 若 OM2M 尚未有騎乘紀錄，先以日均 15 km 估算參考天數
    final double displayDays = (remainingDays != null && remainingDays! > 0)
        ? remainingDays!
        : (remainingKm / 15.0);
    final bool isFromServer = remainingDays != null && remainingDays! > 0;

    final colorScheme = Theme.of(context).colorScheme;

    final listView = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // 主要油量狀態卡片
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.2)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '預估剩餘油量',
                      style: TextStyle(fontSize: 16, color: Colors.black54),
                    ),
                    Chip(
                      label: Text(
                        fuelRatio <= 0.4 ? '建議加油' : '油量充足',
                        style: TextStyle(
                          color: fuelRatio <= 0.4
                              ? Colors.red.shade700
                              : colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: fuelRatio <= 0.4
                          ? Colors.red.shade50
                          : colorScheme.primaryContainer
                              .withValues(alpha: 0.5),
                      side: BorderSide.none,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${(fuelRatio * 100).round()}%',
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${currentFuelLevel.toStringAsFixed(2)} / ${fuelTankCapacity.toStringAsFixed(1)} L',
                      style:
                          const TextStyle(fontSize: 16, color: Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: fuelRatio,
                    minHeight: 14,
                    backgroundColor:
                        colorScheme.primaryContainer.withValues(alpha: 0.4),
                    valueColor:
                        AlwaysStoppedAnimation<Color>(colorScheme.primary),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // 剩餘里程與油耗兩張小卡
        Row(
          children: [
            Expanded(
              child: _InfoCard(
                icon: Icons.route_outlined,
                label: '剩餘可行駛距離',
                value: '${remainingKm.toStringAsFixed(1)} km',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoCard(
                icon: Icons.speed_outlined,
                label: '目前平均油耗',
                value: '${currentFuelConsumption.toStringAsFixed(1)} km/L',
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 預估可騎天數卡片（連動低油量提醒門檻）
        _InfoCard(
          icon: Icons.event_available_outlined,
          label: isFromServer ? '預估剩餘可騎天數' : '預估剩餘可騎天數（依預設通勤估算）',
          value: '約 ${displayDays.toStringAsFixed(1)} 天',
        ),

        const SizedBox(height: 16),

        // 更新時間提示
        Center(
          child: Text(
            '最後更新時間：$lastUpdateTime',
            style: const TextStyle(fontSize: 13, color: Colors.black45),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('機車油量監測（${settings.scooterModel}）'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      body: onRefresh != null
          ? RefreshIndicator(onRefresh: onRefresh!, child: listView)
          : listView,
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.15)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colorScheme.primary),
            const SizedBox(height: 10),
            Text(label,
                style: const TextStyle(fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}