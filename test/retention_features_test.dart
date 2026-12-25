import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:try_on_glass/models/glasses.dart';
import 'package:try_on_glass/screens/comparison_screen.dart';
import 'package:try_on_glass/services/look_store.dart';
import 'package:try_on_glass/services/photo_service.dart';
import 'package:try_on_glass/services/local_notifications.dart';
import 'package:try_on_glass/services/style_profile.dart';
import 'package:try_on_glass/widgets/tryon_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('try_on_glass_test');
  });
  tearDown(() async {
    await temp.delete(recursive: true);
  });
  Future<TryOnPhoto> fixture() async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawColor(Colors.white, BlendMode.src);
    final picture = rec.endRecording();
    final image = await picture.toImage(300, 400);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    final f = await File('${temp.path}/source.png')
        .writeAsBytes(data!.buffer.asUint8List());
    return TryOnPhoto(f, const Size(300, 400),
        const FacePose(Offset(150, 180), 180, 0), true);
  }

  test(
      'saved looks persist, remain separate from original, and delete correctly',
      () async {
    final photo = await fixture();
    final dir = Directory('${temp.path}/history');
    final store = LookStore(directory: dir);
    final a = await store.save(photo.file, title: 'Classic', kind: 'Try-on');
    final b = await store.save(photo.file,
        title: 'Classic vs Optical', kind: 'Comparison');
    expect(store.looks.length, 2);
    expect(a.image.path, isNot(photo.file.path));
    final reload = LookStore(directory: dir);
    await reload.load();
    expect(reload.looks.map((x) => x.id).toSet(), {a.id, b.id});
    expect(await reload.looks.first.image.exists(), true);
    await reload.delete(a);
    await reload.load();
    expect(reload.looks.single.id, b.id);
    expect(await a.image.exists(), false);
    expect(await photo.file.exists(), true);
  });
  test(
      'comparison exports two differently rendered panels from the same source',
      () async {
    final photo = await fixture();
    final output = await PhotoService.renderComparison(
        photo, frames[0], frames[1], const Adjustment(),
        outputDirectory: temp);
    final decoded = img.decodePng(await output.readAsBytes())!;
    expect(decoded.width, 612);
    expect(decoded.height, 470);
    final left = decoded.getPixel(110, 180), right = decoded.getPixel(422, 180);
    expect([left.r, left.g, left.b], isNot([right.r, right.g, right.b]));
    expect(await photo.file.exists(), true);
  });
  testWidgets('comparison displays two frames and swaps them', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final photo = await tester.runAsync(fixture);
    await tester.pumpWidget(MaterialApp(
        home: ComparisonScreen(photo: photo!, initialFrame: frames[0])));
    final panels = find.byType(TryOnView);
    expect(panels, findsNWidgets(2));
    expect(tester.widget<TryOnView>(panels.first).frame.id, frames[0].id);
    await tester.scrollUntilVisible(find.text('Swap frames'), 180);
    await tester.tap(find.text('Swap frames'));
    await tester.pump();
    expect(tester.widget<TryOnView>(panels.last).frame.id, frames[0].id);
  });
  test(
      'weekly notifications are opt-in, use the next release, and can be cancelled',
      () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(LocalNotifications.channel,
        (call) async {
      calls.add(call);
      return call.method == 'enable';
    });
    final service = LocalNotifications.instance;
    await service.sync();
    expect(service.enabled, false);
    final start = DateTime.utc(2026, 1, 1, 12);
    final data = service
        .payload(WeeklySchedule(start, start.add(const Duration(days: 9))));
    expect(data['nextAt'],
        start.add(const Duration(days: 14)).millisecondsSinceEpoch);
    expect(data['nextWeek'], 3);
    expect(await service.setEnabled(true), true);
    expect(calls.last.method, 'enable');
    expect((calls.last.arguments as Map)['nextAt'], isA<int>());
    expect(await service.setEnabled(false), false);
    expect(calls.last.method, 'disable');
    messenger.setMockMethodCallHandler(LocalNotifications.channel, null);
  });
}
