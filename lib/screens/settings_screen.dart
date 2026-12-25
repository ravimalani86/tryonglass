import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/ads.dart';
import '../services/local_notifications.dart';
import '../widgets/theme.dart';

class StoreConfig {
  // This is a proposed application ID; configure it before release.
  static const applicationId = 'com.tryonglass.try_on_glass';
  static const published = false;
  static const developerPageUrl = '';
  static String get storeUrl =>
      'https://play.google.com/store/apps/details?id=$applicationId';
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _openUrl(BuildContext context, String value) async {
    if (value.isEmpty) {
      message(context, 'This link will be available after publishing.');
      return;
    }
    try {
      final ok = await launchUrl(Uri.parse(value),
          mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) message(context, 'Could not open the link.');
    } catch (_) {
      if (context.mounted) message(context, 'Could not open the link.');
    }
  }

  void _document(BuildContext context, String title, String text) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(title)),
                  body: SafeArea(
                      child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: Text(text,
                        style: const TextStyle(fontSize: 16, height: 1.6)),
                  )),
                )));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: SafeArea(
            child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            _SettingTile(
                icon: Icons.star_border_rounded,
                title: 'Rate Us',
                onTap: () => _openUrl(context,
                    StoreConfig.published ? StoreConfig.storeUrl : '')),
            _SettingTile(
                icon: Icons.share_outlined,
                title: 'Share App',
                onTap: () => Share.share(
                    'Try On Glass – virtually try on your favorite glasses!'
                    '${StoreConfig.published ? '\n${StoreConfig.storeUrl}' : ''}')),
            _SettingTile(
                icon: Icons.grid_view_rounded,
                title: 'More Apps',
                onTap: () => _openUrl(context, StoreConfig.developerPageUrl)),
            const _NotificationSetting(),
            _SettingTile(
                icon: Icons.verified_user_outlined,
                title: 'Privacy Policy',
                onTap: () => _document(context, 'Privacy Policy', _privacy)),
            _SettingTile(
                icon: Icons.description_outlined,
                title: 'Terms & Conditions',
                onTap: () => _document(context, 'Terms & Conditions', _terms)),
            ListenableBuilder(
                listenable: Ads.instance,
                builder: (_, __) => Ads.instance.privacyRequired
                    ? _SettingTile(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Advertising Privacy Choices',
                        onTap: () async {
                          try {
                            await Ads.instance.privacyOptions();
                          } catch (_) {
                            if (context.mounted)
                              message(context,
                                  'Privacy choices are currently unavailable.');
                          }
                        })
                    : const SizedBox.shrink()),
            const SizedBox(height: 22),
            const Center(
                child: Text('Version 1.6.0',
                    style: TextStyle(color: Color(0xFF7A8598), fontSize: 12))),
          ],
        )),
      );
}

class _NotificationSetting extends StatefulWidget {
  const _NotificationSetting();
  @override
  State<_NotificationSetting> createState() => _NotificationSettingState();
}

class _NotificationSettingState extends State<_NotificationSetting> {
  bool _busy = false;
  final notifications = LocalNotifications.instance;
  Future<void> _toggle(bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final enabled = await notifications.setEnabled(value);
      if (value && !enabled && mounted)
        message(context,
            'Allow notifications in Android settings to receive weekly reminders.');
    } catch (_) {
      if (mounted) message(context, 'Could not update reminders.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: DecoratedBox(
          decoration: whiteCard(),
          child: ListenableBuilder(
              listenable: notifications,
              builder: (context, _) => SwitchListTile(
                    secondary:
                        const Icon(Icons.notifications_outlined, color: blue),
                    title: const Text('Weekly reminders',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('One local notification per week',
                        style: TextStyle(fontSize: 12)),
                    value: notifications.enabled,
                    onChanged: _busy ? null : _toggle,
                  ))));
}

class _SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _SettingTile(
      {required this.icon, required this.title, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: DecoratedBox(
            decoration: whiteCard(),
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                onTap: onTap,
                leading: Icon(icon, color: blue, size: 25),
                title: Text(title,
                    style: const TextStyle(
                        fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right, color: ink),
                contentPadding: const EdgeInsets.symmetric(horizontal: 17),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17)),
              ),
            )),
      );
}

const _privacy = '''Camera and photos

Try On Glass processes camera frames and selected photos on your device to position glasses. The app does not upload these photos or camera frames to its own server.

Photos you save are stored on your device. Photos you share are sent through the sharing app that you choose. Gallery selection and camera access are only used when you choose these features.

Advertising

The app uses Google AdMob. Its SDK may process device identifiers, advertising data and other information under Google's privacy policies. If required, you can manage advertising choices through the app's privacy options.

Multi-face try-on uses up to four temporary face tracks on your device. The person numbers are not identities and individual group selections are not retained as a face profile. No account is required. Favorites, custom frame/lens colors, your chosen or estimated face shape, preferred frame category, and weekly collection start date are stored on your device. Face shape is estimated from a photo locally; the scan photo is not part of your saved profile. Clear the profile in Find My Style. My Looks stores only single/group previews and comparisons you explicitly save in app-private storage. Delete saved copies from My Looks. Weekly reminders are optional and scheduled on your device; no push service is used. Temporary exports are kept in the app cache, which can be cleared through Android settings.

This in-app notice describes this development build. The publisher must provide its verified privacy policy, contact details and Play Store disclosures before release.''';

const _terms =
    '''Try On Glass is a virtual preview tool for entertainment and style exploration.

The 3D AR preview is an approximation. It does not guarantee real-world frame fit, measurements, vision correction or optical performance. Face shape and frame recommendations are approximate style suggestions, which you can change manually.

You are responsible for your own photos and for obtaining permission before using or sharing someone else's photo. Only share content that you have the right to share.

Review the published application's privacy policy and terms before release.''';
