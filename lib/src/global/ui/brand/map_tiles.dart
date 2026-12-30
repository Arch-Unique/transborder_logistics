import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// The background of every map.
///
/// openstreetmap.org often does not answer from Nigerian networks and left grey
/// squares, so openstreetmap.fr comes first and the other is the backup.
class MapTiles extends StatelessWidget {
  const MapTiles({this.plain = false, super.key});

  /// The plainer style of openstreetmap.org.
  final bool plain;

  static const _fr = 'https://a.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png';
  static const _org = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  @override
  Widget build(BuildContext context) => TileLayer(
        key: ValueKey(plain),
        urlTemplate: plain ? _org : _fr,
        fallbackUrl: plain ? _fr : _org,
        userAgentPackageName: 'com.transborder.logistics',
        // A tile that can't be loaded stays grey; it is no error.
        tileProvider: NetworkTileProvider(silenceExceptions: true),
        maxZoom: 19,
      );
}

/// Required by the licence of the map.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key});

  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.bottomRight,
        child: ColoredBox(
          color: Color(0xCCFFFFFF),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              "\u00A9 OpenStreetMap contributors",
              style: TextStyle(fontSize: 11, color: Color(0xFF171C3D)),
            ),
          ),
        ),
      );
}
