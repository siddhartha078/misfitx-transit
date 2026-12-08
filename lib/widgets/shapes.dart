import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme.dart';

/// M3 Expressive "cookie" (9 soft scallops) with centred text or child.
class Cookie extends StatelessWidget {
  final String text;
  final double size;
  final Color? color;
  final double? fontSize;
  final Widget? child;
  const Cookie(this.text, {super.key, this.size = 54, this.color, this.fontSize, this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CookiePainter(color ?? C.ton),
        child: Center(
          child: child ??
              Text(text,
                  maxLines: 1,
                  style: ts(fontSize ?? (text.length > 3 ? size * 0.24 : size * 0.28), w: FontWeight.w500, ls: 0.3)),
        ),
      ),
    );
  }
}

class _CookiePainter extends CustomPainter {
  final Color color;
  _CookiePainter(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path();
    final cx = s.width / 2, cy = s.height / 2, k = s.width / 100;
    for (var i = 0; i <= 360; i += 2) {
      final t = i * math.pi / 180;
      final r = (46 + 4 * math.cos(9 * t)) * k;
      final x = cx + r * math.cos(t), y = cy + r * math.sin(t);
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(_CookiePainter o) => o.color != color;
}

/// Bogie-style wavy progress: amber sine up to [p], then a flat track with an end dot.
class Wave extends StatelessWidget {
  final double p;
  final Color color;
  const Wave({super.key, required this.p, required this.color});
  @override
  Widget build(BuildContext context) => SizedBox(height: 20, width: double.infinity, child: CustomPaint(painter: _WavePainter(p.clamp(0, 1), color)));
}

class _WavePainter extends CustomPainter {
  final double p;
  final Color color;
  _WavePainter(this.p, this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, y0 = s.height / 2, wEnd = math.max(0.0, w * p - 4);
    final stroke = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (wEnd > 4) {
      final path = Path()..moveTo(3, y0);
      for (double x = 3; x <= wEnd; x += 1) {
        path.lineTo(x, y0 + 4.5 * math.sin((x - 3) / 42 * 2 * math.pi));
      }
      canvas.drawPath(path, stroke..color = color);
    }
    final from = math.min(w - 6, wEnd + 12);
    if (from < w - 6) canvas.drawLine(Offset(from, y0), Offset(w - 6, y0), stroke..color = C.ton);
    canvas.drawCircle(Offset(w - 4, y0), 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.p != p || o.color != color;
}

/// The misfit'x mark: a railway track (with sleepers) crossing a dashed bus route.
class XLogo extends StatelessWidget {
  final double size;
  final Color? ink;
  final Color? hole;
  const XLogo({super.key, this.size = 24, this.ink, this.hole});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _XPainter(ink ?? C.onPri, hole ?? C.pri)));
}

class _XPainter extends CustomPainter {
  final Color ink, hole;
  _XPainter(this.ink, this.hole);
  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 24;
    final p = Paint()
      ..color = ink
      ..strokeWidth = 2.2 * k
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    Offset o(double x, double y) => Offset(x * k, y * k);
    canvas.drawLine(o(4, 4), o(20, 20), p);
    canvas.drawLine(o(5.6, 8.4), o(8.4, 5.6), p);
    canvas.drawLine(o(15.6, 18.4), o(18.4, 15.6), p);
    // dashed diagonal
    const dash = 2.4, gap = 2.6;
    final len = math.sqrt(2) * 16;
    for (double d = 0; d < len; d += dash + gap) {
      final a = d / len, b = math.min(len, d + dash) / len;
      canvas.drawLine(o(20 - 16 * a, 4 + 16 * a), o(20 - 16 * b, 4 + 16 * b), p);
    }
    canvas.drawCircle(o(12, 12), 2.8 * k, Paint()..color = ink);
    canvas.drawCircle(o(12, 12), 2.8 * k, Paint()
      ..color = hole
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * k);
  }

  @override
  bool shouldRepaint(_XPainter o) => false;
}
