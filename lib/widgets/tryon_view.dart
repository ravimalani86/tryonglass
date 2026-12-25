import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';
import 'glasses_3d.dart';

/// Display both the native preview and overlay with the same center-crop
/// mapping. When stream and preview aspect ratios differ, map the detector
/// coordinates to the preview's aspect ratio before applying the screen fit.
class TryOnView extends StatelessWidget {
  final Widget image;
  final Size sourceSize;
  final Size? previewSize;
  final FacePose? pose;
  final ValueListenable<FacePose?>? livePose;
  final List<FaceLook>? groupLooks;
  final ValueListenable<List<FaceLook>>? liveLooks;
  final bool showFaceNumbers;
  final int? selectedFaceId;
  final GlassesFrame frame;
  final Adjustment adjustment;
  final BoxFit fit;
  final Widget? foreground;
  const TryOnView({
    super.key,
    required this.image,
    required this.sourceSize,
    this.previewSize,
    required this.pose,
    this.livePose,
    this.groupLooks,
    this.liveLooks,
    this.showFaceNumbers = false,
    this.selectedFaceId,
    required this.frame,
    required this.adjustment,
    this.fit = BoxFit.contain,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final view = constraints.biggest;
          final preview = previewSize ?? sourceSize;
          final fitted = applyBoxFit(fit, preview, view);
          final dest =
              Alignment.center.inscribe(fitted.destination, Offset.zero & view);
          final previewCrop =
              Alignment.center.inscribe(fitted.source, Offset.zero & preview);
          final detectorCrop = Alignment.center.inscribe(
              applyBoxFit(BoxFit.cover, sourceSize, preview).source,
              Offset.zero & sourceSize);
          final src = Rect.fromLTWH(
            detectorCrop.left +
                previewCrop.left / preview.width * detectorCrop.width,
            detectorCrop.top +
                previewCrop.top / preview.height * detectorCrop.height,
            previewCrop.width / preview.width * detectorCrop.width,
            previewCrop.height / preview.height * detectorCrop.height,
          );
          Widget overlay(FacePose? current) => current == null
              ? const SizedBox.expand()
              : IgnorePointer(
                  child: CustomPaint(
                      painter: Glasses3DPainter(
                          current.adjusted(adjustment), frame, src, dest)));
          Widget groupOverlay(List<FaceLook> looks) => looks.isEmpty
              ? const SizedBox.expand()
              : IgnorePointer(
                  child: CustomPaint(
                      painter: GroupGlassesPainter(looks, src, dest,
                          showNumbers: showFaceNumbers,
                          selectedId: selectedFaceId)));
          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: const Color(0xFFE4ECF4),
                  child: FittedBox(
                    fit: fit,
                    child: SizedBox(
                        width: preview.width,
                        height: preview.height,
                        child: image),
                  ),
                ),
                RepaintBoundary(
                    child: liveLooks != null
                        ? ValueListenableBuilder<List<FaceLook>>(
                            valueListenable: liveLooks!,
                            builder: (_, looks, __) => groupOverlay(looks))
                        : groupLooks != null
                            ? groupOverlay(groupLooks!)
                            : livePose == null
                                ? overlay(pose)
                                : ValueListenableBuilder<FacePose?>(
                                    valueListenable: livePose!,
                                    builder: (_, current, __) =>
                                        overlay(current))),
                if (foreground != null) foreground!,
              ],
            ),
          );
        },
      );
}
