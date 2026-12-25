import 'dart:async';
import 'package:flutter/material.dart';
import '../services/ads.dart';
import '../widgets/theme.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 1300));
    // The consent request may complete after the splash. This never triggers
    // a late app-open ad once the user reaches Home.
    final initialization = Ads.instance.initialize(canPresentConsent: () => mounted);
    try {
      await initialization.timeout(const Duration(seconds: 4));
      if (mounted) await Ads.instance.coldStart(stillOnSplash: () => mounted);
    } catch (_) {}
    await minSplash;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SizedBox.expand(
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color(0xFFF4F9FF), Color(0xFFE0EFFF)]),
            )),
          ),
          const Positioned.fill(child: CustomPaint(painter: _Waves())),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const GlassesMark(size: 130),
              const SizedBox(height: 22),
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Try On ', style: TextStyle(color: ink)),
                  const TextSpan(text: 'Glass', style: TextStyle(color: blue)),
                ]),
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: -1.5),
              ),
              const SizedBox(height: 20),
              const Text('Virtually Try Glasses\nin Real Time',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.5)),
            ]),
          ),
        ],
      ),
    ),
  );
}

class _Waves extends CustomPainter {
  const _Waves();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()..moveTo(0,h*.74)..cubicTo(w*.45,h*.70,w*.52,h*.98,w,h*.82)
      ..lineTo(w,h)..lineTo(0,h)..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFBDDFFF));
    final p2 = Path()..moveTo(0,h*.82)..cubicTo(w*.37,h*.73,w*.65,h*.96,w,h*.88)
      ..lineTo(w,h)..lineTo(0,h)..close();
    canvas.drawPath(p2, Paint()..color = const Color(0xFF66B5FA));
    final p3 = Path()..moveTo(0,h*.89)..cubicTo(w*.36,h*.79,w*.67,h*.98,w,h*.92)
      ..lineTo(w,h)..lineTo(0,h)..close();
    canvas.drawPath(p3, Paint()..shader = const LinearGradient(
      colors: [Color(0xFF179CF6), Color(0xFF0759D8)],
      begin: Alignment.topLeft, end: Alignment.bottomRight,
    ).createShader(Rect.fromLTWH(0,h*.8,w,h*.2)));
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
