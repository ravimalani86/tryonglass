import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/face_shape.dart';
import '../models/glasses.dart';
import '../services/ads.dart';
import '../services/face_shape_service.dart';
import '../services/style_profile.dart';
import '../widgets/theme.dart';
import '../widgets/frame_thumbnail.dart';
import '../services/frame_colors.dart';
import 'live_screen.dart';
import 'photo_screen.dart';

class StyleScreen extends StatefulWidget {
  const StyleScreen({super.key});
  @override
  State<StyleScreen> createState() => _StyleScreenState();
}

class _StyleScreenState extends State<StyleScreen> {
  final profile = StyleProfile.instance;
  bool _busy = false;
  String? _error, _lastPhoto;

  Future<void> _scan(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final image = await ImagePicker().pickImage(
          source: source,
          preferredCameraDevice: CameraDevice.front,
          maxWidth: 1600,
          maxHeight: 1600);
      if (image == null || !mounted) return;
      final shape = await FaceShapeService.scan(image.path);
      if (!mounted) return;
      _lastPhoto = image.path;
      await profile.save(shape, profile.category);
    } on FaceShapeScanException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error =
            'Could not scan this photo. Try again or choose your face shape manually.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseShape() async {
    final selected = await showModalBottomSheet<FaceShape>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
              child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    const Text('Choose your face shape',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (final shape in FaceShape.values)
                      ListTile(
                          leading: Icon(
                              profile.shape == shape
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              color: blue),
                          title: Text(shape.label),
                          onTap: () => Navigator.pop(context, shape)),
                  ]),
            ));
    if (selected != null && mounted) {
      setState(() => _error = null);
      await profile.save(selected, profile.category);
    }
  }

  Future<void> _try(GlassesFrame frame) async {
    final fromPhoto = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: const Icon(Icons.camera_alt_outlined, color: blue),
                  title: const Text('Live 3D Try-On'),
                  onTap: () => Navigator.pop(context, false)),
              ListTile(
                  leading: const Icon(Icons.image_outlined, color: blue),
                  title: Text(_lastPhoto == null
                      ? 'Choose Photo'
                      : 'Try on Scan Photo'),
                  onTap: () => Navigator.pop(context, true)),
              const SizedBox(height: 10),
            ])));
    if (fromPhoto == null || !mounted) return;
    String? path;
    if (fromPhoto) {
      path = _lastPhoto;
      if (path == null) {
        try {
          path = (await ImagePicker().pickImage(
                  source: ImageSource.gallery, maxWidth: 2400, maxHeight: 2400))
              ?.path;
        } catch (_) {
          if (mounted) message(context, 'Could not open your gallery.');
          return;
        }
      }
      if (path == null || !mounted) return;
    }
    final completed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => fromPhoto
                ? PhotoScreen(path: path!, initialFrame: frame)
                : LiveScreen(initialFrame: frame)));
    if (completed == true && mounted) await Ads.instance.completedSession();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Find My Style')),
        body: SafeArea(
            child: ListenableBuilder(
                listenable: profile,
                builder: (context, _) {
                  final shape = profile.shape;
                  return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: const LinearGradient(colors: [
                                Color(0xffe6f1ff),
                                Color(0xffd8e7ff)
                              ])),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const CircleAvatar(
                                      radius: 26,
                                      backgroundColor: Colors.white,
                                      child: Icon(Icons.face_retouching_natural,
                                          size: 30, color: blue)),
                                  const SizedBox(width: 14),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            shape == null
                                                ? 'Find your face shape'
                                                : '${shape.label} face',
                                            style: const TextStyle(
                                                fontSize: 23,
                                                fontWeight: FontWeight.w800)),
                                        const SizedBox(height: 4),
                                        Text(
                                            shape == null
                                                ? 'A clear, front-facing photo helps us suggest frames.'
                                                : 'Estimated shape · Edit if needed',
                                            style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xff536075))),
                                      ])),
                                ]),
                                if (shape != null) ...[
                                  const SizedBox(height: 14),
                                  Text(shape.advice,
                                      style: const TextStyle(
                                          fontSize: 15, height: 1.4))
                                ],
                                const SizedBox(height: 18),
                                Row(children: [
                                  Expanded(
                                      child: FilledButton.icon(
                                          onPressed: _busy
                                              ? null
                                              : () => _scan(ImageSource.camera),
                                          icon: const Icon(
                                              Icons.camera_alt_outlined,
                                              size: 19),
                                          label: const Text('Scan Face',
                                              style: TextStyle(fontSize: 13)))),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      child: OutlinedButton.icon(
                                          onPressed: _busy
                                              ? null
                                              : () =>
                                                  _scan(ImageSource.gallery),
                                          icon: const Icon(Icons.image_outlined,
                                              size: 19),
                                          label: const Text('Use Photo',
                                              style: TextStyle(fontSize: 13)))),
                                ]),
                                if (_busy)
                                  const Padding(
                                      padding: EdgeInsets.only(top: 12),
                                      child: LinearProgressIndicator()),
                                if (_error != null)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Text(_error!,
                                          style: const TextStyle(
                                              color: Color(0xff9b2c2c),
                                              height: 1.4))),
                                TextButton(
                                    onPressed: _busy ? null : _chooseShape,
                                    child: Text(shape == null
                                        ? 'Choose shape manually'
                                        : 'Change face shape')),
                                const Text(
                                    'Private, on-device analysis. Face shape is an estimate, not a measurement.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xff536075))),
                              ]),
                        ),
                        if (shape != null) ...[
                          const SizedBox(height: 22),
                          const Text('Your style preference',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, runSpacing: 5, children: [
                            ChoiceChip(
                                label: const Text('All'),
                                selected: profile.category == null,
                                onSelected: (_) => profile.save(shape, null)),
                            for (final category in FrameCategory.values)
                              ChoiceChip(
                                  label: Text(category.name[0].toUpperCase() +
                                      category.name.substring(1)),
                                  selected: profile.category == category,
                                  onSelected: (_) =>
                                      profile.save(shape, category)),
                          ]),
                          const SizedBox(height: 20),
                          const Text('Recommended for you',
                              style: TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 5),
                          const Text(
                              'Based on your face shape and style preference.'),
                          const SizedBox(height: 12),
                          for (final frame in profile.recommended)
                            Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: DecoratedBox(
                                    decoration: whiteCard(),
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                      leading: SizedBox(
                                          width: 82,
                                          child: FrameThumbnail(FrameColors
                                              .instance
                                              .apply(frame))),
                                      title: Text(frame.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      subtitle: Text(frame.category.name),
                                      trailing: const Icon(Icons.chevron_right,
                                          color: blue),
                                      onTap: () => _try(frame),
                                    ))),
                          TextButton(
                              onPressed: () => profile.clear(),
                              child: const Text('Clear saved style profile')),
                        ],
                      ]);
                })),
      );
}
