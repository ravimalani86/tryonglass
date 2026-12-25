import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:image/image.dart' as img;
import 'package:try_on_glass/models/glasses.dart';
import 'package:try_on_glass/models/group_tryon.dart';
import 'package:try_on_glass/services/face_tracking.dart';
import 'package:try_on_glass/services/group_tracking.dart';
import 'package:try_on_glass/services/photo_service.dart';
import 'package:try_on_glass/screens/preview_screen.dart';
import 'package:try_on_glass/widgets/tryon_view.dart';
import 'package:try_on_glass/widgets/glasses_3d.dart';

FaceObservation person(double x, double y, int? id, {double width = 100}) =>
    FaceObservation(
        FacePose(Offset(x, y), width, 0),
        Rect.fromCenter(
            center: Offset(x, y + 15), width: width, height: width * 1.2),
        trackingId: id);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('ML Kit multi-face mode returns four independent mirrored fits',
      () async {
    const channel = MethodChannel('google_mlkit_face_detector');
    var calls = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'vision#closeFaceDetector') return null;
      calls++;
      final args = Map.of(call.arguments as Map);
      final options = Map.of(args['options'] as Map);
      expect(options['enableContours'], false);
      expect(options['enableTracking'], true);
      return [
        for (int i = 0; i < 6; i++)
          {
            'rect': {
              'left': i * 100.0,
              'top': 20.0,
              'right': i * 100.0 + 85 - i * 4,
              'bottom': 130.0 - i * 4
            },
            'headEulerAngleX': 0.0,
            'headEulerAngleY': 10.0 + i,
            'headEulerAngleZ': 0.0,
            'trackingId': i + 1,
            'landmarks': {
              'leftEye': [i * 100 + 22, 60],
              'rightEye': [i * 100 + 60 - i * 3, 60],
              'noseBase': [i * 100 + 41, 73]
            },
            'contours': {},
          }
      ];
    });
    final tracking = FaceTracking();
    try {
      final list = await tracking.detectAll(
          InputImage.fromFilePath('/test.jpg'), const Size(640, 200),
          mirror: true);
      expect(calls, 1);
      expect(list.length, 4);
      expect(list.map((f) => f.trackingId).toSet(), {1, 2, 3, 4});
      expect(list[0].pose.center.dx, greaterThan(list[1].pose.center.dx));
      expect(list.every((f) => f.pose.yaw < 0 && f.pose.contour.length == 32),
          true);
    } finally {
      await tracking.close();
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  test('four live people keep independent IDs and looks when order changes',
      () {
    final t = MultiFaceTracker();
    t.observe([
      person(360, 100, 4),
      person(120, 100, 2),
      person(20, 100, 1),
      person(240, 100, 3),
      person(500, 100, 5)
    ], Duration.zero);
    final initial = t.sample(Duration.zero);
    expect(initial.length, 4);
    final group = GroupEditor(frames[0])..replaceFaces(initial);
    final id = initial[1].id;
    group.select(id);
    final custom = frames[1].withColors(rim: 0xffd02020, lens: LensTint.rose);
    group.setFrame(custom);
    group.setAdjustment(const Adjustment(scale: 1.2));
    t.observe([
      person(250, 100, 3),
      person(35, 100, 1),
      person(375, 100, 4),
      person(135, 100, 2)
    ], const Duration(milliseconds: 80));
    group.replaceFaces(t.sample(const Duration(milliseconds: 100)));
    expect(group.faces.map((f) => f.id).toList(),
        initial.map((f) => f.id).toList());
    expect(group.styleFor(id).frame, same(custom));
    expect(group.styleFor(id).adjustment.scale, 1.2);
    expect(
        group.looks.where((l) => l.style.frame.id == frames[0].id).length, 3);
    // All frame changes preserve independent manual adjustments.
    group.select(null);
    group.setFrame(frames[3]);
    expect(group.looks.every((l) => l.style.frame.id == frames[3].id), true);
    expect(group.styleFor(id).adjustment.scale, 1.2);
  });

  test('expired/replaced native tracks do not inherit old styles', () {
    final t = MultiFaceTracker();
    t.observe([person(100, 100, 1), person(230, 100, 2)], Duration.zero);
    final group = GroupEditor(frames[0])..replaceFaces(t.sample(Duration.zero));
    final old = group.faces.first.id;
    group.select(old);
    group.setFrame(frames[2]);
    t.observe([person(100, 100, 3), person(235, 100, 2)],
        const Duration(milliseconds: 80));
    group.replaceFaces(t.sample(const Duration(milliseconds: 80)));
    expect(group.faces.length, 2);
    expect(group.faces.any((f) => f.id == old), false);
    expect(group.selectedId, isNull);
    expect(group.looks.every((l) => l.style.frame.id == frames[0].id), true);
    group.replaceFaces(t.sample(const Duration(milliseconds: 600)));
    expect(group.faces, isEmpty);
    t.observe([person(100, 100, 3)], const Duration(milliseconds: 650));
    group.replaceFaces(t.sample(const Duration(milliseconds: 650)));
    expect(group.faces.single.id, isNot(old));
  });

  test('spatial matching also works without native IDs', () {
    final t = MultiFaceTracker();
    t.observe([person(50, 100, null), person(210, 100, null)], Duration.zero);
    final before = t.sample(Duration.zero);
    t.observe([person(215, 100, null), person(58, 100, null)],
        const Duration(milliseconds: 100));
    final after = t.sample(const Duration(milliseconds: 110));
    expect(after.map((f) => f.id).toList(), before.map((f) => f.id).toList());
    expect(after.first.pose.center.dx, lessThan(after.last.pose.center.dx));
  });

  test('capture reassociates all four independent looks by position and scale',
      () {
    final base = List.generate(
        4,
        (i) => GroupFace(
            i + 20, i + 1, FacePose(Offset(70 + i * 130.0, 160), 100, 0)));
    final live = [
      for (final (i, f) in base.indexed)
        FaceLook(f, FaceStyle(frames[i], Adjustment(scale: 1 + i * .05)))
    ];
    final captured = photoFaces(base.reversed
        .map((f) => FacePose(f.pose.center * 2, f.pose.width * 2, 0))
        .toList());
    final matched = captureLooks(live, const Size(520, 320), captured,
        const Size(1040, 640), FaceStyle(frames[4]));
    expect(matched.map((l) => l.style.frame.id),
        frames.take(4).map((f) => f.id).toList().reversed);
    expect(matched.first.style.adjustment.scale, closeTo(1.15, .0001));
    final noMatch = captureLooks(
        live,
        const Size(520, 320),
        photoFaces([const FacePose(Offset(500, 620), 30, 0)]),
        const Size(1040, 640),
        FaceStyle(frames[4]));
    expect(noMatch.single.style.frame.id, frames[4].id);
  });

  late Directory temp;
  Future<TryOnPhoto> fixture() async {
    temp = await Directory.systemTemp.createTemp('group_tryon');
    final source = File('${temp.path}/source.png');
    final pictureRecorder = ui.PictureRecorder();
    Canvas(pictureRecorder).drawColor(Colors.white, BlendMode.src);
    final pic = pictureRecorder.endRecording();
    final image = await pic.toImage(600, 350);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await source.writeAsBytes(bytes.buffer.asUint8List());
    image.dispose();
    pic.dispose();
    final poses = [
      for (int i = 0; i < 4; i++) FacePose(Offset(80 + i * 145.0, 175), 120, 0)
    ];
    return TryOnPhoto(source, const Size(600, 350), poses.first, true,
        detectedFaces: poses);
  }

  test('photo export burns four independent glasses into original-size PNG',
      () async {
    final photo = await fixture();
    try {
      final group = GroupEditor(frames[0])..replaceFaces(photo.groupFaces);
      for (final f in group.faces) {
        group.select(f.id);
        group.setFrame(frames[f.number - 1]);
      }
      final output = await PhotoService.render(
          photo, frames[0], const Adjustment(),
          looks: group.looks, outputDirectory: temp);
      final decoded = img.decodePng(await output.readAsBytes())!;
      expect(decoded.width, 600);
      expect(decoded.height, 350);
      for (final pose in photo.poses) {
        var colored = 0;
        for (int y = 135; y < 215; y++) {
          for (int x = pose.center.dx.toInt() - 58;
              x < pose.center.dx.toInt() + 58;
              x++) {
            final p = decoded.getPixel(x, y);
            if (p.r < 245 || p.g < 245 || p.b < 245) colored++;
          }
        }
        expect(colored, greaterThan(150));
      }
      final uniform = await PhotoService.render(
          photo, frames[0], const Adjustment(),
          outputDirectory: temp);
      final second = img.decodePng(await uniform.readAsBytes())!;
      expect(decoded.getBytes(), isNot(orderedEquals(second.getBytes())));
      expect(await photo.file.exists(), true);
    } finally {
      await temp.delete(recursive: true);
    }
  });

  testWidgets(
      'preview has numbered group overlay and independent person selection',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final photo = (await tester.runAsync(fixture))!;
    addTearDown(() async {
      await temp.delete(recursive: true);
    });
    final looks = photo.uniformLooks(frames[0], const Adjustment());
    looks[1] = FaceLook(looks[1].face, FaceStyle(frames[2]));
    await tester.pumpWidget(MaterialApp(
        home: PreviewScreen(
            photo: photo,
            frame: frames[0],
            adjustment: const Adjustment(),
            initialLooks: looks)));
    expect(find.text('All • 4'), findsOneWidget);
    expect(find.text('Person 2'), findsOneWidget);
    final view = find.byType(TryOnView);
    expect(tester.widget<TryOnView>(view).groupLooks!.length, 4);
    expect(tester.widget<TryOnView>(view).groupLooks![1].style.frame.id,
        frames[2].id);
    await tester.ensureVisible(find.text('Person 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Person 2'));
    await tester.pump();
    expect(tester.widget<TryOnView>(view).selectedFaceId, 2);
    final painter = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is GroupGlassesPainter);
    expect(painter, findsOneWidget);
    await tester.ensureVisible(find.text('All • 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All • 4'));
    await tester.pump();
    expect(tester.widget<TryOnView>(view).selectedFaceId, isNull);
    expect(tester.widget<TryOnView>(view).groupLooks![1].style.frame.id,
        frames[2].id);
  });
}
