import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../models/glasses.dart';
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
      enableContours: true,
      minFaceSize: .12,
      // Accurate mode guarantees yaw (Euler Y) for 3D face alignment.
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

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

  Future<FacePose?> detect(InputImage input, Size size,
      {bool mirror = false,
      double Function(Offset)? luminance,
      SceneLight light = const SceneLight()}) async {
    final faces = await _detector.processImage(input);
    if (faces.isEmpty) return null;
    // Contours are available for the most prominent face. Never combine
    // landmarks and silhouettes belonging to different people.
    final face = faces.reduce((a, b) =>
        a.boundingBox.width * a.boundingBox.height >=
                b.boundingBox.width * b.boundingBox.height
            ? a
            : b);
    Offset transform(Offset p) => mirror ? Offset(size.width - p.dx, p.dy) : p;
    Offset? landmark(FaceLandmarkType type) {
      final p = face.landmarks[type]?.position;
      return p == null
          ? null
          : transform(Offset(p.x.toDouble(), p.y.toDouble()));
    }

    List<Offset> outline(FaceContourType type) =>
        (face.contours[type]?.points ?? [])
            .map((p) => transform(Offset(p.x.toDouble(), p.y.toDouble())))
            .toList();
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
    return fitFace(
        bounds: bounds,
        yaw: yaw,
        pitch: pitch,
        roll: roll,
        eyeA: eye(FaceLandmarkType.leftEye, FaceContourType.leftEye),
        eyeB: eye(FaceLandmarkType.rightEye, FaceContourType.rightEye),
        nose: nose,
        contour: outline(FaceContourType.face),
        light:
            luminance == null ? light : estimateSceneLight(bounds, luminance));
  }

  Future<void> close() => _detector.close();
}
