import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/glasses.dart';

/// Per-design color choices, stored locally. Original designs stay immutable.
class FrameColors extends ChangeNotifier {
  FrameColors._();
  static final instance = FrameColors._();
  static const _key = 'custom_frame_colors_v1';
  final _values = <String, ({int? rim, LensTint? lens})>{};
  SharedPreferences? _prefs;
  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _values.clear();
    try {
      final data =
          jsonDecode(_prefs?.getString(_key) ?? '{}') as Map<String, dynamic>;
      for (final entry in data.entries) {
        final v = entry.value as Map<String, dynamic>;
        final rim = v['rim'];
        final lens =
            LensTint.values.where((e) => e.name == v['lens']).firstOrNull;
        if (rim is int || lens != null)
          _values[entry.key] = (rim: rim is int ? rim : null, lens: lens);
      }
    } catch (_) {}
    notifyListeners();
  }

  GlassesFrame apply(GlassesFrame frame) {
    if (frame.hasCustomColors) return frame;
    final saved = _values[frame.id];
    return saved == null
        ? frame
        : frame.withColors(rim: saved.rim, lens: saved.lens);
  }

  Future<void> save(GlassesFrame frame) async {
    if (frame.hasCustomColors) {
      _values[frame.id] = (rim: frame.rimOverride, lens: frame.lensOverride);
    } else {
      _values.remove(frame.id);
    }
    notifyListeners();
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs!.setString(
          _key,
          jsonEncode({
            for (final e in _values.entries)
              e.key: {'rim': e.value.rim, 'lens': e.value.lens?.name}
          }));
    } catch (_) {}
  }
}
