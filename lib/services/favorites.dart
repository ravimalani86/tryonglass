import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Favorites extends ChangeNotifier {
  Favorites._();
  static final instance = Favorites._();
  static const _key = 'favorite_frames';
  final Set<String> _ids = {};
  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _ids
      ..clear()
      ..addAll(_prefs!.getStringList(_key) ?? []);
    notifyListeners();
  }

  bool contains(String id) => _ids.contains(id);

  Future<void> toggle(String id) async {
    if (!_ids.remove(id)) _ids.add(id);
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setStringList(_key, _ids.toList());
  }
}
