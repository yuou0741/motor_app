import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/fuel_models.dart';
import '../service/notification_service.dart';

/// 常見機車車型預設資料（油箱容量 L、平均油耗 km/L）
const Map<String, Map<String, double>> commonScooters = {
  'SYM 全新迪爵 125': {'tank': 6.8, 'consumption': 63.9},
  'SYM JET SL 125': {'tank': 6.8, 'consumption': 47.3},
  'KYMCO GP 125': {'tank': 6.0, 'consumption': 49.0},
  'YAMAHA 勁戰六代 125': {'tank': 6.1, 'consumption': 48.9},
  '自訂車型': {'tank': 5.5, 'consumption': 45.0},
};

class SettingPage extends StatefulWidget {
  final UserSettings currentSettings;
  final ValueChanged<UserSettings> onSave;

  const SettingPage({
    super.key,
    required this.currentSettings,
    required this.onSave,
  });

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  late String _selectedModel;
  late TextEditingController _customModelController;
  late TextEditingController _tankController;
  late TextEditingController _consumptionController;
  late TextEditingController _initialFuelController;
  late TextEditingController _lowDayController;
  late int _rainProbThreshold;
  bool _notificationEnabled = true;

  @override
  void initState() {
    super.initState();
    final s = widget.currentSettings;
    final bool isPreset = commonScooters.containsKey(s.scooterModel);

    _selectedModel = isPreset ? s.scooterModel : '自訂車型';
    _customModelController = TextEditingController(
      text: (!isPreset && s.scooterModel != '自訂車型') ? s.scooterModel : '',
    );
    _tankController = TextEditingController(text: s.fuelTankCapacity.toString());
    _consumptionController =
        TextEditingController(text: s.initialFuelConsumption.toString());
    _initialFuelController =
        TextEditingController(text: s.initialFuelLevel.toString());
    _lowDayController =
        TextEditingController(text: s.lowFuelDayThreshold.toString());
    _rainProbThreshold = s.rainProbThreshold;

    // 讀取上次儲存的通知開關狀態
    _loadNotificationSetting();
  }

  Future<void> _loadNotificationSetting() async {
    final enabled = await NotificationService.instance.isEnabled();
    if (!mounted) return;
    setState(() {
      _notificationEnabled = enabled;
    });
  }

  @override
  void dispose() {
    _customModelController.dispose();
    _tankController.dispose();
    _consumptionController.dispose();
    _initialFuelController.dispose();
    _lowDayController.dispose();
    super.dispose();
  }

  void _onModelChanged(String? model) {
    if (model == null) return;
    setState(() {
      _selectedModel = model;
      if (model != '自訂車型') {
        final preset = commonScooters[model]!;
        _tankController.text = preset['tank']!.toString();
        _consumptionController.text = preset['consumption']!.toString();
        _initialFuelController.text = preset['tank']!.toString();
      }
    });
  }

  Future<void> _handleSave() async {
    final String finalModelName = _selectedModel == '自訂車型'
        ? _customModelController.text.trim()
        : _selectedModel;

    if (finalModelName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請輸入自訂車型名稱')),
      );
      return;
    }

    final tank = double.tryParse(_tankController.text);
    final consumption = double.tryParse(_consumptionController.text);
    final initialFuel = double.tryParse(_initialFuelController.text);
    final lowDays = int.tryParse(_lowDayController.text);

    if (tank == null ||
        consumption == null ||
        initialFuel == null ||
        lowDays == null ||
        tank <= 0 ||
        consumption <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請確認所有數值都已正確填寫')),
      );
      return;
    }

    final updated = UserSettings(
      userId: widget.currentSettings.userId,
      scooterModel: finalModelName,
      fuelTankCapacity: tank,
      initialFuelConsumption: consumption,
      initialFuelLevel: initialFuel.clamp(0.0, tank),
      lowFuelDayThreshold: lowDays,
      rainProbThreshold: _rainProbThreshold,
    );

    // 將通知開關狀態存進本機
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(
        NotificationService.enabledPrefsKey, _notificationEnabled);

    widget.onSave(updated);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('設定已儲存！首頁數據已更新')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('車輛與提醒設定'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 車輛基本設定卡片
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '車輛資料',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  const Text('機車車型',
                      style: TextStyle(fontSize: 13, color: Colors.black54)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedModel,
                        isExpanded: true,
                        items: commonScooters.keys
                            .map((model) => DropdownMenuItem(
                                  value: model,
                                  child: Text(model),
                                ))
                            .toList(),
                        onChanged: _onModelChanged,
                      ),
                    ),
                  ),

                  if (_selectedModel == '自訂車型') ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _customModelController,
                      decoration: const InputDecoration(
                        labelText: '自訂車型名稱',
                        hintText: '例如：SYM DRG 158、YAMAHA 勁豪',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  TextField(
                    controller: _tankController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: '油箱容量 (L)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  TextField(
                    controller: _consumptionController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: '初始平均油耗 (km/L)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  TextField(
                    controller: _initialFuelController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: '初始剩餘油量 (L)',
                      helperText: '建議加滿油後再開始記錄',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 提醒門檻與通知權限卡片
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '提醒與通知',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: _lowDayController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '低油量提醒門檻 (天)',
                      helperText: '剩餘可騎天數小於等於此數值時提醒（預設 3 天）',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),

                  const Text('雨天判定門檻（降雨機率）',
                      style: TextStyle(fontSize: 13, color: Colors.black54)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 30, label: Text('30%')),
                        ButtonSegment(value: 50, label: Text('50% (預設)')),
                        ButtonSegment(value: 70, label: Text('70%')),
                      ],
                      selected: {_rainProbThreshold},
                      onSelectionChanged: (Set<int> newSelection) {
                        setState(() {
                          _rainProbThreshold = newSelection.first;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('開啟通知權限'),
                    subtitle: const Text('低油量與雨天提前加油提醒'),
                    value: _notificationEnabled,
                    onChanged: (value) {
                      setState(() {
                        _notificationEnabled = value;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 儲存按鈕
          FilledButton.icon(
            onPressed: _handleSave,
            icon: const Icon(Icons.save_outlined),
            label: const Text('儲存設定', style: TextStyle(fontSize: 16)),
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}