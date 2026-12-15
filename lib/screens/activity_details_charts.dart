part of 'activity_details_screen.dart';

class _CalibrationSheet extends StatefulWidget {
  const _CalibrationSheet();

  @override
  State<_CalibrationSheet> createState() => _CalibrationSheetState();
}

class _CalibrationSheetState extends State<_CalibrationSheet> {
  final TextEditingController _actualController = TextEditingController();
  int? _startRawSteps;
  int _measuredSteps = 0;
  int? _latestRaw;
  bool _isMeasuring = false;

  @override
  void dispose() {
    _actualController.dispose();
    super.dispose();
  }

  void _startMeasurement() {
    final raw = _latestRaw;
    if (raw == null) {
      _showMessage('Waiting for step sensor data...');
      return;
    }
    setState(() {
      _startRawSteps = raw;
      _measuredSteps = 0;
      _isMeasuring = true;
      _actualController.text = '';
    });
  }

  void _stopMeasurement() {
    final raw = _latestRaw;
    if (raw == null || _startRawSteps == null) {
      _showMessage('No step data yet.');
      return;
    }
    final measured = (raw - _startRawSteps!).clamp(0, 999999);
    setState(() {
      _measuredSteps = measured;
      _isMeasuring = false;
      _actualController.text = measured.toString();
    });
  }

  Future<void> _saveCalibration() async {
    if (_isMeasuring) {
      _showMessage('Stop the walk first.');
      return;
    }
    if (_measuredSteps <= 0) {
      _showMessage('Take a short walk first to measure steps.');
      return;
    }
    final parsed = int.tryParse(_actualController.text.trim());
    if (parsed == null || parsed <= 0) {
      _showMessage('Enter a valid actual step count.');
      return;
    }
    final factor = parsed / _measuredSteps;
    if (factor < 0.5 || factor > 1.6) {
      _showMessage('Calibration looks too far off. Try a longer walk.');
      return;
    }
    await StepsService.instance.setCalibrationFactor(factor);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Calibration saved (x${factor.toStringAsFixed(2)}).'),
        ),
      );
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: StreamBuilder<StepsSnapshot>(
        stream: StepsService.instance.stepsStream,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final status = data?.status ?? StepsStatus.unavailable;
          final live = status == StepsStatus.live;
          _latestRaw = data?.rawSteps;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Step calibration',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111111),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Walk a known number of steps, then confirm how many you actually took.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: const Color(0xFF6F6A64)),
              ),
              const SizedBox(height: 16),
              if (!live)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F1EC),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'Step sensor not available. Enable permissions first.',
                  ),
                ),
              if (live) ...[
                Row(
                  children: [
                    Expanded(
                      child: _CalibrationMetric(
                        label: 'Sensor steps',
                        value: (_latestRaw ?? 0).toString(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CalibrationMetric(
                        label: 'Measured',
                        value: _measuredSteps.toString(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _isMeasuring ? null : _startMeasurement,
                        child: const Text('Start walk'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isMeasuring ? _stopMeasurement : null,
                        child: const Text('Stop walk'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _actualController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Actual steps walked',
                    hintText: 'e.g. 100',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveCalibration,
                    child: const Text('Save calibration'),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CalibrationMetric extends StatelessWidget {
  const _CalibrationMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F1EC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: const Color(0xFF6F6A64),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: const Color(0xFF111111),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
