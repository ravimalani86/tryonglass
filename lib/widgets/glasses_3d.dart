import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';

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
ProjectedPoint projectGlassesPoint(MeshPoint p, FacePose pose) =>
    _Projection(pose).project(p);

/// Compute trigonometry once per paint, and reuse shared mesh vertices.
class _Projection {
  final FacePose pose;
  late final double cy = math.cos(pose.yaw), sy = math.sin(pose.yaw);
  late final double cp = math.cos(pose.pitch), sp = math.sin(pose.pitch);
  late final double cr = math.cos(pose.rotation), sr = math.sin(pose.rotation);
  final _cache = <MeshPoint, ProjectedPoint>{};
  _Projection(this.pose);
  ProjectedPoint project(MeshPoint p) => _cache.putIfAbsent(p, () {
        final y1 = p.y * cp - p.z * sp, z1 = p.y * sp + p.z * cp;
        final x2 = p.x * cy + z1 * sy, z2 = -p.x * sy + z1 * cy;
        final x3 = x2 * cr - y1 * sr, y3 = x2 * sr + y1 * cr;
        final perspective = 3.2 / math.max(.8, 3.2 - z2);
        return ProjectedPoint(
            pose.center + Offset(x3, y3) * (pose.width * perspective), z2);
      });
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
  'cat_eye': _Style([
    66,
    83,
    135,
    90,
    350,
    90,
    458,
    118,
    490,
    131,
    493,
    172,
    476,
    225,
    447,
    315,
    350,
    361,
    260,
    338,
    155,
    315,
    109,
    248,
    84,
    164,
    66,
    110,
    61,
    83,
    66,
    83
  ], .885, .027, Color(0xff353038), Color(0xff9e7285), Color(0x10cee9f6),
      Color(0x05f0f8ff)),
  'rectangle': _Style([
    75,
    124,
    125,
    104,
    384,
    104,
    458,
    121,
    483,
    126,
    487,
    151,
    484,
    185,
    480,
    269,
    459,
    300,
    421,
    308,
    350,
    320,
    164,
    319,
    107,
    299,
    82,
    281,
    67,
    149,
    75,
    124
  ], .925, .024, Color(0xff20252e), Color(0xffa4b5bd), Color(0x10cee9f6),
      Color(0x05f0f8ff)),
  'hexagon': _Style([
    101,
    108,
    160,
    93,
    358,
    93,
    415,
    108,
    452,
    135,
    478,
    165,
    482,
    211,
    466,
    265,
    437,
    306,
    408,
    331,
    320,
    348,
    198,
    348,
    151,
    331,
    110,
    304,
    75,
    251,
    71,
    206,
    72,
    160,
    85,
    132,
    101,
    108
  ], .96, .015, Color(0xff7c6957), Color(0xffd8c7a7), Color(0x10cee9f6),
      Color(0x05f0f8ff)),
  'browline': _Style([
    65,
    115,
    142,
    76,
    362,
    71,
    460,
    110,
    482,
    123,
    490,
    145,
    482,
    212,
    478,
    300,
    418,
    350,
    287,
    350,
    159,
    350,
    99,
    309,
    83,
    244,
    68,
    185,
    56,
    138,
    65,
    115
  ], .895, .026, Color(0xff27222a), Color(0xff826b58), Color(0x10cee9f6),
      Color(0x05f0f8ff)),
  'oval': _Style([
    284,
    108,
    402,
    108,
    485,
    149,
    485,
    215,
    485,
    282,
    402,
    326,
    284,
    326,
    165,
    326,
    83,
    282,
    83,
    215,
    83,
    149,
    165,
    108,
    284,
    108
  ], .95, .019, Color(0xff586975), Color(0xffc0d5e1), Color(0x10cee9f6),
      Color(0x05f0f8ff)),
  'square_sun': _Style([
    87,
    76,
    160,
    63,
    371,
    63,
    456,
    82,
    480,
    91,
    489,
    124,
    488,
    168,
    485,
    285,
    463,
    357,
    431,
    371,
    358,
    389,
    163,
    389,
    119,
    364,
    78,
    341,
    64,
    118,
    87,
    76
  ], .875, .034, Color(0xff252832), Color(0xff656c79), Color(0xe2212934),
      Color(0xbc535c67)),
  'navigator': _Style([
    76,
    90,
    145,
    71,
    372,
    72,
    453,
    94,
    480,
    112,
    491,
    150,
    482,
    214,
    471,
    310,
    433,
    350,
    389,
    356,
    294,
    365,
    173,
    356,
    122,
    326,
    81,
    289,
    55,
    136,
    76,
    90
  ], .95, .019, Color(0xff8c7850), Color(0xffe7d8aa), Color(0xd3224e75),
      Color(0xaa82b6d1),
      doubleBridge: true),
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

/// Build on demand and evict old meshes so the expanded catalog does not
/// allocate every model at startup. Custom colors are part of the cache key.
final _meshes = <String, List<_Surface>>{};
List<_Surface> _meshFor(GlassesFrame frame) {
  final key = '${frame.id}:${frame.rimOverride}:${frame.lensOverride?.name}';
  final cached = _meshes.remove(key);
  if (cached != null) {
    _meshes[key] = cached;
    return cached;
  }
  final v = frame.variant;
  final base = _styles[frame.modelId] ?? _styles.values.first;
  final rim = frame.rimOverride == null
      ? (v == null ? base.rim : Color(v.rim))
      : Color(frame.rimOverride!);
  final highlight = frame.rimOverride == null
      ? (v == null ? base.highlight : Color(v.highlight))
      : Color.lerp(rim, Colors.white, .34)!;
  final lens = frame.lensOverride == null
      ? (v == null ? base.lens : Color(v.lens))
      : Color(frame.lensOverride!.top);
  final lower = frame.lensOverride == null
      ? (v == null ? base.lowerLens : Color(v.lowerLens))
      : Color(frame.lensOverride!.bottom);
  final mesh = _makeMesh(_Style(base.outline, v?.opening ?? base.opening,
      v?.depth ?? base.thickness, rim, highlight, lens, lower,
      doubleBridge: base.doubleBridge));
  if (_meshes.length >= 36) _meshes.remove(_meshes.keys.first);
  _meshes[key] = mesh;
  return mesh;
}

class _ProjectedSurface {
  final _Surface source;
  final List<ProjectedPoint> points;
  final double depth;
  _ProjectedSurface(this.source, this.points)
      : depth =
            points.fold<double>(0, (sum, p) => sum + p.depth) / points.length;
}

/// Use the detected silhouette for temple occlusion. Front rims/lenses
/// are intentionally not clipped: they sit in front of the actual face.
Path? faceSilhouette(FacePose pose) {
  if (pose.contour.length < 12 || pose.contour.any((p) => !p.isFinite))
    return null;
  final path = Path()..addPolygon(pose.contour, true);
  final b = path.getBounds();
  if (b.width < pose.width * .20 || b.height < pose.width * .25) return null;
  return path;
}

Color _lit(Color base, SceneLight light, double side, double depth) {
  final gain = (.68 +
          .52 * light.brightness +
          .15 * light.direction * side +
          .10 * depth)
      .clamp(.58, 1.25);
  int channel(double value) => (value * 255 * gain).round().clamp(0, 255);
  return Color.fromARGB((base.a * 255).round(), channel(base.r),
      channel(base.g), channel(base.b));
}

/// Shared 3D renderer for camera, imported photos and full-size image export.
void drawGlasses3D(Canvas canvas, FacePose pose, GlassesFrame frame) {
  if (!pose.width.isFinite || pose.width <= 0 || !pose.center.isFinite) return;
  final surfaces = _meshFor(frame);
  final projection = _Projection(pose);
  final silhouette = faceSilhouette(pose);
  Path? outside;
  if (silhouette != null) {
    // Only clip the side arms; the front hinge/bridge remains visible.
    outside = Path()..fillType = PathFillType.evenOdd;
    outside.addRect(Rect.fromCenter(
        center: pose.center, width: pose.width * 8, height: pose.width * 8));
    outside.addPath(silhouette, Offset.zero);
  }
  final projected = <_ProjectedSurface>[];
  for (final s in surfaces) {
    if (s.temple != 0 && (pose.yaw.abs() < .12 || s.temple * pose.yaw > 0)) {
      continue;
    }
    projected.add(_ProjectedSurface(
        s, [for (final p in s.points) projection.project(p)]));
  }
  projected.sort((a, b) => a.depth.compareTo(b.depth));
  Path pathFor(_ProjectedSurface s) {
    final path = Path()..fillType = PathFillType.evenOdd;
    path.addPolygon([for (final p in s.points) p.offset], true);
    final hole = s.source.hole;
    if (hole != null) {
      path.addPolygon(
          [for (final p in hole) projection.project(p).offset], true);
    }
    return path;
  }

  // Subtle contact shadows from front rims only, on the detected skin region.
  if (silhouette != null) {
    canvas.save();
    canvas.clipPath(silhouette);
    final shadow = Paint()
      ..color =
          Colors.black.withValues(alpha: .10 + .07 * pose.light.brightness)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, pose.width * .005)
      ..isAntiAlias = true;
    final shift =
        Offset(-pose.light.direction * pose.width * .008, pose.width * .013);
    for (final s in projected) {
      if (s.source.hole != null && s.source.lowerColor != null) {
        canvas.drawPath(pathFor(s).shift(shift), shadow);
      }
    }
    canvas.restore();
  }

