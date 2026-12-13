import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/steps_snapshot.dart';
import '../utils/app_logger.dart';
import 'esp32_health_band_service.dart';

export '../models/steps_snapshot.dart';

part 'steps_service_permissions.dart';
part 'steps_service_storage.dart';

class StepsService {
  StepsService._();

  static final StepsService instance = StepsService._();

  static const _baselineKey = 'steps_baseline';
  static const _baselineDateKey = 'steps_baseline_date';
  static const _hourlyKey = 'steps_hourly';
  static const _hourlyDateKey = 'steps_hourly_date';
  static const _lastStepsKey = 'steps_last_value';
  static const _dailyTotalsKey = 'steps_daily_totals';
  static const _calibrationKey = 'steps_calibration_factor';
  static const MethodChannel _backgroundChannel = MethodChannel(
    'health/background_steps',
  );

  final StreamController<StepsSnapshot> _controller =
      StreamController<StepsSnapshot>.broadcast();
  final StreamController<HourlyActivitySnapshot> _hourlyController =
      StreamController<HourlyActivitySnapshot>.broadcast();
  final StreamController<WeeklyStepsSnapshot> _weeklyController =
      StreamController<WeeklyStepsSnapshot>.broadcast();

  StreamSubscription<StepCount>? _subscription;
  int? _baseline;
  String? _baselineDate;
  bool _isStarted = false;
  List<int> _hourlySteps = List<int>.filled(24, 0);
  int? _lastSteps;
  String? _hourlyDate;
  Map<String, int> _dailyTotals = {};
  double _calibrationFactor = 1.0;

  double get calibrationFactor => _calibrationFactor;

  StepsSnapshot get currentSnapshot {
    final now = DateTime.now();
    final todayKey = _formatDate(now);
    final isSameDate = _baselineDate == todayKey;
    final hasBaselineToday =
        _baseline != null && isSameDate && _lastSteps != null;
    final initialSteps = hasBaselineToday
        ? _applyCalibration((_lastSteps! - (_baseline ?? 0)).clamp(0, 999999))
        : 0;
    return StepsSnapshot(
      stepsToday: initialSteps,
      rawSteps: _lastSteps,
      lastUpdated: now,
      status: StepsStatus.live,
    );
  }

  HourlyActivitySnapshot get currentHourlyActivity {
    return HourlyActivitySnapshot(
      stepsPerHour: List<int>.from(_hourlySteps),
      lastUpdated: DateTime.now(),
    );
  }

