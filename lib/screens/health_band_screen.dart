import 'dart:async';
import 'dart:math';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/esp32_health_band_service.dart';

part 'health_band_widgets.dart';
part 'health_band_telemetry.dart';

class HealthBandScreen extends StatefulWidget {
  const HealthBandScreen({super.key});

  @override
  State<HealthBandScreen> createState() => _HealthBandScreenState();
}

class _HealthBandScreenState extends State<HealthBandScreen>
    with SingleTickerProviderStateMixin {
  late final StreamSubscription<HealthBandData> _sub;
  HealthBandData _data = ESP32HealthBandService.instance.currentData;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _sub = ESP32HealthBandService.instance.dataStream.listen((newData) {
      if (mounted) {
        setState(() {
          _data = newData;
        });
      }
    });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _sub.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _onConnectPressed() {
    if (_data.isConnected && !_data.isSimulating) {
      ESP32HealthBandService.instance.disconnect();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Scanning for 'ESP32-Health-Band' over Bluetooth..."),
          duration: Duration(seconds: 3),
        ),
      );
      ESP32HealthBandService.instance.startBLEScan(
        onError: (err) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(err),
                backgroundColor: Colors.orange.shade800,
              ),
            );
          }
        },
        onSuccess: () {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Connected to ESP32 Health Band!"),
                backgroundColor: Colors.teal,
              ),
            );
          }
        },
      );
    }
  }

  void _onSimulatorPressed() {
    ESP32HealthBandService.instance.toggleSimulator();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F1EC),
      appBar: AppBar(
        title: const Text(
          'ESP32 Health Band',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        actions: [
          Flexible(
            flex: 0,
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _data.isConnected
                    ? (_data.isSimulating
                          ? Colors.cyan.shade100
                          : Colors.teal.shade100)
                    : Colors.red.shade100,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _data.isConnected
                      ? (_data.isSimulating ? Colors.cyan : Colors.teal)
                      : Colors.red.shade300,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 4,
                    backgroundColor: _data.isConnected
                        ? (_data.isSimulating
                              ? Colors.cyan.shade800
                              : Colors.teal.shade800)
                        : Colors.red.shade800,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _data.isConnected
                        ? (_data.isSimulating ? 'Simulator' : 'BLE Connected')
                        : 'Disconnected',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _data.isConnected
                          ? (_data.isSimulating
                                ? Colors.cyan.shade900
                                : Colors.teal.shade900)
                          : Colors.red.shade900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Controls Card
            _buildControlsCard(),

            const SizedBox(height: 16),

            // Live Pulse Waveform & BPM Card
            _buildLivePulseCard(),

            const SizedBox(height: 16),

            // SpO2 & Steps Dual Metric Cards Row
            Row(
              children: [
                Expanded(child: _buildSpO2Card()),
                const SizedBox(width: 12),
                Expanded(child: _buildStepsCard()),
              ],
            ),

            const SizedBox(height: 16),

            // Active Burn & Distance Metrics Card
            _buildCaloriesDistanceCard(),

            const SizedBox(height: 16),

            // Hardware Telemetry & Safety Card
            _buildHardwareTelemetryCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.watch_rounded, color: Colors.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _data.deviceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: _onConnectPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: Icon(
                      _data.isConnected && !_data.isSimulating
                          ? Icons.bluetooth_disabled_rounded
                          : Icons.bluetooth_searching_rounded,
                      size: 18,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _data.isConnected && !_data.isSimulating
                            ? 'Disconnect'
                            : 'Scan & Connect',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _onSimulatorPressed,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _data.isSimulating
                          ? Colors.cyan.shade900
                          : Colors.black87,
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: BorderSide(
                        color: _data.isSimulating
                            ? Colors.cyan
                            : Colors.grey.shade400,
                      ),
                    ),
                    icon: Icon(
                      _data.isSimulating
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      color: _data.isSimulating ? Colors.cyan : Colors.teal,
                      size: 18,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(_data.isSimulating ? 'Stop Sim' : 'Demo Sim'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
