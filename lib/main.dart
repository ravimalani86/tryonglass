import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/favorites.dart';
import 'services/frame_colors.dart';
import 'services/style_profile.dart';
import 'services/local_notifications.dart';
import 'screens/splash_screen.dart';
import 'widgets/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: background,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  try {
    await Favorites.instance.load();
  } catch (_) {}
  try {
    await StyleProfile.instance.load();
  } catch (_) {}
  try {
    await FrameColors.instance.load();
  } catch (_) {}
  await LocalNotifications.instance.sync();
  runApp(const TryOnGlassApp());
}

class TryOnGlassApp extends StatelessWidget {
  const TryOnGlassApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Try On Glass',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: const SplashScreen(),
      );
}
