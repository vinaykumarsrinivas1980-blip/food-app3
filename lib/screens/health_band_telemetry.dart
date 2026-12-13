part of 'health_band_screen.dart';

extension _HealthBandTelemetry on _HealthBandScreenState {
  Widget _buildCaloriesDistanceCard() {
    final calories = (_data.steps * 0.04).round();
    final distanceKm = (_data.steps * 0.00075).toStringAsFixed(2);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                const Text(
                  'Active Burn',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: Colors.orange,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$calories kcal',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(height: 30, width: 1, color: Colors.grey.shade300),
          Expanded(
            child: Column(
              children: [
                const Text(
                  'Est. Distance',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.map_rounded,
                        color: Colors.blue,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$distanceKm km',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHardwareTelemetryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hardware Telemetry',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          _telemetryRow('Brain MCU', 'ESP32 (GPIO21 / GPIO22)'),
          _telemetryRow('MAX30102 Sensor', 'Pulse Oximeter (0x57)'),
          _telemetryRow('MPU6050 Motion', '6-Axis Accelerometer (0x68)'),
          _telemetryRow('OLED Display', 'SSD1306 128x64 (0x3C)'),
          _telemetryRow('Li-ion Battery', '${_data.batteryLevel}% (TP4056)'),
          const Divider(height: 20),
          const Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 16, color: Colors.grey),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Hobby fitness tracker project. MAX30102 readings are sensitive to skin contact & movement.',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _telemetryRow(String title, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            flex: 2,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 3,
            child: Text(
              val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PulsePainter extends CustomPainter {
  PulsePainter({required this.bpm});
  final int bpm;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFF3B5C)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final centerY = size.height / 2;
    final points = size.width.toInt();

    path.moveTo(0, centerY);

    for (int x = 0; x < points; x += 3) {
      final progress = (x / points) * 4 * pi;
      final wave = sin(progress) * 15 * (sin(progress * 0.5) + 0.5);
      path.lineTo(x.toDouble(), centerY - wave);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant PulsePainter oldDelegate) =>
      oldDelegate.bpm != bpm;
}
