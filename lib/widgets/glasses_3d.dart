import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/glasses.dart';

/// Local, metric-free 3D eyewear. Coordinates are normalized by frame width:
/// +x right, +y down, +z towards the viewer. No network or ARCore dependency.
class MeshPoint {
  final double x, y, z;
  const MeshPoint(this.x, this.y, this.z);
}

class ProjectedPoint {
  final Offset offset;
  final double depth;
  const ProjectedPoint(this.offset, this.depth);
}

/// Rotate around the eye midpoint in head space then perspective-project.
ProjectedPoint projectGlassesPoint(MeshPoint p, FacePose pose) {
  final cy = math.cos(pose.yaw), sy = math.sin(pose.yaw);
  final cp = math.cos(pose.pitch), sp = math.sin(pose.pitch);
  final cr = math.cos(pose.rotation), sr = math.sin(pose.rotation);
  final y1 = p.y * cp - p.z * sp, z1 = p.y * sp + p.z * cp;
  final x2 = p.x * cy + z1 * sy, z2 = -p.x * sy + z1 * cy;
  final x3 = x2 * cr - y1 * sr, y3 = x2 * sr + y1 * cr;
  // Virtual focal distance relative to frame width. Keep the near plane safe.
  final perspective = 3.2 / math.max(.8, 3.2 - z2);
  return ProjectedPoint(
    pose.center + Offset(x3, y3) * (pose.width * perspective),
    z2,
  );
}

class _Surface {
  final List<MeshPoint> points;
  final List<MeshPoint>? hole;
  final Color color;
  final Color? lowerColor;
  final int temple;
  const _Surface(this.points, this.color,
      {this.hole, this.lowerColor, this.temple = 0});
}

class _Style {
  final List<double> outline;
  final double opening, thickness;
  final Color rim, highlight, lens, lowerLens;
  final bool doubleBridge;
  const _Style(this.outline, this.opening, this.thickness, this.rim,
      this.highlight, this.lens, this.lowerLens,
      {this.doubleBridge = false});
}

// Each original frame has its own curved 3D model; matching catalog thumbnails.
// Cubic Bézier segments are sampled once to construct closed extruded rims.
const _styles = <String, _Style>{
  'classic_black': _Style([
    66,
    112,
    135,
    66,
    355,
    64,
    458,
    103,
    489,
    115,
    492,
    159,
    482,
    218,
    470,
    318,
    420,
    365,
    292,
    363,
    165,
    361,
    111,
    326,
    89,
    252,
    66,
    190,
    50,
    141,
    66,
    112,
  ], .84, .035, Color(0xff111319), Color(0xff484d54), Color(0xed0a1018),
      Color(0xca293141)),
  'optical_black': _Style([
    78,
    117,
    145,
    82,
    360,
    80,
    453,
    112,
    482,
    125,
    485,
    160,
    477,
    215,
    467,
    312,
    433,
    348,
    292,
    349,
    155,
    350,
    109,
    316,
    91,
    244,
    75,
    186,
    66,
    135,
    78,
    117,
  ], .925, .021, Color(0xff13171e), Color(0xff414853), Color(0x11bad9ec),
      Color(0x07ddefF8)),
  'blue_aviator': _Style([
    89,
    94,
    180,
    61,
    370,
    64,
    450,
    108,
    489,
    130,
    486,
    185,
    460,
    242,
    431,
    317,
    365,
    384,
    287,
    368,
    184,
    349,
    113,
    277,
    82,
    210,
    60,
    156,
    65,
    113,
    89,
    94,
  ], .96, .013, Color(0xffa79267), Color(0xffe6d4ad), Color(0xdc174f90),
      Color(0xaa5cb4dc),
      doubleBridge: true),
  'round_sun': _Style([
    284,
    59,
    416,
    59,
    492,
    129,
    492,
    215,
    492,
    316,
    406,
    375,
    285,
    375,
    160,
    375,
    76,
    310,
    76,
    215,
    76,
    121,
    159,
    59,
    284,
    59,
  ], .92, .028, Color(0xff251815), Color(0xff824d30), Color(0xe83d261f),
      Color(0xb6915f3f)),
  'soft_round': _Style([
    283,
    70,
    403,
    70,
    477,
    112,
    485,
    199,
    491,
    292,
    421,
    355,
    289,
    356,
    165,
    357,
    86,
    299,
    84,
    215,
    81,
    118,
    169,
    70,
    283,
    70,
  ], .94, .019, Color(0xff1c354e), Color(0xff567c94), Color(0x11b8daec),
      Color(0x09dff2fb)),
};

