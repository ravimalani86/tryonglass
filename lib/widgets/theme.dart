import 'package:flutter/material.dart';

const blue = Color(0xFF0759E7);
const ink = Color(0xFF142033);
const background = Color(0xFFF1F6FC);

ThemeData appTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.light),
  scaffoldBackgroundColor: background,
  appBarTheme: const AppBarTheme(
    backgroundColor: background,
    foregroundColor: ink,
    centerTitle: true,
    elevation: 0,
    surfaceTintColor: Colors.transparent,
    titleTextStyle: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 19),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: blue, foregroundColor: Colors.white,
      minimumSize: const Size(0, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: blue, side: const BorderSide(color: blue),
      minimumSize: const Size(0, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  ),
  sliderTheme: const SliderThemeData(activeTrackColor: blue, thumbColor: blue),
  textTheme: const TextTheme(bodyMedium: TextStyle(color: ink), bodyLarge: TextStyle(color: ink)),
);

class GlassesMark extends StatelessWidget {
  final double size;
  const GlassesMark({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size, height: size * .48, child: CustomPaint(painter: _GlassesMarkPainter()),
  );
}

class _GlassesMarkPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final paint = Paint()
      ..color = blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .045
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final w = s.width, h = s.height;
    final left = Path()..moveTo(w*.03,h*.25)
      ..cubicTo(w*.15,h*.13,w*.36,h*.09,w*.45,h*.28)
      ..cubicTo(w*.47,h*.38,w*.43,h*.87,w*.26,h*.90)
      ..cubicTo(w*.10,h*.93,w*.07,h*.66,w*.03,h*.25);
    final right = Path()..moveTo(w*.97,h*.25)
      ..cubicTo(w*.85,h*.13,w*.64,h*.09,w*.55,h*.28)
      ..cubicTo(w*.53,h*.38,w*.57,h*.87,w*.74,h*.90)
      ..cubicTo(w*.90,h*.93,w*.93,h*.66,w*.97,h*.25);
    c.drawPath(left,paint); c.drawPath(right,paint);
    c.drawPath(Path()..moveTo(w*.45,h*.35)..quadraticBezierTo(w*.5,h*.21,w*.55,h*.35),paint);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

BoxDecoration whiteCard({double radius = 17}) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: const Color(0xFFE1EAF5)),
  boxShadow: const [BoxShadow(blurRadius: 9, offset: Offset(0, 2), color: Color(0x0E1A335B))],
);

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}
