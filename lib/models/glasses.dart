import 'dart:math' as math;
import 'package:flutter/material.dart';

part 'weekly_catalog.dart';

enum FrameCategory { sunglasses, eyeglasses, aviators }

class GlassesFrame {
  final String id;
  final String name;
  final FrameCategory category;
  final FrameVariant? variant;
  const GlassesFrame(this.id, this.name, this.category, {this.variant});
  String get modelId => variant?.baseId ?? id;
  int get unlockWeek => variant?.week ?? 0;
  String get asset => 'assets/glasses/$id.png';
  static const aspectRatio = 1024 / 420;
}

const frames = <GlassesFrame>[
  GlassesFrame('classic_black', 'Classic', FrameCategory.sunglasses),
  GlassesFrame('optical_black', 'Optical', FrameCategory.eyeglasses),
  GlassesFrame('blue_aviator', 'Aviator', FrameCategory.aviators),
  GlassesFrame('round_sun', 'Round Sun', FrameCategory.sunglasses),
  GlassesFrame('soft_round', 'Soft Round', FrameCategory.eyeglasses),
];

/// The weekly frames are bundled, not downloaded. Variants have their own mesh
/// materials and rim thickness; modelId identifies the silhouette family.
class FrameVariant {
  final String baseId;
  final int week;
  final int rim, highlight, lens, lowerLens;
  final double opening, depth;
  const FrameVariant(this.baseId, this.week, this.rim, this.highlight,
      this.lens, this.lowerLens, this.opening, this.depth);
}

const allFrames = <GlassesFrame>[...frames, ...weeklyFrames];

/// Coordinates are in the upright source image, before its display fit.
class FacePose {
  final Offset center;
  final double width;
  final double rotation;

  /// Yaw and pitch in radians, in the displayed (possibly mirrored) image.
  final double yaw, pitch;
  const FacePose(this.center, this.width, this.rotation,
      {this.yaw = 0, this.pitch = 0});

  static FacePose fromEyes(Offset a, Offset b,
      {double yaw = 0, double pitch = 0}) {
    final left = a.dx <= b.dx ? a : b;
    final right = a.dx <= b.dx ? b : a;
    final delta = right - left;
    return FacePose(
      (left + right) / 2,
      delta.distance * 2.29 / math.max(.55, math.cos(yaw)),
      math.atan2(delta.dy, delta.dx),
      yaw: yaw,
      pitch: pitch,
    );
  }

  FacePose smoothTo(FacePose next, [double t = .38]) {
    return FacePose(
      Offset.lerp(center, next.center, t)!,
      width + (next.width - width) * t,
      rotation + (next.rotation - rotation) * t,
      yaw: yaw + (next.yaw - yaw) * t,
      pitch: pitch + (next.pitch - pitch) * t,
    );
  }

  FacePose adjusted(Adjustment a) => FacePose(
        center + Offset(a.x * width, a.y * width),
        width * a.scale,
        rotation + a.rotation * math.pi / 180,
        yaw: yaw,
        pitch: pitch,
      );
}

class Adjustment {
  final double scale, x, y, rotation;
  const Adjustment({
    this.scale = 1,
    this.x = 0,
    this.y = 0,
    this.rotation = 0,
  });
  Adjustment copyWith(
          {double? scale, double? x, double? y, double? rotation}) =>
      Adjustment(
        scale: scale ?? this.scale,
        x: x ?? this.x,
        y: y ?? this.y,
        rotation: rotation ?? this.rotation,
      );
}