List<Offset> _sample(List<double> p) {
  final out = <Offset>[];
  var start = Offset(p[0], p[1]);
  for (var i = 2; i < p.length; i += 6) {
    final a = Offset(p[i], p[i + 1]),
        b = Offset(p[i + 2], p[i + 3]),
        end = Offset(p[i + 4], p[i + 5]);
    for (var j = 0; j < 9; j++) {
      final t = j / 9, r = 1 - t;
      out.add(start * (r * r * r) +
          a * (3 * r * r * t) +
          b * (3 * r * t * t) +
          end * (t * t * t));
    }
    start = end;
  }
  return out;
}

List<_Surface> _makeMesh(_Style s) {
  final out = <_Surface>[];
  final half = s.thickness / 2;
  final outline = _sample(s.outline);
  final sideColor = Color.lerp(s.rim, Colors.black, .24)!;
  for (final mirror in [false, true]) {
    List<MeshPoint> ring(double shrink, double z) => [
          for (final p in outline)
            MeshPoint(
                (mirror ? -1 : 1) * (284 + (p.dx - 284) * shrink - 512) / 1024,
                (215 + (p.dy - 215) * shrink - 210) / 1024,
                z),
        ];
    final outerFront = ring(1, half), innerFront = ring(s.opening, half);
    final outerBack = ring(1, -half), innerBack = ring(s.opening, -half);
    out.add(_Surface(outerBack, sideColor, hole: innerBack));
    for (var i = 0; i < outline.length; i++) {
      final j = (i + 1) % outline.length;
      out.add(_Surface(
          [outerFront[i], outerFront[j], outerBack[j], outerBack[i]],
          sideColor));
      out.add(_Surface(
          [innerFront[i], innerFront[j], innerBack[j], innerBack[i]], s.rim));
    }
    out.add(_Surface(ring(s.opening, 0), s.lens, lowerColor: s.lowerLens));
    out.add(
        _Surface(outerFront, s.highlight, hole: innerFront, lowerColor: s.rim));
  }

  // 3D box segments (bridge, hinges, and bent temple arms).
  void bar(MeshPoint a, MeshPoint b, double r, {int temple = 0}) {
    final dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z;
    final length = math.sqrt(dx * dx + dy * dy + dz * dz);
    if (length == 0) return;
    // Stable perpendicular cross section: use a vertical reference unless
    // the segment itself is vertical.
    final nx = dz, nz = -dx;
    final norm = math.sqrt(nx * nx + nz * nz);
    final ux = norm < .0001 ? r : nx * r / norm;
    final uz = norm < .0001 ? 0.0 : nz * r / norm;
    final vx = (dy * uz) * 1 / length;
    final vy = (dz * ux - dx * uz) / length;
    final vz = (-dy * ux) / length;
    List<MeshPoint> corners(MeshPoint p) => [
          for (final sign in const [
            [1, 1],
            [-1, 1],
            [-1, -1],
            [1, -1]
          ])
            MeshPoint(p.x + sign[0] * ux + sign[1] * vx, p.y + sign[1] * vy,
                p.z + sign[0] * uz + sign[1] * vz),
        ];
    final aa = corners(a), bb = corners(b);
    for (var j = 0; j < 4; j++) {
      final k = (j + 1) % 4;
      out.add(_Surface(
          [aa[j], aa[k], bb[k], bb[j]], j == 0 ? s.highlight : s.rim,
          temple: temple));
    }
    out.add(_Surface(aa, s.rim, temple: temple));
    out.add(_Surface(bb, sideColor, temple: temple));
  }

  final bridgeRadius = s.doubleBridge ? .006 : .011;
  var last = const MeshPoint(-.060, -.052, 0);
  for (var i = 1; i <= 8; i++) {
    final t = i / 8;
    final next =
        MeshPoint(-.060 + .120 * t, -.052 - .034 * math.sin(math.pi * t), 0);
    bar(last, next, bridgeRadius);
    last = next;
  }
  if (s.doubleBridge) {
    bar(const MeshPoint(-.075, -.105, 0), const MeshPoint(.075, -.105, 0),
        .004);
  }
  for (final side in [-1, 1]) {
    final a = MeshPoint(side * .420, -.067, 0);
    final hinge = MeshPoint(side * .475, -.067, -.018);
    final elbow = MeshPoint(side * .475, -.055, -.30);
    final ear = MeshPoint(side * .440, -.005, -.52);
    bar(a, hinge, .014);
    bar(hinge, elbow, .013, temple: side);
    bar(elbow, ear, .012, temple: side);
  }
  return out;
}

