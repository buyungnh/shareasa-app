import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Titik rute simulasi (koordinat kanvas 360×215 seperti SVG prototipe).
const liveWaypoints = [
  Offset(54, 158),
  Offset(96, 136),
  Offset(168, 112),
  Offset(244, 84),
  Offset(306, 58),
];

/// Peta vektor kota sederhana dengan rute penyaluran & penanda kurir.
///
/// Ini **ilustrasi simulasi**, bukan GPS sungguhan (lihat docs keputusan DON-09).
class LiveMapCanvas extends StatelessWidget {
  const LiveMapCanvas({super.key, required this.step});

  /// 0..4 di sepanjang [liveWaypoints].
  final int step;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LiveMapPainter(step.clamp(0, 4)),
      child: const SizedBox.expand(),
    );
  }
}

class _LiveMapPainter extends CustomPainter {
  _LiveMapPainter(this.step);
  final int step;

  @override
  void paint(Canvas canvas, Size size) {
    // Skala "slice" seperti preserveAspectRatio xMidYMid slice.
    final scale = (size.width / 360) > (size.height / 215) ? size.width / 360 : size.height / 215;
    final dx = (size.width - 360 * scale) / 2;
    final dy = (size.height - 215 * scale) / 2;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final fill = Paint();
    canvas.drawRect(const Rect.fromLTWH(0, 0, 360, 215), fill..color = const Color(0xFFE9F2EC));

    void block(double x, double y, double w, double h, double r, Color c) => canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
          Paint()..color = c,
        );
    block(16, 18, 94, 58, 12, const Color(0xFFD4E8DC));
    block(132, 14, 110, 44, 10, const Color(0xFFF5F1E7));
    block(258, 106, 88, 86, 14, const Color(0xFFD4E8DC));
    block(24, 110, 96, 84, 12, const Color(0xFFF5F1E7));
    block(138, 128, 102, 68, 12, const Color(0xFFF7F4EC));

    void road(Offset a, Offset b, double w) => canvas.drawLine(
          a,
          b,
          Paint()
            ..color = AppColors.white
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round,
        );
    road(const Offset(0, 92), const Offset(360, 72), 11);
    road(const Offset(122, 0), const Offset(132, 215), 9);
    road(const Offset(248, 0), const Offset(236, 215), 8);
    road(const Offset(0, 172), const Offset(360, 154), 7);

    _label(canvas, 'Jl. Terusan Buahbatu', const Offset(148, 72), AppColors.brown600, 8.5);
    _label(canvas, 'Area Posko', const Offset(258, 139), AppColors.sage500, 8);

    // Rute rencana (putus-putus).
    final dash = Paint()
      ..color = AppColors.brown400
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < liveWaypoints.length - 1; i++) {
      _dashed(canvas, liveWaypoints[i], liveWaypoints[i + 1], dash);
    }

    // Rute yang sudah dilalui.
    if (step > 0) {
      final path = Path()..moveTo(liveWaypoints[0].dx, liveWaypoints[0].dy);
      for (var i = 1; i <= step; i++) {
        path.lineTo(liveWaypoints[i].dx, liveWaypoints[i].dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.forest700
          ..strokeWidth = 5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    _pin(canvas, liveWaypoints.first, AppColors.forest700);
    _tag(canvas, 'UMKM Asal', const Rect.fromLTWH(18, 172, 76, 18), AppColors.forest700);
    _pin(canvas, liveWaypoints.last, AppColors.orange500);
    _tag(canvas, 'Titik Penerima', const Rect.fromLTWH(256, 30, 92, 18), AppColors.brown900);

    final pt = liveWaypoints[step];
    canvas.drawCircle(pt, 18, Paint()..color = AppColors.orange500.withValues(alpha: 0.28));
    canvas.drawCircle(pt, 11, Paint()..color = AppColors.forest700);
    canvas.drawCircle(
      pt,
      11,
      Paint()
        ..color = AppColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(pt, 4, Paint()..color = AppColors.orange500);
    canvas.restore();
  }

  void _pin(Canvas c, Offset p, Color color) {
    c.drawCircle(p, 9, Paint()..color = AppColors.white);
    c.drawCircle(
      p,
      9,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    c.drawCircle(p, 3.5, Paint()..color = color);
  }

  void _tag(Canvas c, String text, Rect r, Color bg) {
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)), Paint()..color = bg);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: AppText.family,
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          color: AppColors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
  }

  void _label(Canvas c, String text, Offset at, Color color, double size) {
    TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: AppText.family, fontSize: size, fontWeight: FontWeight.w700, color: color),
      ),
      textDirection: TextDirection.ltr,
    )
      ..layout()
      ..paint(c, at);
  }

  void _dashed(Canvas c, Offset a, Offset b, Paint p) {
    const on = 6.0, off = 5.0;
    final total = (b - a).distance;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      final end = (d + on).clamp(0, total).toDouble();
      c.drawLine(a + dir * d, a + dir * end, p);
      d += on + off;
    }
  }

  @override
  bool shouldRepaint(_LiveMapPainter old) => old.step != step;
}

/// Titik hijau berdenyut "LIVE".
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.active = true});
  final bool active;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? const Color(0xFF4ADE80) : AppColors.orange500;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: widget.active
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.75 * (1 - _c.value)),
                    spreadRadius: 8 * _c.value,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}
