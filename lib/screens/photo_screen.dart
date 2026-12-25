import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';
import '../widgets/person_selector.dart';
import '../services/photo_service.dart';
import '../services/favorites.dart';
import '../widgets/adjustment_panel.dart';
import '../widgets/color_studio.dart';
import '../services/frame_colors.dart';
import '../widgets/frame_picker.dart';
import '../widgets/theme.dart';
import '../widgets/tryon_view.dart';
import 'preview_screen.dart';

class PhotoScreen extends StatefulWidget {
  final String path;
  final GlassesFrame? initialFrame;
  const PhotoScreen({super.key, required this.path, this.initialFrame});
  @override
  State<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends State<PhotoScreen> {
  TryOnPhoto? _photo;
  late GroupEditor _group =
      GroupEditor(FrameColors.instance.apply(widget.initialFrame ?? frames[1]));
  GlassesFrame get _selected => _group.selectedStyle.frame;
  Adjustment get _adjustment => _group.selectedStyle.adjustment;
  bool _loading = true, _picking = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load(widget.path);
  }

  Future<void> _load(String path) async {
    final token = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _group = GroupEditor(_group.defaultStyle.frame);
    });
    try {
      final photo = await PhotoService.prepare(path);
      if (!mounted || token != _generation) return;
      setState(() {
        _photo = photo;
        _group.replaceFaces(photo.groupFaces);
      });
    } catch (_) {
      if (mounted && token == _generation)
        setState(() {
          _error =
              'Could not read this photo. Choose a JPG, PNG or another supported image.';
        });
    } finally {
      if (mounted && token == _generation) setState(() => _loading = false);
    }
  }

  Future<void> _changePhoto() async {
    if (_picking || _loading) return;
    setState(() => _picking = true);
    try {
      final image = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 2400, maxHeight: 2400);
      if (image != null && mounted) await _load(image.path);
    } catch (_) {
      if (mounted) message(context, 'Could not open your photo.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _apply() async {
    final photo = _photo;
    if (photo == null || _loading) return;
    final home = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PreviewScreen(
          photo: photo,
          frame: _group.defaultStyle.frame,
          adjustment: _group.defaultStyle.adjustment,
          initialLooks: _group.looks),
    ));
    if (home == true && mounted) Navigator.pop(context, true);
  }

  void _adjust() => showAdjustment(
        context,
        _adjustment,
        (next) {
          if (mounted) setState(() => _group.setAdjustment(next));
        },
      );

  Future<void> _colors() async {
    final result = await showColorStudio(context, _selected);
    if (result != null && mounted) setState(() => _group.setFrame(result));
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return Scaffold(
      appBar: AppBar(title: const Text('Try from Photo')),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || photo == null
                ? Center(
                    child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.broken_image_outlined,
                          size: 52, color: blue),
                      const SizedBox(height: 14),
                      Text(_error ?? 'Choose a photo.',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      FilledButton(
                          onPressed: _changePhoto,
                          child: const Text('Choose Photo')),
                    ]),
                  ))
                : Column(children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(19),
                          child: TryOnView(
                            image: Image.file(photo.file, fit: BoxFit.fill),
                            sourceSize: photo.size,
                            pose: photo.pose,
                            groupLooks: _group.looks,
                            showFaceNumbers: true,
                            selectedFaceId: _group.selectedId,
                            frame: _selected,
                            adjustment: _adjustment,
                            foreground: Stack(children: [
                              Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: Row(children: [
                                    Material(
                                        color: Colors.white,
                                        shape: const CircleBorder(),
                                        elevation: 2,
                                        child: IconButton(
                                          tooltip: 'Choose another photo',
                                          icon:
                                              const Icon(Icons.image_outlined),
                                          onPressed: _changePhoto,
                                        )),
                                    const SizedBox(width: 8),
                                    Material(
                                        color: Colors.white,
                                        shape: const CircleBorder(),
                                        elevation: 2,
                                        child: IconButton(
                                          tooltip: 'Adjust glasses',
                                          icon: const Icon(Icons.tune),
                                          onPressed: _adjust,
                                        )),
                                  ])),
                              if (!photo.faceFound)
                                const Positioned(
                                  left: 12,
                                  top: 12,
                                  right: 12,
                                  child: DecoratedBox(
                                      decoration: BoxDecoration(
                                          color: Color(0xDFFFFFFF),
                                          borderRadius: BorderRadius.all(
                                              Radius.circular(12))),
                                      child: Padding(
                                        padding: EdgeInsets.all(9),
                                        child: Text(
                                            'Face not detected. Adjust the glasses manually.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(fontSize: 12)),
                                      )),
                                ),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    PersonSelector(
                        faces: _group.faces,
                        selectedId: _group.selectedId,
                        onSelect: (id) => setState(() => _group.select(id))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 14, 5),
                      child: Row(children: [
                        const Expanded(
                            child: Text('Choose Glasses',
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800))),
                        IconButton(
                            tooltip: 'Customize colors',
                            icon:
                                const Icon(Icons.palette_outlined, color: blue),
                            onPressed: _colors),
                        ListenableBuilder(
                            listenable: Favorites.instance,
                            builder: (_, __) => IconButton(
                                  tooltip: 'Favorite glasses',
                                  icon: Icon(
                                      Favorites.instance.contains(_selected.id)
                                          ? Icons.star
                                          : Icons.star_border,
                                      color: blue),
                                  onPressed: () =>
                                      Favorites.instance.toggle(_selected.id),
                                )),
                      ]),
                    ),
                    FramePicker(
                        selected: _selected,
                        onSelect: (frame) =>
                            setState(() => _group.setFrame(frame))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                      child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                              onPressed: _apply, child: const Text('Apply'))),
                    ),
                  ]),
      ),
    );
  }
}
