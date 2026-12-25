import 'package:flutter/material.dart';
import '../models/glasses.dart';
import 'glasses_3d.dart';

/// Draws the actual procedural model for new designs and custom colors.
/// Original PNG thumbnails remain available for the original catalog.
class FrameThumbnail extends StatelessWidget {
  final GlassesFrame frame;
  final double? width, height;
  final bool forceMesh;
  const FrameThumbnail(this.frame,
      {super.key, this.width, this.height, this.forceMesh = false});
  @override
  Widget build(BuildContext context) {
    if (frame.hasBundledThumbnail && !frame.hasCustomColors && !forceMesh) {
      return Image.asset(frame.asset,
          width: width, height: height, fit: BoxFit.contain);
    }
    return SizedBox(
        width: width,
        height: height,
        child: AspectRatio(
            aspectRatio: 2.4,
            child: CustomPaint(painter: _ThumbnailPainter(frame))));
  }
}

class _ThumbnailPainter extends CustomPainter {
  final GlassesFrame frame;
  const _ThumbnailPainter(this.frame);
  @override
  void paint(Canvas canvas, Size size) {
    final width = (size.width * .84).clamp(0.0, size.height * 2.05);
    drawGlasses3D(
        canvas,
        FacePose(size.center(Offset.zero), width, 0, yaw: .10, pitch: .04),
        frame);
  }

  @override
  bool shouldRepaint(covariant _ThumbnailPainter oldDelegate) =>
      oldDelegate.frame != frame;
}
