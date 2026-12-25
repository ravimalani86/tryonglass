import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/glasses.dart';
import '../models/face_shape.dart';
import '../services/style_profile.dart';
import '../services/ads.dart';
import '../widgets/theme.dart';
import 'live_screen.dart';
import 'photo_screen.dart';
import 'settings_screen.dart';
import 'style_screen.dart';
import 'comparison_screen.dart';
import 'my_looks_screen.dart';
import '../services/local_notifications.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _style = StyleProfile.instance;
  Timer? _weeklyTimer;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _style.addListener(_onStyleChange);
    unawaited(_style.refresh());
    _weeklyTimer = Timer.periodic(
        const Duration(minutes: 1), (_) => unawaited(_style.refresh()));
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreLostPhoto());
  }

  void _onStyleChange() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
          _style.refresh().then((_) => LocalNotifications.instance.sync()));
    }
  }

  @override
  void dispose() {
    _weeklyTimer?.cancel();
    _style.removeListener(_onStyleChange);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _openStyle() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const StyleScreen()));
  }

  Future<void> _restoreLostPhoto() async {
    try {
      final response = await ImagePicker().retrieveLostData();
      if (!response.isEmpty &&
          response.files != null &&
          response.files!.isNotEmpty &&
          mounted) {
        await _openPhoto(response.files!.first.path);
      }
    } catch (_) {}
  }

  Future<void> _openLive({FrameCategory? category, GlassesFrame? frame}) async {
    final completed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) =>
          LiveScreen(initialCategory: category, initialFrame: frame),
    ));
    if (completed == true && mounted) await Ads.instance.completedSession();
  }

  Future<void> _openPhoto(String path) async {
    if (!mounted) return;
    final completed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PhotoScreen(path: path),
    ));
    if (completed == true && mounted) await Ads.instance.completedSession();
  }

  Future<void> _pickPhoto() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 2400,
      );
      if (file != null && mounted) await _openPhoto(file.path);
    } catch (_) {
      if (mounted)
        message(context, 'Could not open your photo. Please try again.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _explore() async {
    final chosen = await showModalBottomSheet<GlassesFrame>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .65,
            child: Column(children: [
              const Text('Explore Glasses',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Expanded(
                  child: ListView(children: [
                for (final frame in _style.available)
                  ListTile(
                      leading:
                          SizedBox(width: 70, child: Image.asset(frame.asset)),
                      title: Text(frame.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(context, frame)),
              ])),
            ]),
          ),
        ),
      ),
    );
    if (chosen != null && mounted)
      await _openLive(frame: chosen, category: chosen.category);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          centerTitle: false,
          titleSpacing: 18,
          title: const Row(children: [
            GlassesMark(size: 39),
            SizedBox(width: 10),
            Text('Try On Glass',
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: ink, fontSize: 20)),
          ]),
          actions: [
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined, size: 25),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            children: [
              SizedBox(
                height: 228,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset('assets/images/home_hero.png',
                        fit: BoxFit.cover, alignment: Alignment.centerRight),
                    const DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                      colors: [
                        Color(0xF2DCEEFF),
                        Color(0xB9DCEEFF),
                        Colors.transparent
                      ],
                      stops: [0, .35, .64],
                    ))),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(left: 18),
                        child: SizedBox(
                            width: 142,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Try Glasses\nVirtually',
                                    style: TextStyle(
                                        fontSize: 28,
                                        height: 1.1,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -.9,
                                        color: Color(0xFF101D2E))),
                                SizedBox(height: 14),
                                Text(
                                    'See how different glasses look on you with our 3D AR try-on.',
                                    style: TextStyle(
                                        fontSize: 13,
                                        height: 1.45,
                                        color: ink)),
                              ],
                            )),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 18),
              _ActionCard(
                primary: true,
                icon: Icons.camera_alt_outlined,
                title: 'Live 3D Try-On',
                subtitle: 'Use your camera in real time',
                onTap: () => _openLive(),
              ),
              const SizedBox(height: 11),
              _ActionCard(
                primary: false,
                icon: Icons.image_outlined,
                title: 'Try from Photo',
                subtitle: 'Use your own photo',
                onTap: _picking ? null : _pickPhoto,
              ),
              const SizedBox(height: 11),
              _ActionCard(
                  primary: false,
                  icon: Icons.face_retouching_natural,
                  title: 'Find My Style',
                  subtitle: _style.shape == null
                      ? 'Face shape & personalized recommendations'
                      : '${_style.shape!.label} face · Your recommendations',
                  onTap: _openStyle),
              const SizedBox(height: 22),
              _ActionCard(
                  primary: false,
                  icon: Icons.compare_outlined,
                  title: 'Compare Glasses',
                  subtitle: 'Two frames on the same photo',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ComparisonScreen()))),
              const SizedBox(height: 11),
              _ActionCard(
                  primary: false,
                  icon: Icons.photo_library_outlined,
                  title: 'My Looks',
                  subtitle: 'Your saved try-ons and comparisons',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const MyLooksScreen()))),
              const SizedBox(height: 22),
              _WeeklyCollection(
                  schedule: _style.schedule,
                  onTry: (frame) => _openLive(frame: frame)),
              const SizedBox(height: 24),
              const Text('Explore Glasses',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ExploreTile(
                      title: 'Sunglasses',
                      image: frames[0].asset,
                      onTap: () =>
                          _openLive(category: FrameCategory.sunglasses)),
                  const SizedBox(width: 9),
                  _ExploreTile(
                      title: 'Eyeglasses',
                      image: frames[1].asset,
                      onTap: () =>
                          _openLive(category: FrameCategory.eyeglasses)),
                  const SizedBox(width: 9),
                  _ExploreTile(
                      title: 'Aviators',
                      image: frames[2].asset,
                      onTap: () => _openLive(category: FrameCategory.aviators)),
                  const SizedBox(width: 9),
                  _ExploreTile(title: 'More', onTap: _explore),
                ],
              ),
              const SizedBox(height: 12),
              const HomeAd(),
            ],
          ),
        ),
      );
}

