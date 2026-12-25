import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../models/glasses.dart';
import '../services/photo_service.dart';
import '../services/look_store.dart';
import '../services/style_profile.dart';
import '../widgets/theme.dart';
import '../widgets/tryon_view.dart';

class ComparisonScreen extends StatefulWidget {
  final TryOnPhoto? photo;
  final GlassesFrame? initialFrame;
  final Adjustment adjustment;
  const ComparisonScreen(
      {super.key,
      this.photo,
      this.initialFrame,
      this.adjustment = const Adjustment()});
  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  late TryOnPhoto? _photo = widget.photo;
  late GlassesFrame _left = widget.initialFrame ?? frames.first;
  late GlassesFrame _right =
      StyleProfile.instance.available.firstWhere((f) => f.id != _left.id);
  late Adjustment _adjustment = widget.adjustment;
  bool _busy = false, _saved = false;

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(
          source: source,
          preferredCameraDevice: CameraDevice.front,
          maxWidth: 2400,
          maxHeight: 2400);
      if (file == null || !mounted) return;
      final photo = await PhotoService.prepare(file.path);
      if (mounted)
        setState(() {
          _photo = photo;
          _adjustment = const Adjustment();
          _saved = false;
        });
    } catch (_) {
      if (mounted) message(context, 'Could not open this photo. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _select(bool left) async {
    final selected = await showModalBottomSheet<GlassesFrame>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
                child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .60,
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    const Text('Choose glasses',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                    for (final frame in StyleProfile.instance.available)
                      ListTile(
                          leading: SizedBox(
                              width: 80, child: Image.asset(frame.asset)),
                          title: Text(frame.name),
                          trailing: frame.id == (left ? _left : _right).id
                              ? const Icon(Icons.check, color: blue)
                              : null,
                          onTap: () => Navigator.pop(context, frame)),
                  ]),
            )));
    if (selected != null && mounted)
      setState(() {
        if (left) {
          if (selected.id == _right.id) _right = _left;
          _left = selected;
        } else {
          if (selected.id == _left.id) _left = _right;
          _right = selected;
        }
        _saved = false;
      });
  }

  Future<void> _export(bool save) async {
    final photo = _photo;
    if (photo == null || _busy) return;
    setState(() => _busy = true);
    try {
      final file = await PhotoService.renderComparison(
          photo, _left, _right, _adjustment);
      if (save) {
        await LookStore.instance.save(file,
            title: '${_left.name} vs ${_right.name}', kind: 'Comparison');
        if (mounted) {
          setState(() => _saved = true);
          message(context, 'Comparison saved to My Looks.');
        }
      } else {
        await Share.shareXFiles([XFile(file.path)],
            text: 'Made with Try On Glass');
      }
    } catch (_) {
      if (mounted) message(context, 'Could not export comparison. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _panel(GlassesFrame frame, bool left) {
    final photo = _photo!;
    return Expanded(
        child: DecoratedBox(
            decoration: whiteCard(radius: 15),
            child: Column(children: [
              Padding(
                  padding: const EdgeInsets.all(6),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: AspectRatio(
                          aspectRatio: .68,
                          child: TryOnView(
                              image: Image.file(photo.file, fit: BoxFit.fill),
                              sourceSize: photo.size,
                              pose: photo.pose,
                              frame: frame,
                              adjustment: _adjustment)))),
              Padding(
                  padding: const EdgeInsets.fromLTRB(4, 1, 4, 7),
                  child: Text(frame.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
              TextButton.icon(
                  onPressed: _busy ? null : () => _select(left),
                  icon: const Icon(Icons.swap_horiz, size: 17),
                  label: const Text('Change'))
            ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Compare Glasses')),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Side-by-side comparison',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Try two different frames on the same photo.'),
          const SizedBox(height: 16),
          if (_photo == null)
            Container(
                height: 210,
                decoration: whiteCard(),
                child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.compare_outlined, size: 62, color: blue),
                      SizedBox(height: 12),
                      Text('Choose a photo to compare')
                    ]))
          else ...[
            if (!_photo!.faceFound)
              const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                      'No face detected. Try a clearer photo for a better comparison.')),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _panel(_left, true),
              const SizedBox(width: 10),
              _panel(_right, false)
            ]),
            const SizedBox(height: 8),
            Align(
                alignment: Alignment.center,
                child: TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              final temp = _left;
                              _left = _right;
                              _right = temp;
                              _saved = false;
                            }),
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Swap frames'))),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: _busy || _saved ? null : () => _export(true),
                icon: Icon(_saved ? Icons.check : Icons.bookmark_add_outlined),
                label: Text(_saved ? 'Saved to My Looks' : 'Save to My Looks')),
            const SizedBox(height: 10),
            OutlinedButton.icon(
                onPressed: _busy ? null : () => _export(false),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share comparison')),
          ],
          const SizedBox(height: 15),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label:
                        const Text('Camera', style: TextStyle(fontSize: 13)))),
            const SizedBox(width: 10),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                    icon: const Icon(Icons.image_outlined),
                    label:
                        const Text('Gallery', style: TextStyle(fontSize: 13)))),
          ]),
          if (_busy)
            const Padding(
                padding: EdgeInsets.only(top: 14),
                child: LinearProgressIndicator()),
        ])),
      );
}
