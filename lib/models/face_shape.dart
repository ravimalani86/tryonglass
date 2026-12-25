import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'glasses.dart';

enum FaceShape { oval, round, square, heart, diamond, oblong }

extension ShapeInfo on FaceShape {
  String get label => name[0].toUpperCase() + name.substring(1);
  String get advice => switch (this) {
        FaceShape.oval =>
          'Try balanced rectangular frames or classic aviators.',
        FaceShape.round => 'Angular and rectangular frames can add contrast.',
        FaceShape.square =>
          'Round and softly curved frames can soften angular lines.',
        FaceShape.heart =>
          'Lightweight round frames and aviators can balance a tapered chin.',
        FaceShape.diamond =>
          'Soft rounded frames and wider upper rims can complement cheekbones.',
        FaceShape.oblong =>
          'Try deeper, rounder or bold frames for visual balance.',
      };
  List<String> get preferredModels => switch (this) {
        FaceShape.oval => [
            'optical_black',
            'blue_aviator',
            'classic_black',
            'soft_round',
            'round_sun'
          ],
        FaceShape.round => [
            'classic_black',
            'optical_black',
            'blue_aviator',
            'soft_round',
            'round_sun'
          ],
        FaceShape.square => [
            'soft_round',
            'round_sun',
            'blue_aviator',
            'optical_black',
            'classic_black'
          ],
        FaceShape.heart => [
            'soft_round',
            'blue_aviator',
            'round_sun',
            'optical_black',
            'classic_black'
          ],
        FaceShape.diamond => [
            'round_sun',
            'soft_round',
            'blue_aviator',
            'classic_black',
            'optical_black'
          ],
        FaceShape.oblong => [
            'round_sun',
            'classic_black',
            'blue_aviator',
            'soft_round',
            'optical_black'
          ],
      };
}

/// Geometry-only estimate from an upright frontal face outline. No identity,
/// demographic inference or attractiveness scoring. The result is a styling hint.
class FaceShapeEstimator {
  static FaceShape? estimate(List<Offset> outline, {double rollDegrees = 0}) {
    if (outline.length < 20 ||
        outline.any((p) => !p.dx.isFinite || !p.dy.isFinite)) return null;
    final r = rollDegrees * math.pi / 180;
    // ML Kit positive Z means counter-clockwise in the camera. Undo that.
    final points = outline
        .map((p) => Offset(p.dx * math.cos(r) - p.dy * math.sin(r),
            p.dx * math.sin(r) + p.dy * math.cos(r)))
        .toList();
    final top = points.map((p) => p.dy).reduce(math.min),
        bottom = points.map((p) => p.dy).reduce(math.max);
    final height = bottom - top;
    if (height < 90) return null;
    double widthAt(double fraction) {
      final y = top + height * fraction;
      final xs = <double>[];
      for (var i = 0; i < points.length; i++) {
        final a = points[i], b = points[(i + 1) % points.length];
        if ((a.dy <= y && b.dy > y) || (b.dy <= y && a.dy > y)) {
          xs.add(a.dx + (y - a.dy) * (b.dx - a.dx) / (b.dy - a.dy));
        }
      }
      return xs.length < 2 ? 0 : xs.reduce(math.max) - xs.reduce(math.min);
    }

    final forehead = widthAt(.24),
        cheek = widthAt(.48),
        jaw = widthAt(.76),
        chin = widthAt(.88);
    if (cheek < 75 || forehead <= 0 || jaw <= 0 || chin <= 0) return null;
    final ratio = height / cheek,
        f = forehead / cheek,
        j = jaw / cheek,
        c = chin / cheek;
    if (!ratio.isFinite || ratio < .85 || ratio > 2.05) return null;
    if (ratio >= 1.53) return FaceShape.oblong;
    if (f >= .91 && j < .77 && c < .59) return FaceShape.heart;
    if (f < .86 && j < .81 && c < .64) return FaceShape.diamond;
    if (j >= .82 && c >= .67 && f >= .84) return FaceShape.square;
    if (ratio <= 1.26 && j >= .76) return FaceShape.round;
    return FaceShape.oval;
  }
}

List<GlassesFrame> recommendFrames(
    FaceShape shape, List<GlassesFrame> available,
    {FrameCategory? preferredCategory, int limit = 6}) {
  final order = shape.preferredModels;
  int score(GlassesFrame f) =>
      (order.contains(f.recommendationId)
              ? order.length - order.indexOf(f.recommendationId)
              : 0) *
          10 +
      (preferredCategory == f.category ? 60 : 0) +
      (f.unlockWeek > 0 ? 2 : 0);
  final eligible = preferredCategory == null
      ? available
      : available.where((f) => f.category == preferredCategory);
  final sorted = [...eligible]..sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      return byScore != 0 ? byScore : a.id.compareTo(b.id);
    });
  // Show a variety of recommended silhouettes before more colorways.
  final chosen = <GlassesFrame>[], used = <String>{};
  for (final frame in sorted) {
    if (used.add(frame.modelId)) chosen.add(frame);
    if (chosen.length >= limit) return chosen;
  }
  for (final frame in sorted) {
    if (!chosen.contains(frame)) chosen.add(frame);
    if (chosen.length >= limit) break;
  }
  return chosen;
}
