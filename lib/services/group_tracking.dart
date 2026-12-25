import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';
import 'ar_fit.dart';

/// Global one-to-one association for at most four faces. A null cost
/// disallows a match. Prefer valid matches then minimize total cost.
Map<int, int> associateFaces(
    int previous, int current, double? Function(int, int) cost) {
  Map<int, int> best = {};
  double bestCost = double.infinity;
  void visit(int i, Set<int> used, Map<int, int> pairs, double total) {
    if (i == previous) {
      if (pairs.length > best.length ||
          (pairs.length == best.length && total < bestCost)) {
        best = Map.of(pairs);
        bestCost = total;
      }
      return;
    }
    visit(i + 1, used, pairs, total);
    for (var j = 0; j < current; j++) {
      if (used.contains(j)) continue;
      final c = cost(i, j);
      if (c == null || !c.isFinite) continue;
      used.add(j);
      pairs[i] = j;
      visit(i + 1, used, pairs, total + c);
      pairs.remove(i);
      used.remove(j);
    }
  }

  visit(0, {}, {}, 0);
  return best;
}

double? _poseCost(FacePose a, FacePose b, {bool sameNativeId = false}) {
  final width = (a.width + b.width) / 2;
  if (width <= 0) return null;
  final distance = (a.center - b.center).distance / width;
  final scale = (math.log(a.width / b.width)).abs();
  if (distance > (sameNativeId ? 1.25 : .70) ||
      scale > (sameNativeId ? .85 : .66)) return null;
  return distance + scale * .55 - (sameNativeId ? 2.0 : 0);
}

class _Track {
  final int id, number;
  final filter = AdaptivePoseTracker();
  FaceObservation observation;
  Duration seen;
  Offset velocity = Offset.zero;
  _Track(this.id, this.number, this.observation, this.seen) {
    filter.observe(observation.pose, seen);
  }
  FacePose predicted(Duration now) {
    final p = observation.pose;
    final dt = ((now - seen).inMicroseconds / 1e6).clamp(0.0, .22);
    return FacePose(p.center + velocity * dt, p.width, p.rotation);
  }

  void update(FaceObservation next, Duration now) {
    final dt = (now - seen).inMicroseconds / 1e6;
    if (dt > .01) {
      final raw = (next.pose.center - observation.pose.center) / dt;
      final maxSpeed = observation.pose.width * 3;
      final capped =
          raw.distance > maxSpeed ? raw * (maxSpeed / raw.distance) : raw;
      velocity = Offset.lerp(velocity, capped, .5)!;
    }
    observation = next;
    seen = now;
    filter.observe(next.pose, now);
  }
}

/// Keep a distinct adaptive filter and ephemeral number for each live face.
/// Never transfer an expired ID to a new entrant, even when its number is reused.
class MultiFaceTracker {
  final _tracks = <_Track>[];
  int _nextId = 1;
  List<GroupFace> _last = const [];
  void reset() {
    _tracks.clear();
    _last = const [];
  }

  void _expire(Duration now) {
    _tracks.removeWhere((t) => now - t.seen > AdaptivePoseTracker.expiry);
  }

  void observe(List<FaceObservation> input, Duration now) {
    _expire(now);
    final observations = input.take(maxTryOnFaces).toList();
    final pairs = associateFaces(_tracks.length, observations.length, (i, j) {
      final t = _tracks[i], o = observations[j];
      final same =
          o.trackingId != null && o.trackingId == t.observation.trackingId;
      if (o.trackingId != null && t.observation.trackingId != null && !same) {
        return null; // Never reuse a known different native track's style.
      }
      return _poseCost(t.predicted(now), o.pose, sameNativeId: same);
    });
    final used = pairs.values.toSet();
    for (final entry in pairs.entries) {
      _tracks[entry.key].update(observations[entry.value], now);
    }
    // Replace a disappeared native track if a new ID occupies the same
    // spot; do not draw two frames on top of the new person.
    final matchedTracks = pairs.keys.map((i) => _tracks[i]).toSet();
    _tracks.removeWhere((t) =>
        !matchedTracks.contains(t) &&
        observations.indexed.any((e) =>
            !used.contains(e.$1) &&
            t.observation.trackingId != null &&
            e.$2.trackingId != null &&
            t.observation.trackingId != e.$2.trackingId &&
            (t.observation.pose.center - e.$2.pose.center).distance <
                t.observation.pose.width * .25));
    final newcomers = [
      for (var i = 0; i < observations.length; i++)
        if (!used.contains(i)) observations[i]
    ]..sort((a, b) => a.pose.center.dx.compareTo(b.pose.center.dx));
    for (final o in newcomers) {
      if (_tracks.length >= maxTryOnFaces) break;
      final number = Iterable<int>.generate(maxTryOnFaces, (i) => i + 1)
          .firstWhere((n) => !_tracks.any((t) => t.number == n));
      _tracks.add(_Track(_nextId++, number, o, now));
    }
  }

  List<GroupFace> sample(Duration now) {
    _expire(now);
    final faces = <GroupFace>[];
    for (final t in _tracks) {
      final p = t.filter.sample(now);
      if (p != null) faces.add(GroupFace(t.id, t.number, p));
    }
    faces.sort((a, b) => a.number.compareTo(b.number));
    if (faces.length == _last.length &&
        List.generate(
                faces.length,
                (i) =>
                    faces[i].id == _last[i].id &&
                    identical(faces[i].pose, _last[i].pose))
            .every((same) => same)) {
      return _last;
    }
    return _last = List.unmodifiable(faces);
  }
}

/// Reassociate a captured still photo with the live styles using a common
/// center-cropped coordinate space. Ambiguous/unmatched faces get the default.
/// The preview remains editable after capture.
List<FaceLook> captureLooks(List<FaceLook> live, Size? liveSize,
    List<GroupFace> captured, Size photoSize, FaceStyle fallback) {
  if (liveSize == null ||
      liveSize.isEmpty ||
      photoSize.isEmpty ||
      live.isEmpty) {
    return [for (final f in captured) FaceLook(f, fallback)];
  }
  final crop = Alignment.center.inscribe(
      applyBoxFit(BoxFit.cover, liveSize, photoSize).source,
      Offset.zero & liveSize);
  final scale = photoSize.width / crop.width;
  final mapped = [
    for (final l in live)
      FacePose((l.face.pose.center - crop.topLeft) * scale,
          l.face.pose.width * scale, l.face.pose.rotation)
  ];
  final pairs = associateFaces(mapped.length, captured.length,
      (i, j) => _poseCost(mapped[i], captured[j].pose));
  final styles = {for (final e in pairs.entries) e.value: live[e.key].style};
  return [
    for (final (i, f) in captured.indexed) FaceLook(f, styles[i] ?? fallback)
  ];
}
