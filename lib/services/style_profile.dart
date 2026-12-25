import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/face_shape.dart';
import '../models/glasses.dart';

/// An eight-week local release schedule. After the final drop, existing styles
/// rotate as weekly picks, never labelled newly unlocked. Uses device time only.
class WeeklySchedule {
  static const dropWeeks = 8;
  final DateTime startedAt, now;
  final int previousWeek;
  const WeeklySchedule(this.startedAt, this.now, {this.previousWeek = 1});
  int get week => math.max(previousWeek,
      math.max(1, now.toUtc().difference(startedAt.toUtc()).inDays ~/ 7 + 1));
  int get unlockedWeek => math.min(week, dropWeeks);
  bool get isNewDrop => week <= dropWeeks;
  int get featuredWeek => (week - 1) % dropWeeks + 1;
  DateTime get nextAt => startedAt.toUtc().add(Duration(days: week * 7));
  int get remainingDays =>
      math.max(0, (nextAt.difference(now.toUtc()).inMinutes / 1440).ceil());
  List<GlassesFrame> get available => allFrames
      .where((f) => f.unlockWeek <= unlockedWeek)
      .toList(growable: false);
  List<GlassesFrame> get featured => weeklyFrames
      .where((f) => f.unlockWeek == featuredWeek)
      .toList(growable: false);
}

class StyleProfile extends ChangeNotifier {
  StyleProfile._();
  static final instance = StyleProfile._();
  SharedPreferences? _prefs;
  DateTime _startedAt = DateTime.now().toUtc(), _now = DateTime.now().toUtc();
  int _week = 1;
  FaceShape? _shape;
  FrameCategory? _category;
  static const _startKey = 'weekly_collection_start_utc';
  static const _weekKey = 'weekly_collection_high_water';
  static const _shapeKey = 'style_face_shape';
  static const _categoryKey = 'style_preferred_category';
  FaceShape? get shape => _shape;
  FrameCategory? get category => _category;
  WeeklySchedule get schedule =>
      WeeklySchedule(_startedAt, _now, previousWeek: _week);
  List<GlassesFrame> get available => schedule.available;
  List<GlassesFrame> get recommended => _shape == null
      ? const []
      : recommendFrames(_shape!, available, preferredCategory: _category);

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    _now = DateTime.now().toUtc();
    _startedAt = DateTime.fromMillisecondsSinceEpoch(
        p.getInt(_startKey) ?? _now.millisecondsSinceEpoch,
        isUtc: true);
    if (p.getInt(_startKey) == null)
      await p.setInt(_startKey, _startedAt.millisecondsSinceEpoch);
    _week = math.max(1, p.getInt(_weekKey) ?? 1);
    _shape = FaceShape.values
        .where((s) => s.name == p.getString(_shapeKey))
        .firstOrNull;
    _category = FrameCategory.values
        .where((s) => s.name == p.getString(_categoryKey))
        .firstOrNull;
    await refresh();
    notifyListeners();
  }

  Future<void> refresh({DateTime? now}) async {
    final before = schedule.week, beforeDays = schedule.remainingDays;
    _now = (now ?? DateTime.now()).toUtc();
    final next = schedule.week;
    if (next > _week) {
      _week = next;
      await _prefs?.setInt(_weekKey, _week);
    }
    if (next != before || schedule.remainingDays != beforeDays)
      notifyListeners();
  }

  Future<void> save(FaceShape shape, FrameCategory? category) async {
    _shape = shape;
    _category = category;
    notifyListeners();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.setString(_shapeKey, shape.name);
    if (category == null) {
      await prefs.remove(_categoryKey);
    } else {
      await prefs.setString(_categoryKey, category.name);
    }
  }

  Future<void> clear() async {
    _shape = null;
    _category = null;
    notifyListeners();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.remove(_shapeKey);
    await prefs.remove(_categoryKey);
  }
}
