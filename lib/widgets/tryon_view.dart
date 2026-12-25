import 'package:flutter/material.dart';
import '../models/glasses.dart';
import 'glasses_3d.dart';

/// The camera and photo use the same fit geometry as their glasses overlay.
/// This avoids placing the frames using unscaled preview coordinates.
class TryOnView extends StatelessWidget {
  final Widget image;
  final Size sourceSize;
  final FacePose? pose;
  final GlassesFrame frame;
  final Adjustment adjustment;
  final BoxFit fit;
  final Widget? foreground;
  const TryOnView({
    super.key,
    required this.image,
    required this.sourceSize,
    required this.pose,
    required this.frame,
    required this.adjustment,
    this.fit = BoxFit.contain,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final view = constraints.biggest;
          final fitted = applyBoxFit(fit, sourceSize, view);
          final src = Alignment.center
              .inscribe(fitted.source, Offset.zero & sourceSize);
          final dest =
              Alignment.center.inscribe(fitted.destination, Offset.zero & view);
          final adjusted = pose?.adjusted(adjustment);
          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: const Color(0xFFE4ECF4),
                  child: FittedBox(
                    fit: fit,
                    child: SizedBox(
                        width: sourceSize.width,
                        height: sourceSize.height,
                        child: image),
                  ),
                ),
                if (adjusted != null)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: Glasses3DPainter(adjusted, frame, src, dest),
                    ),
                  ),
                if (foreground != null) foreground!,
              ],
            ),
          );
        },
      );
}