  Future<List<int>> getHourlyActivityForDate(DateTime date) async {
    final dateKey = _formatDate(date);
    final todayKey = _formatDate(DateTime.now());
    if (dateKey == todayKey) {
      return List<int>.from(_hourlySteps);
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('steps_hourly_$dateKey');
    if (raw != null && raw.trim().isNotEmpty) {
      final loaded = _loadHourlySteps(raw, dateKey, dateKey);
      if (loaded.any((v) => v > 0)) {
        return loaded;
      }
    }
    // Fallback spread total daily steps across active daytime hours if hourly not recorded
    final totalSteps = _dailyTotals[dateKey] ?? 0;
    if (totalSteps <= 0) return List<int>.filled(24, 0);
    final perHour = List<int>.filled(24, 0);
    final activeHours = [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20];
    final chunk = (totalSteps / activeHours.length).round();
    for (final h in activeHours) {
      perHour[h] = chunk;
    }
    return perHour;
  }

  WeeklyStepsSnapshot get currentWeeklySnapshot {
    final now = DateTime.now();
    final dailySteps = _computeLastSevenDays(now);
    final currentWeekSteps = _computeWeekSteps(now);
    final previousWeekSteps = _computeWeekSteps(now, weeksAgo: 1);
    final monthlyHistory = _computeLastThirtyDaysHistory(now);
    final sum = dailySteps.fold<int>(0, (total, value) => total + value);
    final average = dailySteps.isEmpty ? 0.0 : sum / dailySteps.length;
    return WeeklyStepsSnapshot(
      dailySteps: dailySteps,
      currentWeekSteps: currentWeekSteps,
      previousWeekSteps: previousWeekSteps,
      monthlyHistory: monthlyHistory,
      averageSteps: average,
      lastUpdated: now,
    );
  }

  Future<void> start() async {
    await _ensureStarted();
  }

  Stream<StepsSnapshot> get stepsStream {
    _ensureStarted();
    return _controller.stream;
  }

  Stream<HourlyActivitySnapshot> get hourlyStream {
    _ensureStarted();
    return _hourlyController.stream;
  }

  Stream<WeeklyStepsSnapshot> get weeklyStepsStream {
    _ensureStarted();
    return _weeklyController.stream;
  }

  Future<void> _ensureStarted() async {
    if (_isStarted) {
      return;
    }
    _isStarted = true;

    if (kIsWeb) {
      _emitUnavailable();
      _isStarted = false;
      return;
    }

    final hasPermission = await _hasPermission();
    final permissionOk = hasPermission ? true : await _requestPermission();
    if (!permissionOk) {
      _emitPermissionRequired();
      _isStarted = false;
      return;
    }

    await _startBackgroundTracking();
    final prefs = await SharedPreferences.getInstance();
    await _loadStoredState(prefs: prefs, emitLiveSnapshot: true);

    _subscription = Pedometer.stepCountStream.listen(
      _handleStepCount,
      onError: _handleStreamError,
      cancelOnError: false,
    );
  }

  Future<void> requestPermission() async {
    final ok = await _requestPermission();
    if (!ok) {
      _emitPermissionRequired();
      return;
    }
    _isStarted = false;
    await _ensureStarted();
  }

  Future<void> openSettings() async {
    await openAppSettings();
  }

  Future<void> refreshFromStorage() async {
    if (kIsWeb) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final hasPermission = await _hasPermission();
    if (!hasPermission) {
      _emitPermissionRequired();
      return;
    }

    await _loadStoredState(prefs: prefs, emitLiveSnapshot: true);
  }

  Future<void> setCalibrationFactor(double factor) async {
    final clamped = factor.clamp(0.5, 1.6);
    _calibrationFactor = clamped.toDouble();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_calibrationKey, _calibrationFactor);
    if (_lastSteps != null && _baseline != null) {
      final stepsToday = _applyCalibration(
        (_lastSteps! - _baseline!).clamp(0, 999999),
      );
      final now = DateTime.now();
      _controller.add(
        StepsSnapshot(
          stepsToday: stepsToday,
          rawSteps: _lastSteps,
          lastUpdated: now,
          status: StepsStatus.live,
        ),
      );
      _updateDailyTotals(_baselineDate ?? _formatDate(now), stepsToday);
    }
  }

  /// Called when ESP32 Health Band is connected to prioritize live band step count
  void updateBandSteps(int bandSteps) {
    final now = DateTime.now();
    _controller.add(
      StepsSnapshot(
        stepsToday: bandSteps,
        rawSteps: bandSteps,
        lastUpdated: now,
        status: StepsStatus.live,
      ),
    );
  }

  void _handleStreamError(Object error) async {
    await _subscription?.cancel();
    _subscription = null;
    _isStarted = false;
    final hasPermission = await _hasPermission();
    if (!hasPermission) {
      _emitPermissionRequired();
      return;
    }
    _emitUnavailable();
  }

