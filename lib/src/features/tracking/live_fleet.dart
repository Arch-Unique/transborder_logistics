import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:transborder_logistics/src/global/services/barrel.dart';
import 'package:transborder_logistics/src/global/ui/ui_barrel.dart';
import 'package:transborder_logistics/src/src_barrel.dart';

/// Where the phone on one trip was last seen.
class LivePosition {
  const LivePosition({
    required this.deliveryId,
    required this.at,
    required this.seen,
    this.driver = "",
    this.waybill = "",
    this.truck = "",
    this.speed,
  });

  /// [offset] is this device's clock minus the server's, in milliseconds.
  factory LivePosition.fromJson(Map json, int offset) => LivePosition(
        deliveryId: (json["deliveryid"] as num).toInt(),
        at: LatLng((json["lat"] as num).toDouble(),
            (json["lng"] as num).toDouble()),
        seen: DateTime.fromMillisecondsSinceEpoch(
            (json["recordedat"] as num).toInt() + offset),
        driver: json["driver"]?.toString() ?? "",
        waybill: json["waybill"]?.toString() ?? "",
        truck: json["truckno"]?.toString() ?? "",
        speed: (json["speed"] as num?)?.toDouble(),
      );

  final int deliveryId;
  final LatLng at;
  final DateTime seen;
  final String driver, waybill, truck;

  /// Metres per second.
  final double? speed;

  Duration get age => DateTime.now().difference(seen);

  /// A phone that stands still reports every two minutes.
  bool get isLive => age < const Duration(minutes: 6);

  String get ago {
    final m = age.inMinutes;
    if (m < 1) return "just now";
    if (m < 60) return "$m min ago";
    if (m < 60 * 24) return "${m ~/ 60} h ago";
    return "${m ~/ (60 * 24)} days ago";
  }

  String get summary {
    final kmh = ((speed ?? 0) * 3.6).round();
    if (!isLive) return "Last seen $ago";
    return kmh >= 5 ? "$kmh km/h, $ago" : "Standing, $ago";
  }
}

/// The lorries on the road. Asks the server only while a map is open.
class LiveFleet extends GetxService {
  final positions = <int, LivePosition>{}.obs;

  /// The path of [trailOf].
  final trail = <LatLng>[].obs;
  final failed = false.obs;
  int? _trailOf;
  int _watchers = 0;
  Timer? _timer;
  bool _busy = false;
  final _api = Get.find<DioApiService>();

  void watch() {
    if (++_watchers > 1) return;
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => refresh());
  }

  void unwatch() {
    if (--_watchers > 0) return;
    _timer?.cancel();
    _timer = null;
  }

  void reset() {
    positions.clear();
    showTrail(null);
  }

  void showTrail(int? deliveryId) {
    _trailOf = deliveryId;
    trail.value = [];
    if (deliveryId != null) _loadTrail();
  }

  Future<void> refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      final res = await _api.get("${AppUrls.trackingURL}/live");
      final data = res.data is Map ? res.data["data"] : null;
      if (data is! Map) {
        failed.value = true;
        return;
      }
      failed.value = false;
      final offset =
          DateTime.now().millisecondsSinceEpoch - (data["now"] as num).toInt();
      positions.value = {
        for (final e in (data["positions"] as List).whereType<Map>())
          (e["deliveryid"] as num).toInt(): LivePosition.fromJson(e, offset),
      };
      if (positions.containsKey(_trailOf)) await _loadTrail();
    } catch (_) {
      failed.value = true;
    } finally {
      _busy = false;
    }
  }

  Future<void> _loadTrail() async {
    final id = _trailOf;
    try {
      final res = await _api.get("${AppUrls.trackingURL}/trip/$id");
      final data = res.data is Map ? res.data["data"] : null;
      // Another trip may have been chosen meanwhile.
      if (data is! List || id != _trailOf) return;
      trail.value = [
        for (final e in data.whereType<Map>())
          LatLng((e["lat"] as num).toDouble(), (e["lng"] as num).toDouble()),
      ];
    } catch (_) {}
  }
}

/// Map layer: the path driven so far, and every lorry, gliding to its newest
/// position instead of jumping.
class LiveLorries extends StatefulWidget {
  const LiveLorries({this.selected, this.onTap, super.key});
  final int? selected;
  final ValueChanged<LivePosition>? onTap;

  @override
  State<LiveLorries> createState() => _LiveLorriesState();
}

class _LiveLorriesState extends State<LiveLorries>
    with SingleTickerProviderStateMixin {
  final fleet = Get.find<LiveFleet>();
  late final _glide = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2500));
  late Worker _worker;
  Map<int, LatLng> _from = {}, _to = {};

  @override
  void initState() {
    super.initState();
    _to = {for (final p in fleet.positions.values) p.deliveryId: p.at};
    _glide.value = 1;
    _worker = ever(fleet.positions, (_) => _move());
    // After this frame: it changes values other widgets are showing.
    WidgetsBinding.instance.addPostFrameCallback((_) => fleet.watch());
  }

  @override
  void dispose() {
    fleet.unwatch();
    _worker.dispose();
    _glide.dispose();
    super.dispose();
  }

  LatLng _now(int id) {
    final to = _to[id]!;
    final from = _from[id] ?? to;
    final t = Curves.easeInOut.transform(_glide.value);
    return LatLng(from.latitude + (to.latitude - from.latitude) * t,
        from.longitude + (to.longitude - from.longitude) * t);
  }

  void _move() {
    if (!mounted) return;
    _from = {for (final id in _to.keys) id: _now(id)};
    _to = {for (final p in fleet.positions.values) p.deliveryId: p.at};
    setState(() {});
    MediaQuery.of(context).disableAnimations
        ? _glide.value = 1
        : _glide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Obx(() => fleet.trail.length < 2
            ? const SizedBox()
            : PolylineLayer(polylines: [
                Polyline(
                  points: fleet.trail.toList(),
                  strokeWidth: 5,
                  color: Brand.indigoDeep,
                  borderStrokeWidth: 2,
                  borderColor: Brand.cotton,
                ),
              ])),
        AnimatedBuilder(
          animation: _glide,
          builder: (context, _) => MarkerLayer(markers: [
            for (final p in fleet.positions.values)
              if (_to.containsKey(p.deliveryId))
                Marker(
                  point: _now(p.deliveryId),
                  width: 150,
                  height: 62,
                  child: _Lorry(
                    p,
                    selected: widget.selected == p.deliveryId,
                    onTap: widget.onTap == null ? null : () => widget.onTap!(p),
                  ),
                ),
          ]),
        ),
      ]);
}

class _Lorry extends StatelessWidget {
  const _Lorry(this.p, {required this.selected, this.onTap});
  final LivePosition p;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: "${p.driver}\n${p.waybill}\n${p.summary}",
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: selected ? 42 : 34,
                height: selected ? 36 : 29,
                decoration: ShapeDecoration(
                  color: p.isLive ? Brand.red : const Color(0xFF6B6F8C),
                  shape: Brand.shape(
                      9, const BorderSide(color: Colors.white, width: 1.5)),
                ),
                child: Icon(Icons.local_shipping,
                    size: selected ? 23 : 19, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Container(
                color: Brand.indigoDeep,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text(
                  p.driver.split(" ").first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: Brand.display,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
