import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/glasses.dart';

/// Estimate light using a small grid over the face region. The callback
/// returns luminance in [0,1]. No full-size pixel conversion or image copy.
SceneLight estimateSceneLight(Rect face, double Function(Offset) luminance) {
  if (face.width <= 0 || face.height <= 0) return const SceneLight();
  double left = 0, right = 0;
  for (var row = 0; row < 5; row++) {
    for (var col = 0; col < 8; col++) {
      final value = luminance(Offset(
              face.left + face.width * (.12 + .76 * (col + .5) / 8),
              face.top + face.height * (.14 + .60 * (row + .5) / 5)))
          .clamp(0.0, 1.0)
          .toDouble();
      if (col < 4) {
        left += value;
      } else {
        right += value;
      }
    }
  }
  return SceneLight(
      brightness: (left + right) / 40,
      direction: ((right - left) / 12).clamp(-1.0, 1.0).toDouble());
}

/// Fit using eye centers, roll, nose bridge and a bounded face-width prior.
/// All inputs are in display-oriented source pixels.
FacePose? fitFace({
  required Rect bounds,
  required double yaw,
  required double pitch,
  required double roll,
  Offset? eyeA,
  Offset? eyeB,
  Offset? nose,
  List<Offset> contour = const [],
  SceneLight light = const SceneLight(),
}) {
  if (bounds.width < 28 || bounds.height < 28) return null;
  final c = math.cos(yaw).abs();
  var prior = bounds.width * 1.09 / math.max(.75, c);
  var center = Offset(bounds.center.dx, bounds.top + bounds.height * .41);
  var width = prior;
  var rotation = roll;
  // The contour's eye-level cross-section is less sensitive to a tilted
  // bounding box than its axis-aligned width.
  if (contour.length >= 12) {
    final origin = eyeA != null && eyeB != null ? (eyeA + eyeB) / 2 : center;
    final axis = Offset(math.cos(roll), math.sin(roll));
    final normal = Offset(-axis.dy, axis.dx);
    double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;
    final crossings = <double>[];
    for (var i = 0; i < contour.length; i++) {
      final a = contour[i] - origin,
          b = contour[(i + 1) % contour.length] - origin;
      final da = dot(a, normal), db = dot(b, normal);
      if ((da <= 0 && db > 0) || (db <= 0 && da > 0)) {
        crossings.add(dot(Offset.lerp(a, b, da / (da - db))!, axis));
      }
    }
    if (crossings.length >= 2) {
      crossings.sort();
      final span = crossings.last - crossings.first;
      if (span > bounds.width * .60 && span < bounds.width * 1.15) {
        final measured = span * 1.13 / math.max(.75, c);
        prior = prior * .65 + measured * .35;
        width = prior;
      }
    }
  }
  if (eyeA != null && eyeB != null) {
    final delta = (eyeA - eyeB).distance;
    if (delta > bounds.width * .13 && delta < bounds.width * .88) {
      final eyes = FacePose.fromEyes(eyeA, eyeB, yaw: yaw, pitch: pitch);
      center = eyes.center;
      // Profile landmarks become less reliable as the far eye disappears.
      final reliability = ((c - .30) / .55).clamp(.0, 1.0).toDouble();
      final measured = eyes.width.clamp(prior * .82, prior * 1.19).toDouble();
      width = prior + (measured - prior) * (.30 + .56 * reliability);
      rotation = roll +
          FacePose.angleDelta(roll, eyes.rotation) * (.25 + .60 * reliability);
      if (nose != null) {
        // Estimate the bridge x-position along the rolled eye axis, rather
        // than using the nose tip's y coordinate as the glasses center.
        final axis = Offset(math.cos(rotation), math.sin(rotation));
        final d = nose - center;
        final shift = (d.dx * axis.dx + d.dy * axis.dy)
            .clamp(-width * .10, width * .10)
            .toDouble();
        center += axis * shift * (.20 + .38 * (1 - c));
      }
    }
  } else if (nose != null) {
    // For a profile with just one eye, retain the bounded width prior and
    // use the visible eye's height plus the bridge's horizontal position.
    final visible = eyeA ?? eyeB;
    if (visible != null) {
      center = Offset(
          nose.dx
              .clamp(bounds.left + bounds.width * .20,
                  bounds.right - bounds.width * .20)
              .toDouble(),
          visible.dy
              .clamp(bounds.top + bounds.height * .20,
                  bounds.top + bounds.height * .60)
              .toDouble());
    }
  }
  return FacePose(center, width, rotation,
      yaw: yaw,
      pitch: pitch,
      contour: contour.length >= 12 ? List.unmodifiable(contour) : const [],
      light: light);
}

/// Elapsed-time adaptive filtering: steady heads use a stronger low pass,
/// moving heads use a much faster response. A display interpolator bridges
/// detector samples. Stale samples expire even if the detector stalls.
class AdaptivePoseTracker {
  FacePose? _target, _display;
  Duration? _seen, _lastSample, _lastRender;
  static const expiry = Duration(milliseconds: 450);
  void reset() {
    _target = _display = null;
    _seen = _lastSample = _lastRender = null;
  }

  void observe(FacePose? measurement, Duration now) {
    if (measurement == null) return;
    if (_target == null ||
        _seen == null ||
        now - _seen! > expiry ||
        (measurement.center - _target!.center).distance >
            _target!.width * .55 ||
        measurement.width / _target!.width > 1.75 ||
        measurement.width / _target!.width < .57) {
      reset();
      _target = _display = measurement;
    } else {
      final previous = _target!;
      final dt = math.max(.016, (now - _lastSample!).inMicroseconds / 1e6);
      final motion = math.max(
          (measurement.center - previous.center).distance / previous.width,
          math.max(
              (measurement.width - previous.width).abs() / previous.width,
              math.max(
                  FacePose.angleDelta(previous.rotation, measurement.rotation)
                      .abs(),
                  math.max((measurement.yaw - previous.yaw).abs(),
                      (measurement.pitch - previous.pitch).abs()))));
      final cutoff = (2.0 + motion / dt * 4.0).clamp(2.0, 15.0);
      final alpha = 1 - math.exp(-2 * math.pi * cutoff * dt);
      _target = previous.smoothTo(measurement, alpha);
    }
    _seen = _lastSample = now;
  }

  FacePose? sample(Duration now) {
    if (_seen == null || now - _seen! > expiry) {
      reset();
      return null;
    }
    final target = _target!;
    final current = _display!;
    final dt = _lastRender == null
        ? .033
        : ((now - _lastRender!).inMicroseconds / 1e6).clamp(.0, .10);
    _lastRender = now;
    if (identical(current, target)) return current;
    final remaining = (current.center - target.center).distance +
        (current.width - target.width).abs() +
        target.width *
            (FacePose.angleDelta(current.rotation, target.rotation).abs() +
                (current.yaw - target.yaw).abs() +
                (current.pitch - target.pitch).abs());
    // Snap sub-pixel differences after settling, avoiding unnecessary paints.
    if (remaining < .12) {
      return _display = target;
    }
    return _display = current.smoothTo(target, 1 - math.exp(-dt * 29));
  }
}
