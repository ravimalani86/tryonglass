import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../models/face_shape.dart';
import 'photo_service.dart';

class FaceShapeScanException implements Exception {
  final String message;
  const FaceShapeScanException(this.message);
}

class FaceShapeService {
  static Future<FaceShape> scan(String path) async {
    final normalized = await PhotoService.normalize(path);
    final detector = FaceDetector(
        options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.accurate,
            enableLandmarks: true,
            minFaceSize: .15));
    FaceDetector? contourDetector;
    try {
      final image = InputImage.fromFilePath(normalized.file.path);
      final faces = await detector.processImage(image);
      if (faces.length != 1)
        throw const FaceShapeScanException(
            'Use a clear photo with exactly one face.');
      final face = faces.single;
      if (face.boundingBox.width < 140 ||
          face.boundingBox.height < 140 ||
          (face.headEulerAngleY ?? 0).abs() > 15 ||
          (face.headEulerAngleX ?? 0).abs() > 15 ||
          (face.headEulerAngleZ ?? 0).abs() > 20) {
        throw const FaceShapeScanException(
            'Face the camera straight on, move closer and keep your head upright.');
      }
      contourDetector = FaceDetector(
          options: FaceDetectorOptions(
              performanceMode: FaceDetectorMode.accurate,
              enableContours: true,
              minFaceSize: .15));
      final contours = await contourDetector.processImage(image);
      final points = contours.isEmpty
          ? null
          : contours.first.contours[FaceContourType.face]?.points;
      if (points == null)
        throw const FaceShapeScanException(
            'Could not read your face outline. Try a brighter photo with your forehead and chin visible.');
      final result = FaceShapeEstimator.estimate(
          points.map((p) => Offset(p.x.toDouble(), p.y.toDouble())).toList(),
          rollDegrees: face.headEulerAngleZ ?? 0);
      if (result == null)
        throw const FaceShapeScanException(
            'Face shape could not be estimated. Try another photo or choose your shape manually.');
      return result;
    } finally {
      try {
        await detector.close();
      } catch (_) {}
      try {
        await contourDetector?.close();
      } catch (_) {}
      try {
        await normalized.file.delete();
      } catch (_) {}
    }
  }
}
