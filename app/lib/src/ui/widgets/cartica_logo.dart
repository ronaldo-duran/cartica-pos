import 'package:material_ui/material_ui.dart';

import '../theme/cartica_theme.dart';

/// Isotipo de Cartica, dibujado con los mismos trazos del archivo de la
/// marca (`isotipo.svg` de cartica-online). Asi no hace falta un paquete de
/// SVG (RNF-018-05).
class CarticaLogo extends StatelessWidget {
  const CarticaLogo({this.size = 40, this.color, super.key});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Cartica',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(color ?? CarticaColors.of(context).brand),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    final fill = Paint()..color = color;
    Paint stroke(double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    final rays = stroke(2.6);
    canvas
      ..drawLine(const Offset(14.6, 10.6), const Offset(12.4, 6.3), rays)
      ..drawLine(const Offset(24, 8.6), const Offset(24, 4.1), rays)
      ..drawLine(const Offset(33.4, 10.6), const Offset(35.6, 6.3), rays)
      ..drawPath(
        Path()
          ..moveTo(9, 26.2)
          ..arcToPoint(
            const Offset(39, 26.2),
            radius: const Radius.circular(15),
          )
          ..close(),
        fill,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(5, 27.4, 38, 3.4),
          const Radius.circular(1.7),
        ),
        fill,
      )
      ..drawPath(
        Path()
          ..moveTo(35, 33.6)
          ..relativeCubicTo(-2.2, 3, -5.7, 4.8, -9.4, 4.8)
          ..relativeLineTo(-8.2, 0)
          ..arcToPoint(
            const Offset(17.4, 31.6),
            radius: const Radius.circular(3.4),
          )
          ..relativeLineTo(4.8, 0),
        stroke(3),
      );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}
