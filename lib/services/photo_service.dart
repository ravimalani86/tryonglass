import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';
import '../widgets/glasses_3d.dart';
import 'face_tracking.dart';

class TryOnPhoto {
  final File file;
  final Size size;
  final FacePose pose;
  final bool faceFound;
  final List<FacePose> detectedFaces;
  const TryOnPhoto(this.file, this.size, this.pose, this.faceFound,
      {this.detectedFaces = const []});
  List<FacePose> get poses => detectedFaces.isEmpty ? [pose] : detectedFaces;
  List<GroupFace> get groupFaces => photoFaces(poses);
  List<FaceLook> uniformLooks(GlassesFrame frame, Adjustment adjustment) =>
      [for (final f in groupFaces) FaceLook(f, FaceStyle(frame, adjustment))];
}

// Normalize EXIF orientation before both detection and final compositing.
Map<String, Object> _normalizePhoto(Map<String, Object> args) {
  final decoded =
      img.decodeImage(File(args['path'] as String).readAsBytesSync());
  if (decoded == null) throw const FormatException('Unsupported photo format.');
  var photo = img.bakeOrientation(decoded);
  if (args['mirror'] == true) photo = img.flipHorizontal(photo);
  if (photo.width > 2400 || photo.height > 2400) {
    photo = photo.width >= photo.height
        ? img.copyResize(photo, width: 2400)
        : img.copyResize(photo, height: 2400);
  }
  File(args['output'] as String)
      .writeAsBytesSync(img.encodeJpg(photo, quality: 96));
  // Small luminance grid for the exact same lighting estimator as live AR.
  final lighting = <double>[
    for (var y = 0; y < 32; y++)
      for (var x = 0; x < 32; x++)
        (() {
          final p = photo.getPixel(
              ((x + .5) * photo.width / 32).floor().clamp(0, photo.width - 1),
              ((y + .5) * photo.height / 32)
                  .floor()
                  .clamp(0, photo.height - 1));
          return (.2126 * p.rNormalized +
              .7152 * p.gNormalized +
              .0722 * p.bNormalized);
        })(),
  ];
  return {'width': photo.width, 'height': photo.height, 'lighting': lighting};
}

class PhotoService {
  static Future<({File file, Size size, List<double> lighting})> normalize(
      String path,
      {bool mirror = false}) async {
    final dir = await getTemporaryDirectory();
    final output =
        '${dir.path}/tryon_input_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final info = await compute(_normalizePhoto, <String, Object>{
      'path': path,
      'output': output,
      'mirror': mirror,
    });
    final size = Size(
      (info['width'] as int).toDouble(),
      (info['height'] as int).toDouble(),
    );
    return (
      file: File(output),
      size: size,
      lighting: (info['lighting'] as List).cast<double>()
    );
  }

  static Future<TryOnPhoto> prepare(String path, {bool mirror = false}) async {
    final normalized = await normalize(path, mirror: mirror);
    final output = normalized.file.path;
    final size = normalized.size;
    final detector = FaceTracking();
    List<FaceObservation> detected = [];
    try {
      detected = await detector.detectAll(InputImage.fromFilePath(output), size,
          stillPhoto: true, luminance: (point) {
        final x = (point.dx * 32 / size.width).floor().clamp(0, 31);
        final y = (point.dy * 32 / size.height).floor().clamp(0, 31);
        return normalized.lighting[y * 32 + x];
      });
    } catch (_) {
      // Allow manual placement even if ML Kit cannot process this photo.
    } finally {
      try {
        await detector.close();
      } catch (_) {}
    }
    final primary = detected.isEmpty ? null : detected.first.pose;
    final group = detected.map((f) => f.pose).toList()
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    return TryOnPhoto(
      File(output),
      size,
      primary ??
          FacePose(
            Offset(size.width / 2, size.height * .43),
            size.width * .65,
            0,
          ),
      detected.isNotEmpty,
      detectedFaces: List.unmodifiable(group),
    );
  }

  /// Render the original photo and glasses into a high-resolution PNG.
  /// Never capture UI controls, ads or selection borders in the output.
  static Future<File> render(
      TryOnPhoto photo, GlassesFrame frame, Adjustment adjustment,
      {List<FaceLook>? looks, Directory? outputDirectory}) async {
    final sourceCodec =
        await ui.instantiateImageCodec(await photo.file.readAsBytes());
    ui.Image? source, result;
    ui.Picture? picture;
    try {
      source = (await sourceCodec.getNextFrame()).image;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()..filterQuality = FilterQuality.high;
      canvas.drawImage(source, Offset.zero, paint);
      drawGroupGlasses(canvas, looks ?? photo.uniformLooks(frame, adjustment));
      picture = recorder.endRecording();
      result = await picture.toImage(source.width, source.height);
      final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Unable to export photo');
      final temp = outputDirectory ?? await getTemporaryDirectory();
      final output = File(
          '${temp.path}/TryOnGlass_${DateTime.now().microsecondsSinceEpoch}.png');
      return await output.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
    } finally {
      sourceCodec.dispose();
      source?.dispose();
      result?.dispose();
      picture?.dispose();
    }
  }

  /// Export two looks from the same normalized source, not a UI screenshot.
  static Future<File> renderComparison(TryOnPhoto photo, GlassesFrame left,
      GlassesFrame right, Adjustment adjustment,
      {Directory? outputDirectory}) async {
    final codec =
        await ui.instantiateImageCodec(await photo.file.readAsBytes());
    ui.Image? source, result;
    ui.Picture? picture;
    try {
      source = (await codec.getNextFrame()).image;
      final scale = (1200 / source.width).clamp(0.0, 1.0).toDouble();
      final w = (source.width * scale).round().clamp(1, 1200).toInt();
      final h = (source.height * scale).round().clamp(1, 2400).toInt();
      const gap = 12;
      const labelHeight = 70;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()..filterQuality = FilterQuality.high;
      canvas.drawColor(Colors.white, BlendMode.src);
      for (final (i, frame) in [left, right].indexed) {
        final x = (i * (w + gap)).toDouble();
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(x, 0, w.toDouble(), h.toDouble()));
        canvas.translate(x, 0);
        canvas.scale(w / source.width, h / source.height);
        canvas.drawImage(source, Offset.zero, paint);
        drawGroupGlasses(canvas, photo.uniformLooks(frame, adjustment));
        canvas.restore();
        final label = TextPainter(
            text: TextSpan(
                text: frame.name,
                style: TextStyle(
                    color: const Color(0xff142033),
                    fontWeight: FontWeight.w700,
                    fontSize: (w / 15).clamp(13.0, 30.0))),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            maxLines: 1,
            ellipsis: '…')
          ..layout(maxWidth: w.toDouble().clamp(2.0, 1200.0));
        label.paint(
            canvas,
            Offset(x + (w - label.width) / 2,
                h + (labelHeight - label.height) / 2));
        label.dispose();
      }
      picture = recorder.endRecording();
      result = await picture.toImage(w * 2 + gap, h + labelHeight);
      final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Unable to export comparison');
      final dir = outputDirectory ?? await getTemporaryDirectory();
      return File(
              '${dir.path}/Compare_${DateTime.now().microsecondsSinceEpoch}.png')
          .writeAsBytes(
              bytes.buffer
                  .asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
              flush: true);
    } finally {
      codec.dispose();
      source?.dispose();
      result?.dispose();
      picture?.dispose();
    }
  }
}
