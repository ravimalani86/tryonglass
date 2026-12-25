import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:try_on_glass/models/glasses.dart';
import 'package:try_on_glass/widgets/tryon_view.dart';
import 'package:try_on_glass/widgets/glasses_3d.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Face fitting', () {
    test('uses eye midpoint and interpupillary distance', () {
      final pose =
          FacePose.fromEyes(const Offset(220, 100), const Offset(120, 100));
      expect(pose.center, const Offset(170, 100));
      expect(pose.width, closeTo(229, .001));
      expect(pose.rotation, closeTo(0, .001));
    });
    test('supports head roll and reversed landmark order', () {
      final pose =
          FacePose.fromEyes(const Offset(175, 175), const Offset(100, 100));
      expect(pose.rotation, closeTo(math.pi / 4, .001));
      expect(pose.center, const Offset(137.5, 137.5));
    });
    test('applies manual position, scale and rotation', () {
      const pose = FacePose(Offset(100, 200), 200, 0);
      final next = pose
          .adjusted(const Adjustment(scale: 1.2, x: .15, y: -.1, rotation: 30));
      expect(next.center, const Offset(130, 180));
      expect(next.width, closeTo(240, .001));
      expect(next.rotation, closeTo(math.pi / 6, .001));
    });
    test('default adjustment is identity', () {
      const pose = FacePose(Offset(100, 150), 200, .12);
      final next = pose.adjusted(const Adjustment());
      expect(next.center, pose.center);
      expect(next.width, pose.width);
      expect(next.rotation, pose.rotation);
    });
    test('tracking smooths jitter', () {
      const a = FacePose(Offset(100, 100), 200, 0);
      const b = FacePose(Offset(140, 120), 220, .2);
      final next = a.smoothTo(b, .5);
      expect(next.center, const Offset(120, 110));
      expect(next.width, 210);
      expect(next.rotation, closeTo(.1, .0001));
    });
  });

  group('3D AR pose and rendering', () {
    test('yaw compensates measured eye distance', () {
      final frontal =
          FacePose.fromEyes(const Offset(100, 100), const Offset(200, 100));
      final angled = FacePose.fromEyes(
          const Offset(125, 100), const Offset(175, 100),
          yaw: math.pi / 3);
      expect(angled.width, closeTo(frontal.width * .5 / .55, .01));
      expect(angled.yaw, math.pi / 3);
    });
    test('yaw and pitch survive smoothing and manual adjustments', () {
      const a = FacePose(Offset(100, 100), 200, 0);
      const b = FacePose(Offset(100, 100), 200, 0, yaw: .6, pitch: -.4);
      final p = a
          .smoothTo(b, .5)
          .adjusted(const Adjustment(scale: 1.2, rotation: 10));
      expect(p.yaw, closeTo(.3, .001));
      expect(p.pitch, closeTo(-.2, .001));
      expect(p.width, 240);
    });
    test('perspective projection changes depth, width and pitch', () {
      const front = FacePose(Offset(100, 100), 200, 0);
      const rotated = FacePose(Offset(100, 100), 200, 0, yaw: .6, pitch: .3);
      const left = MeshPoint(-.4, 0, 0), right = MeshPoint(.4, 0, 0);
      expect(projectGlassesPoint(left, front).offset, const Offset(20, 100));
      final l = projectGlassesPoint(left, rotated),
          r = projectGlassesPoint(right, rotated);
      expect(l.depth, greaterThan(r.depth));
      expect((r.offset - l.offset).distance, lessThan(160));
      expect(projectGlassesPoint(const MeshPoint(0, 0, -.5), rotated).offset.dy,
          greaterThan(100));
    });
    test('all five meshes render and change with head pose', () async {
      Future<Uint8List> render(GlassesFrame frame, double yaw) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        drawGlasses3D(
            canvas, FacePose(const Offset(120, 90), 190, 0, yaw: yaw), frame);
        final picture = recorder.endRecording();
        final image = await picture.toImage(240, 180);
        final bytes =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        picture.dispose();
        return bytes!.buffer.asUint8List();
      }

      for (final frame in frames) {
        final front = await render(frame, 0);
        final side = await render(frame, .65);
        final nonTransparent =
            List.generate(front.length ~/ 4, (i) => front[i * 4 + 3])
                .where((a) => a > 0)
                .length;
        expect(nonTransparent, greaterThan(800), reason: frame.name);
        expect(front, isNot(orderedEquals(side)), reason: frame.name);
      }
    });
  });

  test('catalog includes all five original assets', () async {
    expect(frames.length, 5);
    expect(frames.map((f) => f.id).toSet().length, 5);
    expect(
        frames.where((f) => f.category == FrameCategory.sunglasses).length, 2);
    expect(
        frames.where((f) => f.category == FrameCategory.eyeglasses).length, 2);
    expect(frames.where((f) => f.category == FrameCategory.aviators).length, 1);
    for (final frame in frames) {
      expect((await rootBundle.load(frame.asset)).lengthInBytes,
          greaterThan(1000));
    }
  });

  testWidgets('overlay aligns centrally in a letterboxed photo',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Center(
      child: SizedBox(
        width: 300,
        height: 500,
        child: TryOnView(
          image: const ColoredBox(color: Colors.white),
          sourceSize: const Size(600, 800),
          pose: const FacePose(Offset(300, 400), 200, 0),
          frame: frames.first,
          adjustment: const Adjustment(),
        ),
      ),
    )));
    await tester.pumpAndSettle();
    final overlay = find.byWidgetPredicate((widget) =>
        widget is CustomPaint && widget.painter is Glasses3DPainter);
    expect(overlay, findsOneWidget);
    final painter =
        (tester.widget<CustomPaint>(overlay).painter as Glasses3DPainter);
    expect(painter.source.center, const Offset(300, 400));
    expect(painter.destination.center, const Offset(150, 250));
    expect(painter.destination.width / painter.source.width, .5);
    expect(painter.pose.width, 200);
  });

  testWidgets('camera overlay is hidden when no face is detected',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Center(
      child: SizedBox(
        width: 300,
        height: 400,
        child: TryOnView(
          image: const ColoredBox(color: Colors.white),
          sourceSize: const Size(300, 400),
          pose: null,
          frame: frames.first,
          adjustment: const Adjustment(),
        ),
      ),
    )));
    expect(
        find.byWidgetPredicate((widget) =>
            widget is CustomPaint && widget.painter is Glasses3DPainter),
        findsNothing);
  });
}
