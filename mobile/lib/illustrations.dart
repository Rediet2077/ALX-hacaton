import 'package:flutter/material.dart';
import 'package:adera_mobile/theme.dart';

/// Simple flat illustrations drawn in code, so no image files are needed.
class _Painter extends CustomPainter {
  _Painter(this.draw);
  final void Function(Canvas, Size) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

Paint _fill(Color c) => Paint()..color = c;

Widget _canvas(double w, double h, void Function(Canvas, Size) d) => SizedBox(width: w, height: h, child: CustomPaint(painter: _Painter(d)));

/// The Adera person mark: purple head and shoulders, terracotta face.
Widget aderaLogo({double size = 96}) => _canvas(size, size, (c, s) {
      final w = s.width;
      c.drawCircle(Offset(w / 2, w * .36), w * .30, _fill(Palette.purple));
      c.drawOval(Rect.fromCenter(center: Offset(w / 2, w * .40), width: w * .30, height: w * .38), _fill(Palette.terracotta));
      c.drawArc(Rect.fromLTWH(w * .18, w * .62, w * .64, w * .60), 3.14159, 3.14159, true, _fill(Palette.purple));
    });

void _shadow(Canvas c, Size s) =>
    c.drawOval(Rect.fromCenter(center: Offset(s.width / 2, s.height - 8), width: s.width * .9, height: 16), _fill(const Color(0xFFDDD3EE)));

/// An open arched doorway: support is there if you want it.
Widget archIllustration({double size = 150}) => _canvas(size, size * .8, (c, s) {
      _shadow(c, s);
      final w = s.width;
      final left = w * .38, right = w * .78, top = s.height * .12, bottom = s.height - 10;
      final outer = Path()
        ..moveTo(left, bottom)
        ..lineTo(left, top + (right - left) / 2)
        ..arcToPoint(Offset(right, top + (right - left) / 2), radius: Radius.circular((right - left) / 2))
        ..lineTo(right, bottom)
        ..close();
      c.drawPath(outer, _fill(Palette.purple));
      final inset = (right - left) * .22;
      final inner = Path()
        ..moveTo(left + inset, bottom)
        ..lineTo(left + inset, top + (right - left) / 2)
        ..arcToPoint(Offset(right - inset, top + (right - left) / 2), radius: Radius.circular((right - left) / 2 - inset))
        ..lineTo(right - inset, bottom)
        ..close();
      c.drawPath(inner, _fill(Palette.cream));
      c.drawCircle(Offset(w * .22, s.height * .36), 11, _fill(Palette.terracotta));
    });

Widget lockIllustration({double size = 150}) => _canvas(size, size * .8, (c, s) {
      _shadow(c, s);
      final cx = s.width / 2;
      final body = RRect.fromRectAndRadius(Rect.fromLTWH(cx - 42, s.height * .38, 84, s.height * .52), const Radius.circular(12));
      final shackle = Paint()
        ..color = Palette.teal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9;
      c.drawArc(Rect.fromLTWH(cx - 26, s.height * .08, 52, 62), 3.14159, 3.14159, false, shackle);
      c.drawLine(Offset(cx - 26, s.height * .08 + 31), Offset(cx - 26, s.height * .40), shackle);
      c.drawLine(Offset(cx + 26, s.height * .08 + 31), Offset(cx + 26, s.height * .40), shackle);
      c.drawRRect(body, _fill(Palette.purple));
      c.drawCircle(Offset(cx, s.height * .58), 9, _fill(Colors.white));
      c.drawRect(Rect.fromLTWH(cx - 3.5, s.height * .60, 7, 16), _fill(Colors.white));
    });

/// Two people, connected only by what she chooses.
Widget choiceIllustration({double size = 150}) => _canvas(size, size * .8, (c, s) {
      _shadow(c, s);
      final y = s.height * .32;
      final a = Offset(s.width * .30, y), b = Offset(s.width * .70, y);
      c.drawCircle(a, 22, _fill(Palette.purple));
      c.drawCircle(b, 22, _fill(Palette.teal));
      c.drawCircle(Offset(s.width / 2, y), 3, _fill(Palette.terracotta));
      final dash = Paint()
        ..color = Palette.terracotta
        ..strokeWidth = 3;
      for (final x in [a.dx, b.dx]) {
        for (var i = 0; i < 4; i++) {
          final y0 = y + 28 + i * 12.0;
          c.drawLine(Offset(x, y0), Offset(x, y0 + 6), dash);
        }
      }
    });
