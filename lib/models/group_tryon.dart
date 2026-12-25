import 'package:flutter/material.dart';
import 'glasses.dart';

const maxTryOnFaces = 4;

/// Ephemeral detector observation. Native tracking IDs are session-local,
/// not biometric identity records.
class FaceObservation {
  final FacePose pose;
  final Rect bounds;
  final int? trackingId;
  const FaceObservation(this.pose, this.bounds, {this.trackingId});
}

class GroupFace {
  final int id, number;
  final FacePose pose;
  const GroupFace(this.id, this.number, this.pose);
}

class FaceStyle {
  final GlassesFrame frame;
  final Adjustment adjustment;
  const FaceStyle(this.frame, [this.adjustment = const Adjustment()]);
  FaceStyle withFrame(GlassesFrame f) => FaceStyle(f, adjustment);
  FaceStyle withAdjustment(Adjustment a) => FaceStyle(frame, a);
}

class FaceLook {
  final GroupFace face;
  final FaceStyle style;
  const FaceLook(this.face, this.style);
  FacePose get pose => face.pose.adjusted(style.adjustment);
}

List<GroupFace> photoFaces(List<FacePose> poses) => [
      for (final (i, p) in poses.take(maxTryOnFaces).indexed)
        GroupFace(i + 1, i + 1, p)
    ];

/// The All selection changes every visible face and the default for newcomers.
/// Individual selections are independent, even when two people use the same
/// frame model with different colors. Departed live IDs are removed.
class GroupEditor {
  FaceStyle _default;
  final _overrides = <int, FaceStyle>{};
  List<GroupFace> _faces = const [];
  int? selectedId;
  GroupEditor(GlassesFrame frame, [Adjustment adjustment = const Adjustment()])
      : _default = FaceStyle(frame, adjustment);

  List<GroupFace> get faces => _faces;
  FaceStyle get defaultStyle => _default;
  FaceStyle styleFor(int id) => _overrides[id] ?? _default;
  FaceStyle get selectedStyle =>
      selectedId == null ? _default : styleFor(selectedId!);
  List<FaceLook> get looks =>
      [for (final face in _faces) FaceLook(face, styleFor(face.id))];

  void replaceFaces(List<GroupFace> faces) {
    _faces = List.unmodifiable(faces.take(maxTryOnFaces));
    final ids = _faces.map((f) => f.id).toSet();
    _overrides.removeWhere((id, _) => !ids.contains(id));
    if (!ids.contains(selectedId)) selectedId = null;
  }

  void select(int? id) {
    selectedId = _faces.any((f) => f.id == id) ? id : null;
  }

  void seedStyles(Iterable<FaceLook> looks) {
    for (final look in looks) {
      if (_faces.any((f) => f.id == look.face.id)) {
        _overrides[look.face.id] = look.style;
      }
    }
  }

  void setFrame(GlassesFrame frame, {int? targetId, bool all = false}) {
    final id = all ? null : targetId ?? selectedId;
    if (id == null) {
      _default = _default.withFrame(frame);
      _overrides.updateAll((_, value) => value.withFrame(frame));
    } else if (_faces.any((f) => f.id == id)) {
      _overrides[id] = styleFor(id).withFrame(frame);
    }
  }

  void setAdjustment(Adjustment adjustment, {int? targetId, bool all = false}) {
    final id = all ? null : targetId ?? selectedId;
    if (id == null) {
      _default = _default.withAdjustment(adjustment);
      _overrides.updateAll((_, value) => value.withAdjustment(adjustment));
    } else if (_faces.any((f) => f.id == id)) {
      _overrides[id] = styleFor(id).withAdjustment(adjustment);
    }
  }
}
