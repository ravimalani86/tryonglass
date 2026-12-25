import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:try_on_glass/services/face_tracking.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:try_on_glass/models/glasses.dart';
import 'package:try_on_glass/services/ar_fit.dart';
import 'package:try_on_glass/widgets/glasses_3d.dart';
import 'package:try_on_glass/widgets/tryon_view.dart';

List<Offset> oval(Offset center, double rx, double ry) => [
      for (int i = 0; i < 36; i++)
        center +
            Offset(rx * math.cos(i * math.pi / 18),
                ry * math.sin(i * math.pi / 18)),
    ];

void main() {
  test('fit combines eyes, bridge and face width and handles missing landmarks',
      () {
    const bounds = Rect.fromLTWH(50, 30, 200, 260);
    final outline = oval(bounds.center, 100, 130);
    final fit = fitFace(
        bounds: bounds,
        yaw: .2,
        pitch: .1,
        roll: 0,
        eyeA: const Offset(100, 130),
        eyeB: const Offset(190, 130),
        nose: const Offset(159, 140),
        contour: outline)!;
    expect(fit.center.dx, greaterThan(145));
    expect(fit.center.dx, lessThan(159));
    expect(fit.center.dy, 130);
    expect(fit.width, inInclusiveRange(185, 265));
    expect(fit.yaw, .2);
    expect(fit.contour.length, 36);
    expect(fit.adjusted(const Adjustment(scale: 1.1, x: .1)).contour,
        same(fit.contour));
    final fallback = fitFace(bounds: bounds, yaw: 1, pitch: .2, roll: .1)!;
    expect(fallback.width.isFinite, true);
    expect(fallback.width, lessThan(310));
    expect(
        fitFace(
            bounds: const Rect.fromLTWH(0, 0, 10, 10),
            yaw: 0,
            pitch: 0,
            roll: 0),
        isNull);
  });

  test('light estimates brightness and mirrored direction', () {
    const box = Rect.fromLTWH(0, 0, 100, 100);
    final l = estimateSceneLight(box, (p) => p.dx < 50 ? .2 : .8);
    final r = estimateSceneLight(box, (p) => p.dx < 50 ? .8 : .2);
    expect(l.brightness, closeTo(.5, .001));
    expect(l.direction, greaterThan(.8));
    expect(r.direction, closeTo(-l.direction, .001));
    expect(estimateSceneLight(box, (_) => .1).brightness, closeTo(.1, .001));
  });

  test('camera luminance uses correct rotation, mirror and padded row stride',
      () {
    // 4x2 image; two padding bytes follow each row.
    // ignore: deprecated_member_use
    final image = CameraImage.fromPlatformData({
      'format': 35,
      'width': 4,
      'height': 2,
      'planes': [
        {
          'bytes': Uint8List.fromList(
              [16, 40, 70, 100, 0, 0, 130, 160, 200, 235, 0, 0]),
          'bytesPerRow': 6,
          'bytesPerPixel': 1
        }
      ],
    });
    double y(Offset p, int rotation, bool mirror) =>
        FaceTracking.cameraLuminance(image, p, rotation, mirror);
    expect(y(const Offset(0, 0), 0, false), 0);
    expect(y(const Offset(0, 0), 0, true), closeTo((100 - 16) / 219, .001));
    expect(y(const Offset(0, 0), 90, false), closeTo((130 - 16) / 219, .001));
    expect(y(const Offset(0, 0), 90, true), 0);
    expect(y(const Offset(0, 0), 180, false), 1);
    expect(y(const Offset(0, 0), 270, false), closeTo((100 - 16) / 219, .001));
  });

  test('filter reduces jitter, responds to movement and expires stale faces',
      () {
    final tracker = AdaptivePoseTracker();
    FacePose p(double x) => FacePose(Offset(x, 100), 200, 0);
    tracker.observe(p(100), Duration.zero);
    expect(tracker.sample(Duration.zero)!.center.dx, 100);
    tracker.observe(p(103), const Duration(milliseconds: 80));
    final small = tracker.sample(const Duration(milliseconds: 90))!;
    expect(small.center.dx, inExclusiveRange(100, 103));
    tracker.observe(p(145), const Duration(milliseconds: 160));
    final moved = tracker.sample(const Duration(milliseconds: 200))!;
    expect(moved.center.dx, greaterThan(130));
    tracker.observe(null, const Duration(milliseconds: 250));
    expect(tracker.sample(const Duration(milliseconds: 611)), isNull);
    tracker.observe(p(250), const Duration(milliseconds: 700));
    expect(tracker.sample(const Duration(milliseconds: 701))!.center.dx, 250);
    tracker.reset();
    expect(tracker.sample(const Duration(milliseconds: 702)), isNull);
  });

  test('roll interpolates across angle wrap, not the long way', () {
    const a = FacePose(Offset.zero, 200, 3.13);
    const b = FacePose(Offset.zero, 200, -3.13);
    expect(a.smoothTo(b, .5).rotation.abs(), closeTo(math.pi, .02));
  });

  test('silhouette clips rear temples, lighting changes render', () async {
    const center = Offset(170, 150);
    final contour = oval(center, 155, 130);
    final pose = FacePose(center, 180, 0, yaw: .7, contour: contour);
    final mask = faceSilhouette(pose)!;
    expect(mask.contains(center), true);
    expect(mask.contains(Offset.zero), false);
    final ear =
        projectGlassesPoint(const MeshPoint(-.44, -.005, -.52), pose).offset;
    expect(mask.contains(ear), true);
    Future<List<int>> render(FacePose p) async {
      final recorder = ui.PictureRecorder();
      drawGlasses3D(Canvas(recorder), p, frames.first);
      final picture = recorder.endRecording();
      final image = await picture.toImage(340, 300);
      final data =
          (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final bytes = data.buffer.asUint8List().toList();
      image.dispose();
      picture.dispose();
      return bytes;
    }

    final clipped = await render(pose);
    final unmasked = await render(const FacePose(center, 180, 0, yaw: .7));
    int alphaNear(List<int> data, Offset p) {
      var sum = 0;
      for (var y = p.dy.round() - 5; y <= p.dy.round() + 5; y++) {
        for (var x = p.dx.round() - 5; x <= p.dx.round() + 5; x++) {
          sum += data[(y * 340 + x) * 4 + 3];
        }
      }
      return sum;
    }

    expect(alphaNear(clipped, ear), lessThan(alphaNear(unmasked, ear)));
    final dark = await render(FacePose(center, 180, 0,
        yaw: .7,
        contour: contour,
        light: const SceneLight(brightness: .1, direction: -.7)));
    expect(clipped, isNot(orderedEquals(dark)));
  });

  testWidgets('preview crop and detector coordinates remain aligned',
      (tester) async {
    final pose = ValueNotifier<FacePose?>(null);
    addTearDown(pose.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: SizedBox(
      width: 300,
      height: 500,
      child: TryOnView(
          image: const ColoredBox(color: Colors.white),
          sourceSize: const Size(480, 640),
          previewSize: const Size(720, 1280),
          pose: null,
          livePose: pose,
          frame: frames.first,
          adjustment: const Adjustment(),
          fit: BoxFit.cover),
    ))));
    final overlay = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is Glasses3DPainter);
    expect(overlay, findsNothing);
    pose.value = const FacePose(Offset(240, 320), 180, 0);
    await tester.pump();
    final paint =
        tester.widget<CustomPaint>(overlay).painter as Glasses3DPainter;
    expect(paint.source.center, const Offset(240, 320));
    expect(paint.destination.center, const Offset(150, 250));
    expect(paint.source.width / paint.source.height, closeTo(.6, .001));
    pose.value = null;
    await tester.pump();
    expect(overlay, findsNothing);
  });
}
