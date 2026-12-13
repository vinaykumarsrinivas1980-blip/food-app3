part of 'steps_service.dart';

extension _StepsServicePermissions on StepsService {
  Future<bool> _hasPermission() async {
    if (kIsWeb) return false;
    if (Platform.isIOS) {
      final status = await Permission.sensors.status;
      return status.isGranted;
    }

    if (Platform.isAndroid) {
      final status = await Permission.activityRecognition.status;
      return status.isGranted;
    }

    return false;
  }

  Future<bool> _requestPermission() async {
    if (kIsWeb) return false;
    if (Platform.isIOS) {
      final status = await Permission.sensors.request();
      return status.isGranted;
    }

    if (Platform.isAndroid) {
      final status = await Permission.activityRecognition.request();
      if (await Permission.notification.isDenied) {
        await Permission.notification.request();
      }
      return status.isGranted;
    }

    return false;
  }

  void _emitPermissionRequired() {
    _controller.add(
      StepsSnapshot(
        stepsToday: 0,
        rawSteps: null,
        lastUpdated: DateTime.now(),
        status: StepsStatus.permissionRequired,
      ),
    );
    _emitWeeklySnapshot(DateTime.now());
  }

  void _emitUnavailable() {
    _controller.add(
      StepsSnapshot(
        stepsToday: 0,
        rawSteps: null,
        lastUpdated: DateTime.now(),
        status: StepsStatus.unavailable,
      ),
    );
    _emitWeeklySnapshot(DateTime.now());
  }
}
