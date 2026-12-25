import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import '../models/glasses.dart';
import '../models/group_tryon.dart';
import '../widgets/person_selector.dart';
import '../widgets/frame_catalog_sheet.dart';
import '../services/look_store.dart';
import 'comparison_screen.dart';
import '../services/photo_service.dart';
import '../widgets/adjustment_panel.dart';
import '../widgets/color_studio.dart';
import '../widgets/theme.dart';
import '../widgets/tryon_view.dart';

class PreviewScreen extends StatefulWidget {
  final TryOnPhoto photo;
  final GlassesFrame frame;
  final Adjustment adjustment;
  final List<FaceLook>? initialLooks;
  const PreviewScreen(
      {super.key,
      required this.photo,
      required this.frame,
      required this.adjustment,
      this.initialLooks});
  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  late final GroupEditor _group = GroupEditor(widget.frame, widget.adjustment)
    ..replaceFaces(widget.photo.groupFaces)
    ..seedStyles(widget.initialLooks ?? const []);
  GlassesFrame get _frame => _group.selectedStyle.frame;
  Adjustment get _adjustment => _group.selectedStyle.adjustment;
  File? _export;
  bool _busy = false, _savedLook = false;

  void _update(Adjustment adjustment) {
    if (!mounted) return;
    setState(() {
      _group.setAdjustment(adjustment);
      _export = null;
      _savedLook = false;
    });
  }

  void _adjust(AdjustMode mode) =>
      showAdjustment(context, _adjustment, _update, mode: mode);

  Future<void> _colors() async {
    final next = await showColorStudio(context, _frame);
    if (next != null && mounted)
      setState(() {
        _group.setFrame(next);
        _export = null;
        _savedLook = false;
      });
  }

  Future<void> _changeFrame() async {
    final next = await showFrameCatalog(context, selected: _frame);
    if (next != null && mounted)
      setState(() {
        _group.setFrame(next);
        _export = null;
        _savedLook = false;
      });
  }

  Future<File> _render() async {
    if (_export != null && await _export!.exists()) return _export!;
    final file = await PhotoService.render(widget.photo, _frame, _adjustment,
        looks: _group.looks);
    _export = file;
    return file;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _render();
      if (!await Gal.hasAccess(toAlbum: true)) {
        await Gal.requestAccess(toAlbum: true);
        if (!await Gal.hasAccess(toAlbum: true)) {
          if (mounted)
            message(context, 'Allow photo storage to save your preview.');
          return;
        }
      }
      await Gal.putImage(file.path, album: 'Try On Glass');
      if (mounted) message(context, 'Photo saved to your gallery.');
    } catch (_) {
      if (mounted)
        message(context, 'Could not save your photo. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveLook() async {
    if (_busy || _savedLook) return;
    setState(() => _busy = true);
    try {
      final file = await _render();
      await LookStore.instance.save(file,
          title: _group.faces.length > 1
              ? '${_group.faces.length} people'
              : _frame.name,
          kind: _group.faces.length > 1 ? 'Group try-on' : 'Try-on');
      if (mounted) {
        setState(() => _savedLook = true);
        message(context, 'Saved to My Looks.');
      }
    } catch (_) {
      if (mounted) message(context, 'Could not save this look.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _render();
      await Share.shareXFiles([XFile(file.path)],
          text: 'Made with Try On Glass');
    } catch (_) {
      if (mounted)
        message(context, 'Could not share your photo. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Preview'),
          actions: [
            if (_group.faces.length > 1)
              IconButton(
                  tooltip: 'Change glasses',
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: _busy ? null : _changeFrame),
            IconButton(
                tooltip: 'Customize colors',
                icon: const Icon(Icons.palette_outlined),
                onPressed: _busy ? null : _colors),
            IconButton(
              tooltip: 'Home',
              icon: const Icon(Icons.home_outlined, size: 27),
              onPressed: _busy ? null : () => Navigator.pop(context, true),
            ),
            const SizedBox(width: 5),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: TryOnView(
                    image: Image.file(widget.photo.file, fit: BoxFit.fill),
                    sourceSize: widget.photo.size,
                    pose: widget.photo.pose,
                    groupLooks: _group.looks,
                    showFaceNumbers: true,
                    selectedFaceId: _group.selectedId,
                    frame: _frame,
                    adjustment: _adjustment,
                  ),
                ),
              ),
            ),
            PersonSelector(
                faces: _group.faces,
                selectedId: _group.selectedId,
                enabled: !_busy,
                onSelect: (id) => setState(() => _group.select(id))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                _EditTool(
                    icon: Icons.tune,
                    label: 'Adjust',
                    onTap: _busy ? null : () => _adjust(AdjustMode.all)),
                const SizedBox(width: 9),
                _EditTool(
                    icon: Icons.rotate_right,
                    label: 'Rotate',
                    onTap: _busy ? null : () => _adjust(AdjustMode.rotation)),
                const SizedBox(width: 9),
                _EditTool(
                    icon: Icons.open_in_full,
                    label: 'Scale',
                    onTap: _busy ? null : () => _adjust(AdjustMode.scale)),
                const SizedBox(width: 9),
                _EditTool(
                    icon: Icons.open_with,
                    label: 'Move',
                    onTap: _busy ? null : () => _adjust(AdjustMode.move)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 17),
              child: Row(children: [
                Expanded(
                    child: OutlinedButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Save'),
                )),
                const SizedBox(width: 12),
                Expanded(
                    child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share'),
                )),
              ]),
            ),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(children: [
                  Expanded(
                      child: TextButton.icon(
                          onPressed: _busy || _savedLook ? null : _saveLook,
                          icon: Icon(_savedLook
                              ? Icons.check
                              : Icons.bookmark_add_outlined),
                          label:
                              Text(_savedLook ? 'Saved look' : 'Save Look'))),
                  Expanded(
                      child: TextButton.icon(
                          onPressed: _busy
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => ComparisonScreen(
                                          photo: widget.photo,
                                          initialFrame: _frame,
                                          adjustment: _adjustment))),
                          icon: const Icon(Icons.compare_outlined),
                          label: const Text('Compare'))),
                ])),
            if (_busy) const LinearProgressIndicator(minHeight: 3),
          ]),
        ),
      );
}

class _EditTool extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _EditTool(
      {required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          DecoratedBox(
            decoration: whiteCard(radius: 15),
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  onTap: onTap,
                  child: SizedBox(
                      height: 57,
                      width: double.infinity,
                      child: Icon(icon, size: 26, color: ink)),
                )),
          ),
          const SizedBox(height: 7),
          Text(label,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}
