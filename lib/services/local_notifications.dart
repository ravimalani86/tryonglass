import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'style_profile.dart';

class LocalNotifications extends ChangeNotifier {
  LocalNotifications._();
  static final instance = LocalNotifications._();
  static const channel = MethodChannel('try_on_glass/weekly_notifications');
  bool _enabled = false;
  bool get enabled => _enabled;
  void _update(bool value) {
    if (_enabled != value) {
      _enabled = value;
      notifyListeners();
    }
  }

  Map<String, int> payload(WeeklySchedule schedule) => {
        'nextAt': schedule.nextAt.millisecondsSinceEpoch,
        'nextWeek': schedule.week + 1
      };
  Future<bool> setEnabled(bool value) async {
    final result = await channel.invokeMethod<bool>(
        value ? 'enable' : 'disable',
        value ? payload(StyleProfile.instance.schedule) : null);
    _update(result ?? false);
    return _enabled;
  }

  Future<void> sync() async {
    try {
      final result = await channel.invokeMethod<bool>(
          'sync', payload(StyleProfile.instance.schedule));
      _update(result ?? false);
    } catch (_) {
      _update(false);
    }
  }
}
