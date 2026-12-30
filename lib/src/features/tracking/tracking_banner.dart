import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:transborder_logistics/src/features/tracking/trip_tracker.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';

/// Tells the driver whether the office can see this phone, and fixes it when
/// it can't.
class TrackingBanner extends StatefulWidget {
  const TrackingBanner({super.key});

  @override
  State<TrackingBanner> createState() => _TrackingBannerState();
}

class _TrackingBannerState extends State<TrackingBanner> {
  final tracker = Get.find<TripTracker>();
  late final _life = AppLifecycleListener(onResume: tracker.recheck);

  @override
  void initState() {
    super.initState();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final (text, action) = switch (tracker.state.value) {
          TrackerState.idle => ("", ""),
          TrackerState.sharing => (
              "The office can see this phone until your trip ends. Keep the app open in the background.",
              ""
            ),
          TrackerState.notAllowed => (
              "Your trip is on the road, but the office can't see where you are.",
              "Share my location"
            ),
          TrackerState.switchedOff => (
              "Location is off on this phone, so the office can't see your trip.",
              "Turn it on"
            ),
        };
        if (text.isEmpty) return const SizedBox();
        final ok = action.isEmpty;
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: ShapeDecoration(
            color: ok ? Brand.indigo : Brand.red,
            shape: Brand.shape(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(ok ? Icons.gps_fixed : Icons.gps_off,
                    size: 20, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text,
                      style:
                          const TextStyle(fontSize: 14, color: Colors.white)),
                ),
              ]),
              if (!ok)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 30),
                  child: FilledButton(
                    onPressed: tracker.allow,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Brand.ink,
                      minimumSize: const Size(0, 46),
                      shape: Brand.shape(8),
                    ),
                    child: Text(action),
                  ),
                ),
            ],
          ),
        );
      });
}
