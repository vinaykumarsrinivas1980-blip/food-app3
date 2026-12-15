/// Data model representing real-time telemetry from the ESP32 Wrist-Worn Health Band.
class HealthBandData {
  const HealthBandData({
    required this.bpm,
    required this.spo2,
    required this.steps,
    required this.batteryLevel,
    required this.isConnected,
    required this.isSimulating,
    required this.deviceName,
    required this.lastUpdated,
  });

  final int bpm;
  final int spo2;
  final int steps;
  final int batteryLevel;
  final bool isConnected;
  final bool isSimulating;
  final String deviceName;
  final DateTime lastUpdated;

  HealthBandData copyWith({
    int? bpm,
    int? spo2,
    int? steps,
    int? batteryLevel,
    bool? isConnected,
    bool? isSimulating,
    String? deviceName,
    DateTime? lastUpdated,
  }) {
    return HealthBandData(
      bpm: bpm ?? this.bpm,
      spo2: spo2 ?? this.spo2,
      steps: steps ?? this.steps,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isConnected: isConnected ?? this.isConnected,
      isSimulating: isSimulating ?? this.isSimulating,
      deviceName: deviceName ?? this.deviceName,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  static HealthBandData initial() {
    return HealthBandData(
      bpm: 0,
      spo2: 0,
      steps: 0,
      batteryLevel: 95,
      isConnected: false,
      isSimulating: false,
      deviceName: 'Disconnected',
      lastUpdated: DateTime.now(),
    );
  }
}