  final paint = Paint()..isAntiAlias = true;
  for (final s in projected) {
    final path = pathFor(s);
    final bounds = path.getBounds();
    final side = ((bounds.center.dx - pose.center.dx) / (pose.width * .5))
        .clamp(-1.0, 1.0)
        .toDouble();
    final lens = s.source.hole == null && s.source.lowerColor != null;
    final c =
        lens ? s.source.color : _lit(s.source.color, pose.light, side, s.depth);
    paint.color = c;
    paint.shader = null;
    if (s.source.lowerColor != null && bounds.height > 0) {
      final lower = lens
          ? s.source.lowerColor!
          : _lit(s.source.lowerColor!, pose.light, side, s.depth);
      paint.shader = LinearGradient(
              colors: [c, lower],
              begin: Alignment(-pose.light.direction * .55, -1),
              end: Alignment(pose.light.direction * .55, 1))
          .createShader(bounds);
    }
    if (outside != null && s.source.temple != 0) {
      canvas.save();
      canvas.clipPath(outside);
    }
    canvas.drawPath(path, paint);
    // Transparent, view-dependent reflection over the tint; no opaque fill
    // for clear lenses. Draw within the lens geometry to avoid spill.
    if (lens && bounds.width > 0 && bounds.height > 0) {
      final reflection = (.025 + pose.light.brightness * .075) *
          (1 - pose.yaw.abs() * .22).clamp(.55, 1.0);
      paint
        ..color = Colors.white
        ..shader = LinearGradient(
                colors: [
              Colors.white.withValues(alpha: reflection),
              Colors.white.withValues(alpha: reflection * .22),
              Colors.transparent,
              Colors.transparent
            ],
                stops: const [
              0,
              .19,
              .42,
              1
            ],
                begin:
                    Alignment(-pose.light.direction * .8 - pose.yaw * .25, -1),
                end: const Alignment(.55, 1))
            .createShader(bounds);
      canvas.drawPath(path, paint);
    }
    if (outside != null && s.source.temple != 0) canvas.restore();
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

/// Draw every person's independent style, far to near. No selection badges
/// or UI controls are included in saved images.
void drawGroupGlasses(Canvas canvas, List<FaceLook> looks) {
  final sorted = looks.take(maxTryOnFaces).toList()
    ..sort((a, b) => a.face.pose.width.compareTo(b.face.pose.width));
  for (final look in sorted) {
    drawGlasses3D(canvas, look.pose, look.style.frame);
  }
}

class GroupGlassesPainter extends CustomPainter {
  final List<FaceLook> looks;
  final Rect source, destination;
  final bool showNumbers;
  final int? selectedId;
  const GroupGlassesPainter(this.looks, this.source, this.destination,
      {this.showNumbers = false, this.selectedId});
  @override
  void paint(Canvas canvas, Size size) {
    if (source.isEmpty || destination.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final sx = destination.width / source.width;
    final sy = destination.height / source.height;
    canvas.translate(destination.left, destination.top);
    canvas.scale(sx, sy);
    canvas.translate(-source.left, -source.top);
    drawGroupGlasses(canvas, looks);
    canvas.restore();
    if (!showNumbers || looks.length < 2) return;
    for (final look in looks) {
      // Place small numeric markers above the forehead; keep visible face
      // markers inside the preview when the person is close to an edge.
      final pose = look.face.pose;
      final x = destination.left + (pose.center.dx - source.left) * sx;
      final y = destination.top + (pose.center.dy - source.top) * sy;
      if (x < destination.left ||
          x > destination.right ||
          y < destination.top ||
          y > destination.bottom) continue;
      final center = Offset(
          x.clamp(14.0, math.max(14.0, size.width - 14)),
          (y - pose.width * sy * .27)
              .clamp(14.0, math.max(14.0, size.height - 14)));
      canvas.drawCircle(
          center,
          12,
          Paint()
            ..color = selectedId == look.face.id
                ? const Color(0xff1766eb)
                : const Color(0xd900142d));
      canvas.drawCircle(
          center,
          12,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      final text = TextPainter(
          text: TextSpan(
              text: '${look.face.number}',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
          textDirection: TextDirection.ltr)
        ..layout();
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant GroupGlassesPainter oldDelegate) =>
      oldDelegate.looks != looks ||
      oldDelegate.source != source ||
      oldDelegate.destination != destination ||
      oldDelegate.showNumbers != showNumbers ||
      oldDelegate.selectedId != selectedId;
}
