import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:try_on_glass/models/face_shape.dart';
import 'package:try_on_glass/models/glasses.dart';
import 'package:try_on_glass/services/style_profile.dart';
import 'package:try_on_glass/screens/style_screen.dart';
import 'package:try_on_glass/widgets/glasses_3d.dart';

List<Offset> outline(double ratio, double forehead, double jaw, double chin,
    {double roll = 0}) {
  final levels = [0.0, .10, .24, .48, .76, .88, 1.0];
  final widths = [0.0, .67, forehead, 1.0, jaw, chin, 0.0];
  final points = <Offset>[];
  for (var i = 0; i < levels.length - 1; i++) {
    for (var j = 0; j < 5; j++) {
      final t = j / 5;
      final y = levels[i] + (levels[i + 1] - levels[i]) * t;
      final w = widths[i] + (widths[i + 1] - widths[i]) * t;
      points.add(Offset(w * 100, y * ratio * 200));
    }
  }
  final symmetric = [
    ...points,
    const Offset(0, 0) + Offset(0, ratio * 200),
    ...points.reversed.map((p) => Offset(-p.dx, p.dy))
  ];
  return symmetric
      .map((p) => Offset(p.dx * math.cos(roll) - p.dy * math.sin(roll) + 220,
          p.dx * math.sin(roll) + p.dy * math.cos(roll) + 100))
      .toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Face shape contour geometry', () {
    test('recognizes six representative silhouettes', () {
      expect(FaceShapeEstimator.estimate(outline(1.40, .88, .79, .62)),
          FaceShape.oval);
      expect(FaceShapeEstimator.estimate(outline(1.15, .87, .80, .60)),
          FaceShape.round);
      expect(FaceShapeEstimator.estimate(outline(1.30, .94, .90, .76)),
          FaceShape.square);
      expect(FaceShapeEstimator.estimate(outline(1.39, .96, .69, .51)),
          FaceShape.heart);
      expect(FaceShapeEstimator.estimate(outline(1.40, .75, .70, .48)),
          FaceShape.diamond);
      expect(FaceShapeEstimator.estimate(outline(1.68, .88, .79, .62)),
          FaceShape.oblong);
    });
    test('normalizes camera roll and rejects invalid contour', () {
      expect(
          FaceShapeEstimator.estimate(outline(1.40, .88, .79, .62, roll: -.22),
              rollDegrees: .22 * 180 / math.pi),
          FaceShape.oval);
      expect(FaceShapeEstimator.estimate([const Offset(0, 0)]), isNull);
      expect(
          FaceShapeEstimator.estimate(
              outline(1.4, .88, .79, .62).map((p) => p * .1).toList()),
          isNull);
    });
  });
  group('Offline weekly schedule', () {
    final start = DateTime.utc(2026, 1, 1, 12);
    test('unlocks two designs immediately and every seven days', () {
      for (var week = 1; week <= 8; week++) {
        final s =
            WeeklySchedule(start, start.add(Duration(days: (week - 1) * 7)));
        expect(s.week, week);
        expect(s.available.length, 101 + week * 2);
        expect(s.featured.length, 2);
        expect(s.featured.every((f) => f.unlockWeek == week), true);
        expect(s.isNewDrop, true);
        expect(s.remainingDays, 7);
      }
    });
    test('unlocks at the exact seven-day boundary', () {
      expect(
          WeeklySchedule(start,
                  start.add(const Duration(days: 6, hours: 23, minutes: 59)))
              .week,
          1);
      expect(WeeklySchedule(start, start.add(const Duration(days: 7))).week, 2);
    });
    test('never relocks and rotates honest weekly picks after week eight', () {
      final later = WeeklySchedule(start, start.add(const Duration(days: 56)));
      expect(later.available.length, 117);
      expect(later.isNewDrop, false);
      expect(later.featuredWeek, 1);
      expect(
          WeeklySchedule(start, start.subtract(const Duration(days: 7)),
                  previousWeek: 5)
              .available
              .length,
          111);
    });
  });
  test('recommendations match face shape, preference and unlocked inventory',
      () {
    final available =
        WeeklySchedule(DateTime.utc(2026), DateTime.utc(2026)).available;
    final round = recommendFrames(FaceShape.round, available);
    final square = recommendFrames(FaceShape.square, available);
    expect(round.first.modelId, 'classic_black');
    expect(square.first.modelId, 'soft_round');
    expect(round.every((f) => f.unlockWeek <= 1), true);
    expect(
        recommendFrames(FaceShape.round, available,
                preferredCategory: FrameCategory.aviators)
            .every((f) => f.category == FrameCategory.aviators),
        true);
  });
  test(
      'all sixteen new variants have PNG thumbnails and real 3D material rendering',
      () async {
    expect(weeklyFrames.length, 16);
    expect(allFrames.map((f) => f.id).toSet().length, 117);
    Future<List<int>> render(GlassesFrame frame) async {
      final r = ui.PictureRecorder();
      drawGlasses3D(Canvas(r),
          const FacePose(Offset(120, 90), 190, 0, yaw: .3, pitch: .1), frame);
      final p = r.endRecording();
      final image = await p.toImage(240, 180);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      p.dispose();
      return data!.buffer.asUint8List();
    }

    for (final frame in weeklyFrames) {
      expect((await rootBundle.load(frame.asset)).lengthInBytes,
          greaterThan(1000));
      final variant = await render(frame);
      final original =
          await render(frames.firstWhere((f) => f.id == frame.modelId));
      expect(variant, isNot(orderedEquals(original)), reason: frame.id);
    }
  });
  test('profile saves locally and survives reload, then clears', () async {
    SharedPreferences.setMockInitialValues({});
    final profile = StyleProfile.instance;
    await profile.load();
    await profile.save(FaceShape.round, FrameCategory.eyeglasses);
    await profile.load();
    expect(profile.shape, FaceShape.round);
    expect(profile.category, FrameCategory.eyeglasses);
    expect(
        profile.recommended
            .every((f) => f.category == FrameCategory.eyeglasses),
        true);
    await profile.clear();
    await profile.load();
    expect(profile.shape, isNull);
    expect(profile.recommended, isEmpty);
  });
  testWidgets('manual style profile exposes personalized recommendations',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await StyleProfile.instance.load();
    await tester.pumpWidget(const MaterialApp(home: StyleScreen()));
    expect(find.text('Scan Face'), findsOneWidget);
    expect(find.text('Use Photo'), findsOneWidget);
    await tester.tap(find.text('Choose shape manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Square'));
    await tester.pumpAndSettle();
    expect(find.text('Square face'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Recommended for you'), 200);
    expect(find.text('Recommended for you'), findsOneWidget);
  });
}
