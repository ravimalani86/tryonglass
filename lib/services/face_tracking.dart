import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';
import 'ar_fit.dart';

class TrackingFrame {
  final InputImage image;
  final Size size;
  final bool mirror;
  final double Function(Offset) luminance;
  TrackingFrame(this.image, this.size, this.mirror, this.luminance);
}

class FaceTracking {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,
      enableTracking: true,
      // ML Kit contour mode returns only the most prominent face. The primary
      // detector must leave contours disabled to detect all four people.
      minFaceSize: .08,
      // Accurate mode guarantees yaw (Euler Y) for 3D face alignment.
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  FaceDetector? _contourDetector;
  Face? _cachedContour;
  Face? _cachedPrimary;
  int _singleFrames = 0, _session = 0;

  void resetSession() {
    _session++;
    _cachedContour = _cachedPrimary = null;
    _singleFrames = 0;
  }

  static double _overlap(Rect a, Rect b) {
    final intersection = a.intersect(b);
    if (intersection.isEmpty) return 0;
    final area = intersection.width * intersection.height;
    return area / (a.width * a.height + b.width * b.height - area);
  }

  static const orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  static TrackingFrame? inputFromCamera(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation orientation,
  ) {
    final mirror = camera.lensDirection == CameraLensDirection.front;
    final deviceRotation = orientations[orientation] ?? 0;
    final rawRotation = mirror
        ? (camera.sensorOrientation + deviceRotation) % 360
        : (camera.sensorOrientation - deviceRotation + 360) % 360;
    final rotation = InputImageRotationValue.fromRawValue(rawRotation);
    if (rotation == null) return null;

    final bytes = _nv21(image);
    if (bytes == null) return null;
    final rawSize = Size(image.width.toDouble(), image.height.toDouble());
    final uprightSize = rawRotation == 90 || rawRotation == 270
        ? Size(rawSize.height, rawSize.width)
        : rawSize;

    return TrackingFrame(
      InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: rawSize,
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.width,
        ),
      ),
      uprightSize,
      mirror,
      (point) => cameraLuminance(image, point, rawRotation, mirror),
    );
  }

  /// Read luminance from the original Y plane, undoing display rotation
  /// and mirroring. Handles row and pixel stride without RGB conversion.
  static double cameraLuminance(
      CameraImage image, Offset point, int rotation, bool mirror) {
    final w = image.width, h = image.height;
    final uprightWidth = rotation == 90 || rotation == 270 ? h : w;
    final x = mirror ? uprightWidth - 1 - point.dx : point.dx;
    final y = point.dy;
    final (rx, ry) = switch (rotation) {
      90 => (y, h - 1 - x),
      180 => (w - 1 - x, h - 1 - y),
      270 => (w - 1 - y, x),
      _ => (x, y),
    };
    final ix = rx.round().clamp(0, w - 1);
    final iy = ry.round().clamp(0, h - 1);
    final plane = image.planes.first;
    final index = iy * plane.bytesPerRow + ix * (plane.bytesPerPixel ?? 1);
    if (index < 0 || index >= plane.bytes.length) return .55;
    return ((plane.bytes[index] - 16) / 219).clamp(0.0, 1.0).toDouble();
  }

  /// camera_android can deliver packed NV21. Handle 3-plane YUV420 too
  /// so the detector also works on devices that return YUV_420_888.
  static Uint8List? _nv21(CameraImage image) {
    final w = image.width;
    final h = image.height;
    final expected = w * h * 3 ~/ 2;
    if (image.planes.length == 1) {
      final plane = image.planes.first;
      if (plane.bytes.length == expected) return plane.bytes;
      // A padded single plane is not guaranteed to have a known chroma layout.
      return null;
    }
    if (image.planes.length != 3 || w.isOdd || h.isOdd) return null;
    final y = image.planes[0], u = image.planes[1], v = image.planes[2];
    final output = Uint8List(expected);
    var index = 0;
    try {
      for (int row = 0; row < h; row++) {
        final yStart = row * y.bytesPerRow;
        if ((y.bytesPerPixel ?? 1) == 1) {
          output.setRange(index, index + w, y.bytes, yStart);
          index += w;
        } else {
          for (int col = 0; col < w; col++) {
            output[index++] = y.bytes[yStart + col * y.bytesPerPixel!];
          }
        }
      }
      for (int row = 0; row < h ~/ 2; row++) {
        for (int col = 0; col < w ~/ 2; col++) {
          output[index++] =
              v.bytes[row * v.bytesPerRow + col * (v.bytesPerPixel ?? 1)];
          output[index++] =
              u.bytes[row * u.bytesPerRow + col * (u.bytesPerPixel ?? 1)];
        }
      }
    } on RangeError {
      return null;
    }
    return output;
  }

  /// Detect up to four valid faces in one primary ML Kit pass. Refine
  /// one-person sessions periodically with actual contours; group faces use
  /// conservative per-face silhouettes so no contour is copied between people.
  Future<List<FaceObservation>> detectAll(InputImage input, Size size,
      {bool mirror = false,
      double Function(Offset)? luminance,
      SceneLight light = const SceneLight(),
      bool stillPhoto = false}) async {
    final session = _session;
    final detected = await _detector.processImage(input);
    if (session != _session) return [];
    final faces = detected
        .where((f) => f.boundingBox.width >= 28 && f.boundingBox.height >= 28)
        .toList()
      ..sort((a, b) => (b.boundingBox.width * b.boundingBox.height)
          .compareTo(a.boundingBox.width * a.boundingBox.height));
    final selected = faces.take(maxTryOnFaces).toList();
    if (selected.isEmpty) {
      resetSession();
      return [];
    }

    Face? contour, contourPrimary;
    if (selected.length == 1 || stillPhoto) {
      final primary = selected.first;
      final old = _cachedPrimary;
      final canReuse = !stillPhoto &&
          old != null &&
          _cachedContour != null &&
          (old.trackingId == null || old.trackingId == primary.trackingId) &&
          _overlap(old.boundingBox, primary.boundingBox) > .55 &&
          ((old.headEulerAngleY ?? 0) - (primary.headEulerAngleY ?? 0)).abs() <
              10 &&
          ((old.headEulerAngleZ ?? 0) - (primary.headEulerAngleZ ?? 0)).abs() <
              9;
      if (!canReuse || _singleFrames++ % 4 == 0 || stillPhoto) {
        try {
          _contourDetector ??= FaceDetector(
              options: FaceDetectorOptions(
                  enableLandmarks: true,
                  enableContours: true,
                  minFaceSize: .08,
                  performanceMode: FaceDetectorMode.accurate));
          final refined = await _contourDetector!.processImage(input);
          if (session != _session) return [];
          for (final candidate in refined) {
            if (_overlap(candidate.boundingBox, primary.boundingBox) > .55) {
              contour = candidate;
              contourPrimary = primary;
              break;
            }
          }
        } catch (_) {/* Keep multi-landmark fitting available. */}
        if (session != _session) return [];
        _cachedContour = contour;
        _cachedPrimary = contourPrimary;
      } else {
        contour = _cachedContour;
        contourPrimary = old;
      }
    } else {
      resetSession();
    }
    final output = <FaceObservation>[];
    for (final (i, face) in selected.indexed) {
      final fitted = _fitObservation(face, size,
          mirror: mirror,
          luminance: luminance,
          light: light,
          contourFace: i == 0 ? contour : null,
          contourPrimary: i == 0 ? contourPrimary : null);
      if (fitted != null) output.add(fitted);
    }
    return output;
  }

  Future<FacePose?> detect(InputImage input, Size size,
      {bool mirror = false,
      double Function(Offset)? luminance,
      SceneLight light = const SceneLight()}) async {
    final faces = await detectAll(input, size,
        mirror: mirror, luminance: luminance, light: light, stillPhoto: true);
    return faces.isEmpty ? null : faces.first.pose;
  }

  FaceObservation? _fitObservation(Face face, Size size,
      {required bool mirror,
      double Function(Offset)? luminance,
      required SceneLight light,
      Face? contourFace,
      Face? contourPrimary}) {
    Offset transform(Offset p) => mirror ? Offset(size.width - p.dx, p.dy) : p;
    Offset? landmark(FaceLandmarkType type) {
      final p = face.landmarks[type]?.position;
      return p == null
          ? null
          : transform(Offset(p.x.toDouble(), p.y.toDouble()));
    }

    List<Offset> outline(FaceContourType type) {
      final points = contourFace?.contours[type]?.points ?? [];
      final old = contourPrimary?.boundingBox;
      final current = face.boundingBox;
      if (old == null || old.isEmpty) return [];
      return points
          .map((p) => transform(Offset(
              current.left + (p.x - old.left) * current.width / old.width,
              current.top + (p.y - old.top) * current.height / old.height)))
          .toList();
    }

    Offset? eye(FaceLandmarkType type, FaceContourType contourType) {
      final points = outline(contourType);
      if (points.length >= 8) {
        final center =
            points.reduce((a, b) => a + b) / points.length.toDouble();
        final mark = landmark(type);
        return mark == null ? center : Offset.lerp(mark, center, .65);
      }
      return landmark(type);
    }

    final sign = mirror ? -1 : 1;
    final yaw =
        (face.headEulerAngleY ?? 0).clamp(-70.0, 70.0) * sign * math.pi / 180;
    final pitch =
        (face.headEulerAngleX ?? 0).clamp(-45.0, 45.0) * math.pi / 180;
    final roll = -(face.headEulerAngleZ ?? 0) * sign * math.pi / 180;
    final box = face.boundingBox;
    final bounds =
        Rect.fromPoints(transform(box.topLeft), transform(box.bottomRight));
    final bridge = outline(FaceContourType.noseBridge);
    final nose =
        bridge.isNotEmpty ? bridge.first : landmark(FaceLandmarkType.noseBase);
    // Conservative estimated skin silhouette when actual contour mode is
    // unavailable for this person. No depth sensor or identity model.
    final actualOutline = outline(FaceContourType.face);
    final contour = actualOutline.length >= 12
        ? actualOutline
        : [
            for (var i = 0; i < 32; i++)
              bounds.center +
                  Offset(bounds.width * .44 * math.cos(i * math.pi / 16),
                      bounds.height * .48 * math.sin(i * math.pi / 16))
          ];
    final fitted = fitFace(
        bounds: bounds,
        yaw: yaw,
        pitch: pitch,
        roll: roll,
        eyeA: eye(FaceLandmarkType.leftEye, FaceContourType.leftEye),
        eyeB: eye(FaceLandmarkType.rightEye, FaceContourType.rightEye),
        nose: nose,
        contour: contour,
        light:
            luminance == null ? light : estimateSceneLight(bounds, luminance));
    return fitted == null
        ? null
        : FaceObservation(fitted, bounds, trackingId: face.trackingId);
  }

  Future<void> close() async {
    resetSession();
    try {
      await _detector.close();
    } finally {
      await _contourDetector?.close();
    }
  }
}