  void _handleStepCount(StepCount event) async {
    // If ESP32 Health Band is connected, preserve mobile readings unmutated
    if (ESP32HealthBandService.instance.currentData.isConnected) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final storedLastSteps = prefs.getInt(_lastStepsKey);
    final currentSteps = event.steps;

    // Avoid duplicate processing if background tracking already saved equal or higher step count
    if (storedLastSteps != null &&
        storedLastSteps >= currentSteps &&
        _lastSteps != null &&
        storedLastSteps > _lastSteps!) {
      await _loadStoredState(prefs: prefs, emitLiveSnapshot: true);
      return;
    }

    final eventDate = _formatDate(event.timeStamp.toLocal());
    final previousSteps =
        storedLastSteps != null && storedLastSteps > (_lastSteps ?? 0)
        ? storedLastSteps
        : _lastSteps;
    final dateChanged = _baselineDate != eventDate;
    final resetDetected =
        (_baseline != null && currentSteps < _baseline!) ||
        (previousSteps != null && currentSteps < previousSteps);
    if (previousSteps != null && currentSteps == previousSteps) {
      return;
    }
    if (_baseline == null || dateChanged || resetDetected) {
      _baseline = currentSteps;
      _baselineDate = eventDate;
      await prefs.setInt(_baselineKey, _baseline!);
      await prefs.setString(_baselineDateKey, _baselineDate!);
      _hourlySteps = List<int>.filled(24, 0);
      _hourlyDate = eventDate;
      await prefs.setString(_hourlyDateKey, _hourlyDate!);
      await prefs.setString(_hourlyKey, _serializeHourlySteps(_hourlySteps));
    }

    final stepsToday = _applyCalibration(
      (currentSteps - (_baseline ?? 0)).clamp(0, 999999),
    );
    _controller.add(
      StepsSnapshot(
        stepsToday: stepsToday,
        rawSteps: currentSteps,
        lastUpdated: event.timeStamp.toLocal(),
        status: StepsStatus.live,
      ),
    );
    _updateDailyTotals(eventDate, stepsToday);

    _lastSteps = currentSteps;
    await prefs.setInt(_lastStepsKey, _lastSteps!);

    _updateHourly(event, previousSteps: previousSteps);
  }

  void _updateHourly(StepCount event, {required int? previousSteps}) {
    final time = event.timeStamp.toLocal();
    final eventDate = _formatDate(time);
    if (_hourlyDate != eventDate) {
      _hourlySteps = List<int>.filled(24, 0);
      _hourlyDate = eventDate;
    }

    final rawDelta = previousSteps != null && event.steps >= previousSteps
        ? event.steps - previousSteps
        : 0;
    final calibratedDelta = _applyCalibration(rawDelta);
    _hourlySteps[time.hour] = (_hourlySteps[time.hour] + calibratedDelta).clamp(
      0,
      999999,
    );

    final stepsToday = _baseline != null
        ? _applyCalibration((event.steps - _baseline!).clamp(0, 999999))
        : 0;
    final currentSum = _hourlySteps.fold<int>(0, (s, v) => s + v);
    if (stepsToday > currentSum) {
      _hourlySteps[time.hour] =
          (_hourlySteps[time.hour] + (stepsToday - currentSum)).clamp(
            0,
            999999,
          );
    }

    _hourlyController.add(
      HourlyActivitySnapshot(
        stepsPerHour: List<int>.from(_hourlySteps),
        lastUpdated: time,
      ),
    );

    SharedPreferences.getInstance().then((prefs) {
      final key = _hourlyDate ?? _formatDate(time);
      prefs.setString(_hourlyDateKey, key);
      prefs.setString(_hourlyKey, _serializeHourlySteps(_hourlySteps));
      prefs.setString('steps_hourly_$key', _serializeHourlySteps(_hourlySteps));
    });
  }

  void _updateDailyTotals(String dateKey, int stepsToday) {
    _dailyTotals[dateKey] = stepsToday;
    _pruneDailyTotals(dateKey);
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_dailyTotalsKey, jsonEncode(_dailyTotals));
    });
    _emitWeeklySnapshot(DateTime.now());
  }

  void _emitWeeklySnapshot(DateTime now) {
    final dailySteps = _computeLastSevenDays(now);
    final currentWeekSteps = _computeWeekSteps(now);
    final previousWeekSteps = _computeWeekSteps(now, weeksAgo: 1);
    final monthlyHistory = _computeLastThirtyDaysHistory(now);
    final sum = dailySteps.fold<int>(0, (total, value) => total + value);
    final average = dailySteps.isEmpty ? 0.0 : sum / dailySteps.length;
    _weeklyController.add(
      WeeklyStepsSnapshot(
        dailySteps: dailySteps,
        currentWeekSteps: currentWeekSteps,
        previousWeekSteps: previousWeekSteps,
        monthlyHistory: monthlyHistory,
        averageSteps: average,
        lastUpdated: now,
      ),
    );
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _controller.close();
    await _hourlyController.close();
    await _weeklyController.close();
  }
}
