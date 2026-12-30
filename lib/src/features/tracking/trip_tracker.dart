import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/global/model/user.dart';
import 'package:transborder_logistics/src/global/services/barrel.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

enum TrackerState {
  /// No trip is on the road, so nothing is recorded.
  idle,
  sharing,

  /// The driver has not allowed it, or not yet been asked.
  notAllowed,

  /// Location is switched off on the phone.
  switchedOff,
}

/// Whether a new reading is worth keeping: the lorry moved, or it is time for a
/// sign of life while it stands still.
@visibleForTesting
bool worthKeeping({
  required double metres,
  required Duration since,
  required double accuracy,
}) {
  if (accuracy > 200) return false;
  // Standing still, GPS wanders by about its own error.
  final threshold = accuracy > 25 ? accuracy : 25.0;
  return metres >= threshold || since >= const Duration(minutes: 2);
}

/// Reports where a driver's phone is while one of their trips is on the road,
/// and at no other time.
///
/// Positions are kept on the phone until the server has them, so a stretch
/// without network shows up afterwards.
class TripTracker extends GetxService {
  final state = TrackerState.idle.obs;

  static const _queueKey = "trip_positions";
  static const _maxQueue = 5000;

  final _prefs = Get.find<MyPrefService>();
  final _api = Get.find<DioApiService>();
  final _queue = <Map<String, dynamic>>[];
  StreamSubscription<Position>? _stream;
  Timer? _timer;
  Position? _last;
  DateTime _lastAt = DateTime(2000);
  Set<int> _trips = {};
  bool _sending = false;
  bool _starting = false;

  @override
  void onInit() {
    super.onInit();
    try {
      final saved = _prefs.get<String>(_queueKey);
      if (saved != null) {
        _queue.addAll(
            (jsonDecode(saved) as List).cast<Map<String, dynamic>>());
      }
    } catch (e) {
      log("Saved positions could not be read: $e");
    }
  }

  /// Follows the driver's trips: call it whenever the list was loaded.
  Future<void> sync(Iterable<Delivery> trips) async {
    _trips = {
      for (final d in trips)
        if (d.hasStarted && d.isNotDelivered && !d.isCanceled) d.id,
    };
    if (_trips.isEmpty) {
      await _stop();
      state.value = TrackerState.idle;
      await _send();
      return;
    }
    if (_stream == null) await _start(ask: false);
  }

  /// Asks the driver, then starts. For the button on the driver's page.
  Future<void> allow() async {
    if (state.value == TrackerState.switchedOff && !kIsWeb) {
      await Geolocator.openLocationSettings();
      return;
    }
    if (await Geolocator.checkPermission() ==
            LocationPermission.deniedForever &&
        !kIsWeb) {
      await Geolocator.openAppSettings();
      return;
    }
    await _start(ask: true);
  }

  /// Asks before a trip starts, so its first stretch is recorded too.
  Future<void> askPermission() async {
    try {
      if (await Geolocator.checkPermission() == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (e) {
      // A trip can start without it; the driver's page then says so.
      log("Location permission: $e");
    }
  }

  /// Signing out: another driver may use this phone next.
  Future<void> reset() async {
    _trips = {};
    _queue.clear();
    await _prefs.save(_queueKey, null);
    await _stop();
    state.value = TrackerState.idle;
  }

  /// Looks again, for when the driver comes back from the phone's settings.
  Future<void> recheck() async {
    if (_trips.isNotEmpty && _stream == null) await _start(ask: false);
  }

  Future<void> _start({required bool ask}) async {
    if (_stream != null || _starting) return;
    _starting = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        state.value = TrackerState.switchedOff;
        return;
      }
      var allowed = await Geolocator.checkPermission();
      if (ask && allowed == LocationPermission.denied) {
        allowed = await Geolocator.requestPermission();
      }
      if (allowed != LocationPermission.whileInUse &&
          allowed != LocationPermission.always) {
        state.value = TrackerState.notAllowed;
        return;
      }
      // The trips may have ended while the driver was asked.
      if (_trips.isEmpty) return;
      _stream = Geolocator.getPositionStream(locationSettings: _settings())
          .listen(_onPosition, onError: (Object e) async {
        log("Position stream: $e");
        await _stop();
        state.value = TrackerState.switchedOff;
      });
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => _send());
      state.value = TrackerState.sharing;
    } catch (e) {
      log("Tracking could not start: $e");
      state.value = TrackerState.notAllowed;
    } finally {
      _starting = false;
    }
  }

  LocationSettings _settings() {
    if (kIsWeb) {
      return const LocationSettings(accuracy: LocationAccuracy.high);
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        intervalDuration: const Duration(seconds: 10),
        // Keeps working with the screen off, and shows the driver that it does.
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: "Trip on the road",
          notificationText:
              "Transborder Logistics can see where this phone is until the trip ends",
          notificationChannelName: "Trip tracking",
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.automotiveNavigation,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
        pauseLocationUpdatesAutomatically: false,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.high);
  }

  void _onPosition(Position p) {
    final last = _last;
    final now = DateTime.now();
    final metres = last == null
        ? double.infinity
        : Geolocator.distanceBetween(
            last.latitude, last.longitude, p.latitude, p.longitude);
    if (!worthKeeping(
        metres: metres,
        since: now.difference(_lastAt),
        accuracy: p.accuracy)) {
      return;
    }
    _last = p;
    _lastAt = now;
    double? real(double v) => v.isFinite && v >= 0 ? v : null;
    for (final id in _trips) {
      _queue.add({
        "deliveryid": id,
        "lat": p.latitude,
        "lng": p.longitude,
        "accuracy": real(p.accuracy),
        "speed": real(p.speed),
        "heading": real(p.heading),
        "recordedat": p.timestamp.millisecondsSinceEpoch,
      });
    }
    if (_queue.length > _maxQueue) {
      _queue.removeRange(0, _queue.length - _maxQueue);
    }
    unawaited(_save());
    if (metres == double.infinity) unawaited(_send());
  }

  Future<void> _save() async => _prefs.save(_queueKey, jsonEncode(_queue));

  Future<void> _send() async {
    if (_sending) return;
    _sending = true;
    try {
      while (_queue.isNotEmpty) {
        final batch = _queue.take(200).toList();
        final res = await _api
            .post("${AppUrls.trackingURL}/positions", data: {"positions": batch});
        final code = res.statusCode ?? 0;
        // 400: the server will never take this batch, so don't get stuck on it.
        if (!(code >= 200 && code < 300) && code != 400) break;
        _queue.removeWhere(batch.contains);
        await _save();
      }
    } catch (e) {
      log("Positions wait for the next try: $e");
    } finally {
      _sending = false;
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    _timer = null;
    final stream = _stream;
    _stream = null;
    _last = null;
    await stream?.cancel();
  }

  @override
  void onClose() {
    _stop();
    super.onClose();
  }
}
