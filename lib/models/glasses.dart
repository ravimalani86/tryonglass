import 'dart:math' as math;
import 'package:flutter/material.dart';

part 'weekly_catalog.dart';
part 'expanded_catalog.dart';

enum FrameCategory { sunglasses, eyeglasses, aviators }

class GlassesFrame {
  final String id;
  final String name;
  final FrameCategory category;
  final FrameVariant? variant;
  final int? rimOverride;
  final LensTint? lensOverride;
  const GlassesFrame(this.id, this.name, this.category,
      {this.variant, this.rimOverride, this.lensOverride});
  bool get hasCustomColors => rimOverride != null || lensOverride != null;
  bool get hasBundledThumbnail => variant == null || unlockWeek > 0;
  String get recommendationId => variant?.recommendationBase ?? modelId;
  GlassesFrame withColors({int? rim, LensTint? lens}) =>
      GlassesFrame(id, name, category,
          variant: variant, rimOverride: rim, lensOverride: lens);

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
  final String? recommendationBase;
  const FrameVariant(this.baseId, this.week, this.rim, this.highlight,
      this.lens, this.lowerLens, this.opening, this.depth,
      {this.recommendationBase});
}

final allFrames = List<GlassesFrame>.unmodifiable(
    [...frames, ...libraryFrames, ...weeklyFrames]);

enum LensTint {
  clear('Clear', 0x0ccee9f6, 0x05f0f8ff),
  smoke('Smoke', 0xc9212934, 0x94535c67),
  amber('Amber', 0xc9814f24, 0x9ec99758),
  ocean('Ocean', 0xc51c609c, 0x984ab8db),
  rose('Rose', 0xbaa34466, 0x91ed9fb3),
  green('Forest', 0xc3326750, 0x956fa88d),
  violet('Violet', 0xc4563b83, 0x918c75bd),
  sunset('Sunset', 0xc9b45b36, 0x86f4b863),
  ice('Ice', 0x68a4cce1, 0x28effaff),
  dark('Dark', 0xe8151820, 0xd02c3545);

  final String label;
  final int top, bottom;
  const LensTint(this.label, this.top, this.bottom);
}

/// Coordinates are in the upright source image, before its display fit.
/// Exposure and left/right light balance measured from the image, not a
/// physical light probe. Neutral is used for catalog previews.
class SceneLight {
  final double brightness, direction;
  const SceneLight({this.brightness = .55, this.direction = 0});
  SceneLight lerp(SceneLight next, double t) => SceneLight(
      brightness: brightness + (next.brightness - brightness) * t,
      direction: direction + (next.direction - direction) * t);
}

class FacePose {
  final Offset center;
  final double width;
  final double rotation;

  /// Yaw and pitch in radians, in the displayed (possibly mirrored) image.
  final double yaw, pitch;

  /// Actual face silhouette in source pixels, not the glasses coordinate space.
  final List<Offset> contour;
  final SceneLight light;
  const FacePose(this.center, this.width, this.rotation,
      {this.yaw = 0,
      this.pitch = 0,
      this.contour = const [],
      this.light = const SceneLight()});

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

  static double angleDelta(double from, double to) =>
      math.atan2(math.sin(to - from), math.cos(to - from));

  FacePose smoothTo(FacePose next, [double t = .38]) {
    final blendedContour = contour.isNotEmpty &&
            contour.length == next.contour.length
        ? List<Offset>.generate(
            contour.length, (i) => Offset.lerp(contour[i], next.contour[i], t)!,
            growable: false)
        : next.contour;
    return FacePose(
      Offset.lerp(center, next.center, t)!,
      width + (next.width - width) * t,
      rotation + angleDelta(rotation, next.rotation) * t,
      yaw: yaw + (next.yaw - yaw) * t,
      pitch: pitch + (next.pitch - pitch) * t,
      contour: blendedContour,
      light: light.lerp(next.light, t),
    );
  }

  FacePose adjusted(Adjustment a) => FacePose(
        center + Offset(a.x * width, a.y * width),
        width * a.scale,
        rotation + a.rotation * math.pi / 180,
        yaw: yaw,
        pitch: pitch,
        contour: contour,
        light: light,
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
