/// 初始設定
class UserSettings {
  final String userId;
  final String scooterModel;
  final double fuelTankCapacity;
  final double initialFuelConsumption;
  final double initialFuelLevel;
  final int lowFuelDayThreshold;
  final int rainProbThreshold;

  const UserSettings({
    required this.userId,
    this.scooterModel = '自訂車型',
    required this.fuelTankCapacity,
    required this.initialFuelConsumption,
    required this.initialFuelLevel,
    this.lowFuelDayThreshold = 3,
    this.rainProbThreshold = 50,
  });

  /// 轉成 JSON 傳給 Node-RED / oneM2M
  Map<String, dynamic> toJson() => {
        'userId': userId,
        'fuelTankCapacity': fuelTankCapacity,
        'initialFuelConsumption': initialFuelConsumption,
        'initialFuelLevel': initialFuelLevel,
        'lowFuelDayThreshold': lowFuelDayThreshold,
        'rainProbThreshold': rainProbThreshold,
  };

  /// 轉成 JSON 存在本機（多保留車型名稱給 UI 顯示）
  Map<String, dynamic> toLocalJson() => {
        ...toJson(),
        'scooterModel': scooterModel,
      };

  /// 從本機讀取的 JSON 還原成 UserSettings
  factory UserSettings.fromLocalJson(Map<String, dynamic> json) => UserSettings(
        userId: json['userId'] as String? ?? 'user_001',
        scooterModel: json['scooterModel'] as String? ?? '自訂車型',
        fuelTankCapacity: (json['fuelTankCapacity'] as num).toDouble(),
        initialFuelConsumption:
            (json['initialFuelConsumption'] as num).toDouble(),
        initialFuelLevel: (json['initialFuelLevel'] as num).toDouble(),
        lowFuelDayThreshold: json['lowFuelDayThreshold'] as int? ?? 3,
        rainProbThreshold: json['rainProbThreshold'] as int? ?? 50,
      );
}

/// 加油紀錄
class RefuelRecord {
  final String recordId;
  final int refuelPrice;
  final String fuelType;
  final bool isFullTank;
  final String refuelTimestamp;
  final double? pricePerLiter;

  const RefuelRecord({
    required this.recordId,
    required this.refuelPrice,
    required this.fuelType,
    required this.isFullTank,
    required this.refuelTimestamp,
    this.pricePerLiter,
  });

  /// 轉成 JSON 傳給 Node-RED / oneM2M
  Map<String, dynamic> toJson() => {
        'recordId': recordId,
        'refuelPrice': refuelPrice,
        'fuelType': fuelType,
        'isFullTank': isFullTank,
        'refuelTimestamp': refuelTimestamp,
      };

  /// 從 Node-RED 回傳的 JSON 轉回物件
  factory RefuelRecord.fromJson(Map<String, dynamic> json) => RefuelRecord(
        recordId: json['recordId'] as String,
        refuelPrice: json['refuelPrice'] as int,
        fuelType: json['fuelType'] as String,
        isFullTank: json['isFullTank'] as bool,
        refuelTimestamp: json['refuelTimestamp'] as String,
      );

  /// 轉成 JSON 存在本機（多保留每公升油價供畫面顯示）
  Map<String, dynamic> toLocalJson() => {
        ...toJson(),
        'pricePerLiter': pricePerLiter,
      };

  /// 從本機讀取的 JSON 還原成 RefuelRecord
  factory RefuelRecord.fromLocalJson(Map<String, dynamic> json) => RefuelRecord(
        recordId: json['recordId'] as String,
        refuelPrice: json['refuelPrice'] as int,
        fuelType: json['fuelType'] as String,
        isFullTank: json['isFullTank'] as bool,
        refuelTimestamp: json['refuelTimestamp'] as String,
        pricePerLiter: (json['pricePerLiter'] as num?)?.toDouble(),
      );
}