class _ActionCard extends StatelessWidget {
  final bool primary;
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  const _ActionCard(
      {required this.primary,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: primary
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                gradient: const LinearGradient(
                    colors: [Color(0xFF076CF1), Color(0xFF0755D5)]),
                boxShadow: const [
                    BoxShadow(
                        color: Color(0x250759E7),
                        blurRadius: 15,
                        offset: Offset(0, 5))
                  ])
            : whiteCard(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                      color: primary
                          ? const Color(0x2FFFFFFF)
                          : const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon,
                      size: 27, color: primary ? Colors.white : blue),
                ),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: primary ? Colors.white : ink)),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: 12,
                              color: primary
                                  ? Colors.white
                                  : const Color(0xFF536075))),
                    ])),
                Icon(Icons.chevron_right,
                    size: 27, color: primary ? Colors.white : ink),
              ]),
            ),
          ),
        ),
      );
}

class _ExploreTile extends StatelessWidget {
  final String title;
  final String? image;
  final VoidCallback onTap;
  const _ExploreTile({required this.title, this.image, required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          DecoratedBox(
              decoration: whiteCard(radius: 17),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(17),
                  onTap: onTap,
                  child: AspectRatio(
                      aspectRatio: 1.1,
                      child: Padding(
                        padding: const EdgeInsets.all(9),
                        child: image == null
                            ? const Icon(Icons.more_horiz, color: ink, size: 30)
                            : Image.asset(image!),
                      )),
                ),
              )),
          const SizedBox(height: 7),
          Text(title,
              maxLines: 1,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center),
        ]),
      );
}

class _WeeklyCollection extends StatelessWidget {
  final WeeklySchedule schedule;
  final ValueChanged<GlassesFrame> onTry;
  const _WeeklyCollection({required this.schedule, required this.onTry});
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(
                  schedule.isNewDrop
                      ? 'Weekly New Collection'
                      : 'Weekly Collection',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800))),
          Icon(
              schedule.isNewDrop
                  ? Icons.new_releases_outlined
                  : Icons.event_repeat,
              color: blue,
              size: 21),
        ]),
        const SizedBox(height: 5),
        Text(
            schedule.isNewDrop
                ? 'Week ${schedule.week} of 8 · 2 new frames'
                : 'Featured styles from your unlocked collection',
            style: const TextStyle(fontSize: 12, color: Color(0xff536075))),
        const SizedBox(height: 12),
        Row(children: [
          for (final frame in schedule.featured) ...[
            if (frame != schedule.featured.first) const SizedBox(width: 10),
            Expanded(
                child: DecoratedBox(
                    decoration: whiteCard(),
                    child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: () => onTry(frame),
                          child: Padding(
                              padding: const EdgeInsets.all(11),
                              child: Column(children: [
                                Image.asset(frame.asset,
                                    height: 46, fit: BoxFit.contain),
                                const SizedBox(height: 7),
                                Text(frame.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13)),
                                const SizedBox(height: 5),
                                const Text('Try on',
                                    style: TextStyle(
                                        color: blue,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12)),
                              ])),
                        )))),
          ]
        ]),
        const SizedBox(height: 9),
        Text(
            schedule.week < WeeklySchedule.dropWeeks
                ? 'Next drop in ${schedule.remainingDays} day${schedule.remainingDays == 1 ? '' : 's'}'
                : schedule.isNewDrop
                    ? 'All 16 new designs unlocked'
                    : 'Next featured picks in ${schedule.remainingDays} day${schedule.remainingDays == 1 ? '' : 's'}',
            style: const TextStyle(fontSize: 12, color: Color(0xff536075))),
      ]);
}
