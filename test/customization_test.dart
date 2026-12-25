import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:try_on_glass/models/glasses.dart';
import 'package:try_on_glass/services/frame_colors.dart';
import 'package:try_on_glass/services/style_profile.dart';
import 'package:try_on_glass/widgets/color_studio.dart';
import 'package:try_on_glass/widgets/frame_catalog_sheet.dart';
import 'package:try_on_glass/widgets/frame_thumbnail.dart';
import 'package:try_on_glass/widgets/glasses_3d.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<Uint8List> render(GlassesFrame frame) async {
    final rec = ui.PictureRecorder();
    drawGlasses3D(Canvas(rec),
        const FacePose(Offset(110, 85), 190, 0, yaw: .28, pitch: .08), frame);
    final picture = rec.endRecording();
    final image = await picture.toImage(220, 170);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    picture.dispose();
    return bytes!.buffer.asUint8List();
  }

  test('117 unique designs with 103 immediately available', () {
    expect(libraryFrames.length, 96);
    expect(libraryFrames.map((f) => f.modelId).toSet().length, 12);
    expect(allFrames.map((f) => f.id).toSet().length, 117);
    final schedule = WeeklySchedule(DateTime.utc(2026), DateTime.utc(2026));
    expect(schedule.available.length, 103);
    expect(schedule.featured.length, 2);
    expect(
        libraryFrames.every((f) => !f.hasBundledThumbnail && f.unlockWeek == 0),
        true);
  });
  test('every procedural 3D model renders distinctly', () async {
    final hashes = <int>{};
    for (final frame in libraryFrames) {
      final rgba = await render(frame);
      expect(rgba.where((b) => b != 0).length, greaterThan(800),
          reason: frame.name);
      hashes.add(Object.hashAll(rgba));
    }
    expect(hashes.length, 96);
  });
  test(
      'frame and lens colors are independent and resetting restores original pixels',
      () async {
    final original = frames.first;
    final base = await render(original);
    final rim = original.withColors(rim: 0xffbc2435);
    final lens = original.withColors(lens: LensTint.ocean);
    expect(await render(rim), isNot(orderedEquals(base)));
    expect(await render(lens), isNot(orderedEquals(base)));
    expect(
        await render(
            original.withColors(rim: 0xffbc2435, lens: LensTint.ocean)),
        isNot(orderedEquals(await render(rim))));
    expect(await render(rim.withColors()), orderedEquals(base));
  });
  test('custom colors persist by frame id and can be reset', () async {
    SharedPreferences.setMockInitialValues({});
    final service = FrameColors.instance;
    await service.load();
    final original = libraryFrames.first;
    await service
        .save(original.withColors(rim: 0xffc42132, lens: LensTint.rose));
    await service.load();
    final restored = service.apply(original);
    expect(restored.rimOverride, 0xffc42132);
    expect(restored.lensOverride, LensTint.rose);
    expect(service.apply(libraryFrames[1]).hasCustomColors, false);
    await service.save(restored.withColors());
    await service.load();
    expect(service.apply(original).hasCustomColors, false);
  });
  testWidgets('color studio applies selected frame and lens colors',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await FrameColors.instance.load();
    GlassesFrame? chosen;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      chosen = await showColorStudio(context, frames.first);
                    },
                    child: const Text('Colors'))))));
    await tester.tap(find.text('Colors'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gold'));
    await tester.pump();
    await tester.ensureVisible(find.text('Ice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ice'));
    await tester.pump();
    await tester.tap(find.text('Apply colors'));
    await tester.pumpAndSettle();
    expect(chosen?.rimOverride, 0xffb78c45);
    expect(chosen?.lensOverride, LensTint.ice);
    await FrameColors.instance.save(frames.first);
  });
  testWidgets(
      'catalog search shows procedural thumbnails and selects a new design',
      (tester) async {
    GlassesFrame? chosen;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      chosen = await showFrameCatalog(context);
                    },
                    child: const Text('Browse'))))));
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Navigator Copper');
    await tester.pumpAndSettle();
    expect(find.text('1 design'), findsOneWidget);
    expect(find.byType(FrameThumbnail), findsOneWidget);
    await tester.tap(find.widgetWithText(InkWell, 'Navigator Copper'));
    await tester.pumpAndSettle();
    expect(chosen?.id, 'library_navigator_7');
  });
}
