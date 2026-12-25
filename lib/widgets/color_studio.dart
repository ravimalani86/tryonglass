import 'package:flutter/material.dart';
import '../models/glasses.dart';
import '../services/frame_colors.dart';
import 'frame_thumbnail.dart';
import 'theme.dart';

const rimColors = <(String, int)>[
  ('Black', 0xff17191e),
  ('Silver', 0xff929ca8),
  ('Gold', 0xffb78c45),
  ('Brown', 0xff754c33),
  ('Copper', 0xffa05d43),
  ('Navy', 0xff17477c),
  ('Emerald', 0xff27664e),
  ('Rose', 0xffbd688b),
  ('Purple', 0xff7952a4),
  ('Red', 0xffb6383e),
  ('Ivory', 0xffe1d5bd),
  ('White', 0xffe8edf3),
];

Future<GlassesFrame?> showColorStudio(
    BuildContext context, GlassesFrame frame) async {
  final result = await showModalBottomSheet<GlassesFrame>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ColorStudio(frame: frame));
  if (result != null) await FrameColors.instance.save(result);
  return result;
}

class _ColorStudio extends StatefulWidget {
  final GlassesFrame frame;
  const _ColorStudio({required this.frame});
  @override
  State<_ColorStudio> createState() => _ColorStudioState();
}

class _ColorStudioState extends State<_ColorStudio> {
  late int? _rim = widget.frame.rimOverride;
  late LensTint? _lens = widget.frame.lensOverride;
  GlassesFrame get current => widget.frame.withColors(rim: _rim, lens: _lens);
  @override
  Widget build(BuildContext context) => SafeArea(
      child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .76,
          child: Column(children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                child: Row(children: [
                  const Expanded(
                      child: Text('Customize colors',
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800))),
                  TextButton(
                      onPressed: () => setState(() {
                            _rim = null;
                            _lens = null;
                          }),
                      child: const Text('Reset'))
                ])),
            Container(
                height: 116,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: whiteCard(),
                child: Center(
                    child: FrameThumbnail(current,
                        width: 250, height: 100, forceMesh: true))),
            Expanded(
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    children: [
                  const Text('Frame color',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 9, runSpacing: 8, children: [
                    _Swatch(
                        label: 'Original',
                        color: null,
                        selected: _rim == null,
                        onTap: () => setState(() => _rim = null)),
                    for (final c in rimColors)
                      _Swatch(
                          label: c.$1,
                          color: Color(c.$2),
                          selected: _rim == c.$2,
                          onTap: () => setState(() => _rim = c.$2)),
                  ]),
                  const SizedBox(height: 22),
                  const Text('Lens color',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 9, runSpacing: 8, children: [
                    _Swatch(
                        label: 'Original',
                        color: null,
                        selected: _lens == null,
                        onTap: () => setState(() => _lens = null)),
                    for (final tint in LensTint.values)
                      _Swatch(
                          label: tint.label,
                          color: Color(tint.top),
                          selected: _lens == tint,
                          onTap: () => setState(() => _lens = tint)),
                  ]),
                  const SizedBox(height: 10),
                  const Text(
                      'Lens colors are visual effects, not optical or UV protection measurements.',
                      style: TextStyle(fontSize: 12, color: Color(0xff536075))),
                ])),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: () => Navigator.pop(context, current),
                        child: const Text('Apply colors')))),
          ])));
}

class _Swatch extends StatelessWidget {
  final String label;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch(
      {required this.label,
      required this.color,
      required this.selected,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
              width: 61,
              child: Column(children: [
                Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(
                            color: selected ? blue : const Color(0xffcbd5e1),
                            width: selected ? 3 : 1)),
                    padding: const EdgeInsets.all(4),
                    child: DecoratedBox(
                        decoration:
                            BoxDecoration(shape: BoxShape.circle, color: color),
                        child: color == null
                            ? const Icon(Icons.restart_alt,
                                size: 20, color: ink)
                            : selected
                                ? const Icon(Icons.check,
                                    color: Colors.white,
                                    size: 19,
                                    shadows: [
                                        Shadow(
                                            color: Colors.black54,
                                            blurRadius: 3)
                                      ])
                                : null)),
                const SizedBox(height: 4),
                Text(label,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w500)),
              ]))));
}
