import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../models/glasses.dart';

class TrackingFrame {
  final InputImage image;
  final Size size;
  final bool mirror;
  TrackingFrame(this.image, this.size, this.mirror);
}

class FaceTracking {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,
      enableTracking: true,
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
    );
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
        for (int col = 0; col < w; col++) {
          output[index++] = y.bytes[yStart + col * (y.bytesPerPixel ?? 1)];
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
      {bool mirror = false}) async {
    final faces = await _detector.processImage(input);
    if (faces.isEmpty) return null;
    // Fit the largest face if there are several people in the frame.
    final face = faces.reduce((a, b) =>
        a.boundingBox.width * a.boundingBox.height >=
                b.boundingBox.width * b.boundingBox.height
            ? a
            : b);
    Offset transform(Offset p) => mirror ? Offset(size.width - p.dx, p.dy) : p;
    // ML Kit reports head angles in degrees. A horizontally mirrored preview
    // reverses yaw and roll but leaves pitch unchanged.
    final yaw =
        ((face.headEulerAngleY ?? 0) * (mirror ? -1 : 1)).clamp(-70.0, 70.0) *
            math.pi /
            180;
    final pitch =
        (face.headEulerAngleX ?? 0).clamp(-45.0, 45.0) * math.pi / 180;
    final a = face.landmarks[FaceLandmarkType.leftEye]?.position;
    final b = face.landmarks[FaceLandmarkType.rightEye]?.position;
    if (a != null && b != null) {
      final result = FacePose.fromEyes(
        transform(Offset(a.x.toDouble(), a.y.toDouble())),
        transform(Offset(b.x.toDouble(), b.y.toDouble())),
        yaw: yaw,
        pitch: pitch,
      );
      if (result.width > 10) return result;
    }
    final box = face.boundingBox;
    return FacePose(
      transform(Offset(box.center.dx, box.top + box.height * .41)),
      box.width * 1.09 / math.max(.65, math.cos(yaw)),
      -(face.headEulerAngleZ ?? 0) * (mirror ? -1 : 1) * math.pi / 180,
      yaw: yaw,
      pitch: pitch,
    );
  }

  Future<void> close() => _detector.close();
}
