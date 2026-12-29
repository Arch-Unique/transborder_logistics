import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/colors.dart';

/// The TBL look. Everything here comes from the company itself: the angled cuts
/// of the logo, the paper waybill with its rubber stamps, and the road.
abstract class Brand {
  static const red = Color(0xFFCF2233); // logo
  static const blue = Color(0xFF0B5C92); // logo
  static const indigoDeep = Color(0xFF0A0F2C);
  static const indigo = Color(0xFF10163F);
  static const cotton = Color(0xFFF4EFE3); // waybill paper
  static const ink = Color(0xFF171C3D);
  static const inkSoft = Color(0xFF565B7D);
  static const amber = Color(0xFFC98200);
  static const sky = Color(0xFF3E9BDC);
  static const leaf = Color(0xFF17A673);

  /// Condensed lettering, as on lorry doors and road signs.
  static const display = 'BarlowCondensed';

  /// Two opposite corners cut, like the ends of the strokes in the logo.
  static BorderRadius cut(double size) => BorderRadius.only(
        topRight: Radius.circular(size),
        bottomLeft: Radius.circular(size),
      );

  static OutlinedBorder shape(double size, [BorderSide side = BorderSide.none]) =>
      BeveledRectangleBorder(borderRadius: cut(size), side: side);
}

/// A waybill, facility or plate code.
class CodeText extends StatelessWidget {
  const CodeText(this.code, {this.size = 17, this.color, super.key});
  final String code;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        code,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: Brand.display,
          fontWeight: FontWeight.w600,
          fontSize: size,
          letterSpacing: 0.6,
          height: 1.2,
          color: color,
        ),
      );
}

/// A status, stamped on by hand.
class Stamp extends StatelessWidget {
  const Stamp(this.label, this.color, {this.size = 12, super.key});
  final String label;
  final Color color;
  final double size;

  static Color colorOf(String status) => switch (status.toLowerCase()) {
        'new' || 'pending' || 'trip ended' || 'trip_ended' => Brand.amber,
        'track' || 'in progress' || 'on the road' => Brand.sky,
        'completed' || 'available' || 'active' || 'closed' => Brand.leaf,
        _ => Brand.red,
      };

  static String wordFor(String status) => switch (status.toLowerCase()) {
        'new' => 'Not started',
        'track' || 'in progress' => 'On the road',
        'trip_ended' => 'Trip ended',
        _ => status,
      };

  factory Stamp.status(String status, {double size = 12}) {
    final color = colorOf(status);
    return Stamp(
      wordFor(status),
      // Darker ink on light pages, so it can be read.
      AppColors.appService.isDarkMode.value
          ? color
          : Color.lerp(color, Colors.black, 0.3)!,
      size: size,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.03,
      child: Container(
        padding: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: size * 0.6, vertical: 1),
          decoration: BoxDecoration(
            border: Border.all(color: color.withValues(alpha: 0.55), width: 0.8),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            style: TextStyle(
              fontFamily: Brand.display,
              fontWeight: FontWeight.w700,
              fontSize: size + 1,
              letterSpacing: 1,
              height: 1.25,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// The hexagon of the logo, repeated as a woven pattern.
class HexWeave extends CustomPainter {
  const HexWeave(this.color, {this.size = 46});
  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size area) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final w = size * math.sqrt(3);
    final h = size * 1.5;
    canvas.clipRect(Offset.zero & area);
    var row = 0;
    for (var y = 0.0; y < area.height + size; y += h, row++) {
      for (var x = row.isOdd ? w / 2 : 0.0; x < area.width + w; x += w) {
        for (final r in [size * 0.86, size * 0.52, size * 0.2]) {
          final path = Path();
          for (var i = 0; i < 6; i++) {
            final a = math.pi / 6 + i * math.pi / 3;
            final p = Offset(x + r * math.cos(a), y + r * math.sin(a));
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path..close(), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(HexWeave old) => old.color != color || old.size != size;
}

/// A sheet of waybill paper with torn-off perforations along both sides.
class PaperTicket extends StatelessWidget {
  const PaperTicket({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const _Perforated(),
        child: Container(
          width: double.infinity,
          color: Brand.cotton,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          child: child,
        ),
      );
}

class _Perforated extends CustomClipper<Path> {
  const _Perforated();
  static const _r = 5.0, _gap = 9.0;

  @override
  Path getClip(Size size) {
    final holes = Path();
    final n = (size.height / (_r * 2 + _gap)).floor();
    final step = size.height / n;
    for (var i = 0; i < n; i++) {
      final y = step * (i + 0.5);
      holes.addOval(Rect.fromCircle(center: Offset(0, y), radius: _r));
      holes.addOval(Rect.fromCircle(center: Offset(size.width, y), radius: _r));
    }
    return Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      holes,
    );
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// A stretch of road with a stop on it. Stacked, they make the side menu and
/// the route of a trip.
class RoadStop extends StatelessWidget {
  const RoadStop({
    this.here = false,
    this.passed = false,
    this.stop = true,
    this.start = false,
    this.end = false,
    this.road = const Color(0xFF05081C),
    super.key,
  });

  /// The lorry is at this stop.
  final bool here;
  final bool passed;

  /// False draws road only, as behind a heading.
  final bool stop;
  final bool start, end;
  final Color road;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 34,
        child: CustomPaint(
          painter: _RoadPainter(this),
          child: here
              ? const Center(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: Brand.red,
                      shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.only(
                          topRight: Radius.circular(8),
                          bottomLeft: Radius.circular(8),
                        ),
                      ),
                    ),
                    child: SizedBox(
                      width: 32,
                      height: 28,
                      child: Icon(Icons.local_shipping,
                          size: 18, color: Colors.white),
                    ),
                  ),
                )
              : null,
        ),
      );
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.s);
  final RoadStop s;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final mid = size.height / 2;
    final top = s.start ? mid : 0.0;
    final bottom = s.end ? mid : size.height;
    canvas.drawRect(
      Rect.fromLTRB(x - 8, top, x + 8, bottom),
      Paint()..color = s.road,
    );
    final dash = Paint()
      ..color = const Color(0xFFF2C14E)
      ..strokeWidth = 2;
    for (var y = top + 3; y < bottom; y += 13) {
      canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 6, bottom)), dash);
    }
    if (!s.stop || s.here) return;
    final c = Offset(x, mid);
    canvas.drawCircle(c, 7, Paint()..color = s.road);
    canvas.drawCircle(
        c, 5, Paint()..color = s.passed ? Brand.leaf : Brand.cotton);
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.s.here != s.here || old.s.passed != s.passed;
}