List<_Surface> _makeVariant(FrameVariant variant) {
  final base = _styles[variant.baseId]!;
  return _makeMesh(_Style(
      base.outline,
      variant.opening,
      variant.depth,
      Color(variant.rim),
      Color(variant.highlight),
      Color(variant.lens),
      Color(variant.lowerLens),
      doubleBridge: base.doubleBridge));
}

final _meshes = {
  for (final entry in _styles.entries) entry.key: _makeMesh(entry.value),
  for (final frame in weeklyFrames) frame.id: _makeVariant(frame.variant!),
};

class _ProjectedSurface {
  final _Surface source;
  final List<ProjectedPoint> points;
  final double depth;
  _ProjectedSurface(this.source, this.points)
      : depth =
            points.fold<double>(0, (sum, p) => sum + p.depth) / points.length;
}

/// Shared 3D renderer for camera, imported photos and full-size image export.
void drawGlasses3D(Canvas canvas, FacePose pose, GlassesFrame frame) {
  if (!pose.width.isFinite || pose.width <= 0) return;
  final surfaces = _meshes[frame.id] ?? _meshes.values.first;
  final projected = <_ProjectedSurface>[];
  for (final s in surfaces) {
    // Approximate face occlusion: the far temple sits behind the face.
    // At frontal angles both rear arms are hidden by the head.
    if (s.temple != 0 && (pose.yaw.abs() < .14 || s.temple * pose.yaw > 0)) {
      continue;
    }
    projected.add(_ProjectedSurface(
        s, [for (final p in s.points) projectGlassesPoint(p, pose)]));
  }
  projected.sort((a, b) => a.depth.compareTo(b.depth));
  for (final s in projected) {
    final path = Path()..fillType = PathFillType.evenOdd;
    path.addPolygon([for (final p in s.points) p.offset], true);
    final hole = s.source.hole;
    if (hole != null) {
      path.addPolygon(
          [for (final p in hole) projectGlassesPoint(p, pose).offset], true);
    }
    final paint = Paint()
      ..isAntiAlias = true
      ..color = s.source.color;
    if (s.source.lowerColor != null) {
      final bounds = path.getBounds();
      if (bounds.height > 0) {
        paint.shader = LinearGradient(
                colors: [s.source.color, s.source.lowerColor!],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter)
            .createShader(bounds);
      }
    }
    canvas.drawPath(path, paint);
  }
}

class Glasses3DPainter extends CustomPainter {
  final FacePose pose;
  final GlassesFrame frame;
  final Rect source, destination;
  const Glasses3DPainter(this.pose, this.frame, this.source, this.destination);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(destination.left, destination.top);
    canvas.scale(
        destination.width / source.width, destination.height / source.height);
    canvas.translate(-source.left, -source.top);
    drawGlasses3D(canvas, pose, frame);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant Glasses3DPainter oldDelegate) =>
      oldDelegate.pose != pose ||
      oldDelegate.frame != frame ||
      oldDelegate.source != source ||
      oldDelegate.destination != destination;
}
