import 'package:material_ui/material_ui.dart';
import '../models/fuel_models.dart';

/// 預設參考油價（當 OM2M 尚未連線時使用）
const Map<String, double> defaultFuelPrices = {
  '92': 29.0,
  '95': 30.5,
  '98': 32.5,
};

class FuelLogPage extends StatelessWidget {
  final List<RefuelRecord> records;
  final Map<String, double> fuelPrices;
  final ValueChanged<RefuelRecord> onAdd;
  final ValueChanged<RefuelRecord> onEdit;
  final ValueChanged<String> onDelete;

  const FuelLogPage({
    super.key,
    required this.records,
    this.fuelPrices = defaultFuelPrices,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  /// 將 ISO 8601 時間轉成畫面好讀的 YYYY-MM-DD HH:mm
  String _formatDisplayTime(String isoString) {
    final dt = DateTime.tryParse(isoString);
    if (dt == null) return isoString;
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  /// 開啟新增或編輯表單（existingRecord 為 null 代表新增，有值代表編輯）
  void _openRecordSheet(BuildContext context, {RefuelRecord? existingRecord}) {
    final bool isEditing = existingRecord != null;

    String selectedFuelType = existingRecord?.fuelType ?? '95';
    bool isFullTank = existingRecord?.isFullTank ?? true;
    DateTime selectedDateTime = existingRecord != null
        ? (DateTime.tryParse(existingRecord.refuelTimestamp) ?? DateTime.now())
        : DateTime.now();

    final priceController = TextEditingController(
      text: existingRecord != null ? existingRecord.refuelPrice.toString() : '',
    );
    final unitPriceController = TextEditingController(
      text: (existingRecord?.pricePerLiter ??
              fuelPrices[selectedFuelType] ??
              defaultFuelPrices[selectedFuelType]!)
          .toString(),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final colorScheme = Theme.of(context).colorScheme;

            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEditing ? '編輯加油紀錄' : '新增加油紀錄',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 汽油種類 92 / 95 / 98
                    const Text('汽油種類',
                        style: TextStyle(fontSize: 13, color: Colors.black54)),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: '92', label: Text('92 無鉛')),
                          ButtonSegment(value: '95', label: Text('95 無鉛')),
                          ButtonSegment(value: '98', label: Text('98 無鉛')),
                        ],
                        selected: {selectedFuelType},
                        onSelectionChanged: (Set<String> newSelection) {
                          setModalState(() {
                            selectedFuelType = newSelection.first;
                            // 切換油種時自動帶入最新油價
                            final currentPrice = fuelPrices[selectedFuelType] ??
                                defaultFuelPrices[selectedFuelType]!;
                            unitPriceController.text = currentPrice.toString();
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 加油金額（新台幣整數）與每公升油價
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: '加油金額 (元)',
                              hintText: '例如 120',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: unitPriceController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: '每公升油價 (元/L)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 加滿 / 部分加油
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('是否加滿油箱'),
                      subtitle: Text(isFullTank ? '本次為加滿（可用於校正油耗）' : '部分加油'),
                      value: isFullTank,
                      onChanged: (value) {
                        setModalState(() {
                          isFullTank = value;
                        });
                      },
                    ),

                    // 加油日期與時間選擇
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.calendar_today_outlined,
                          color: colorScheme.primary),
                      title: const Text('加油日期與時間'),
                      subtitle: Text(
                        _formatDisplayTime(selectedDateTime.toIso8601String()),
                      ),
                      trailing: const Text('修改'),
                      onTap: () async {
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: selectedDateTime,
                          firstDate: DateTime(2024),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                        );
                        if (pickedDate == null || !context.mounted) return;

                        final pickedTime = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                        );
                        if (pickedTime == null) return;

                        setModalState(() {
                          selectedDateTime = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            pickedTime.hour,
                            pickedTime.minute,
                          );
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // 儲存按鈕
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          final price = int.tryParse(priceController.text);
                          final unitPrice =
                              double.tryParse(unitPriceController.text);

                          if (price == null ||
                              price <= 0 ||
                              unitPrice == null ||
                              unitPrice <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('請輸入正確的加油金額（整數）與油價')),
                            );
                            return;
                          }

                          final record = RefuelRecord(
                            recordId: existingRecord?.recordId ??
                                'refuel_${DateTime.now().millisecondsSinceEpoch}',
                            refuelPrice: price,
                            fuelType: selectedFuelType,
                            isFullTank: isFullTank,
                            refuelTimestamp: selectedDateTime.toIso8601String(),
                            pricePerLiter: unitPrice,
                          );

                          if (isEditing) {
                            onEdit(record);
                          } else {
                            onAdd(record);
                          }
                          Navigator.pop(sheetContext);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          isEditing ? '儲存修改' : '新增紀錄',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// 刪除確認視窗
  void _confirmDelete(BuildContext context, RefuelRecord record) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('刪除加油紀錄'),
        content: Text(
          '確定要刪除 ${_formatDisplayTime(record.refuelTimestamp)}（${record.refuelPrice} 元）這筆紀錄嗎？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              onDelete(record.recordId);
              Navigator.pop(dialogContext);
            },
            child: Text('刪除', style: TextStyle(color: Colors.red.shade700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // 依時間由新到舊排序
    final sortedRecords = [...records]
      ..sort((a, b) => b.refuelTimestamp.compareTo(a.refuelTimestamp));

    final RefuelRecord? latestRecord =
        sortedRecords.isNotEmpty ? sortedRecords.first : null;
    final List<RefuelRecord> pastRecords =
        sortedRecords.length > 1 ? sortedRecords.sublist(1) : [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('加油紀錄'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openRecordSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('新增紀錄'),
      ),
      body: sortedRecords.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_gas_station_outlined,
                      size: 64, color: colorScheme.primary),
                  const SizedBox(height: 12),
                  const Text('目前還沒有加油紀錄',
                      style: TextStyle(fontSize: 16, color: Colors.black54)),
                  const SizedBox(height: 6),
                  const Text('點擊右下角「新增紀錄」開始記錄',
                      style: TextStyle(fontSize: 13, color: Colors.black45)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
              children: [
                // 本次（最新）紀錄
                const Text(
                  '本次紀錄',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87),
                ),
                const SizedBox(height: 8),
                _buildRecordCard(context, latestRecord!, isLatest: true),

                // 過去紀錄
                if (pastRecords.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(
                    '過去紀錄',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87),
                  ),
                  const SizedBox(height: 8),
                  ...pastRecords
                      .map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _buildRecordCard(context, r),
                          )),
                ],
              ],
            ),
    );
  }

  Widget _buildRecordCard(BuildContext context, RefuelRecord record,
      {bool isLatest = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    final double? liters =
        (record.pricePerLiter != null && record.pricePerLiter! > 0)
            ? record.refuelPrice / record.pricePerLiter!
            : null;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isLatest
              ? colorScheme.primary.withValues(alpha: 0.45)
              : colorScheme.primary.withValues(alpha: 0.15),
          width: isLatest ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // 左側油種圓形標籤
            CircleAvatar(
              radius: 24,
              backgroundColor:
                  colorScheme.primaryContainer.withValues(alpha: 0.5),
              child: Text(
                record.fuelType,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 14),

            // 中間資訊區
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'NT\$ ${record.refuelPrice}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: record.isFullTank
                              ? Colors.green.shade50
                              : Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          record.isFullTank ? '加滿' : '部分',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: record.isFullTank
                                ? Colors.green.shade700
                                : Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (liters != null)
                    Text(
                      '約 ${liters.toStringAsFixed(2)} L（${record.pricePerLiter!.toStringAsFixed(1)} 元/L）',
                      style:
                          const TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    _formatDisplayTime(record.refuelTimestamp),
                    style: const TextStyle(fontSize: 12, color: Colors.black45),
                  ),
                ],
              ),
            ),

            // 右側編輯與刪除按鈕
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: '編輯',
              onPressed: () =>
                  _openRecordSheet(context, existingRecord: record),
            ),
            IconButton(
              icon: Icon(Icons.delete_outline,
                  size: 20, color: Colors.red.shade400),
              tooltip: '刪除',
              onPressed: () => _confirmDelete(context, record),
            ),
          ],
        ),
      ),
    );
  }
}