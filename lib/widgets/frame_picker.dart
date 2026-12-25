import 'package:flutter/material.dart';
import '../models/glasses.dart';
import '../services/favorites.dart';
import 'theme.dart';

class FramePicker extends StatefulWidget {
  final GlassesFrame selected;
  final ValueChanged<GlassesFrame> onSelect;
  final FrameCategory? initialCategory;
  const FramePicker({
    super.key, required this.selected, required this.onSelect, this.initialCategory,
  });
  @override
  State<FramePicker> createState() => _FramePickerState();
}

class _FramePickerState extends State<FramePicker> {
  late String _filter = widget.initialCategory?.name ?? 'all';
  static const labels = <String, String>{
    'all': 'All', 'sunglasses': 'Sunglasses', 'eyeglasses': 'Eyeglasses',
    'aviators': 'Aviators', 'favorites': 'Favorites',
  };
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Favorites.instance,
    builder: (context, _) {
      final visible = frames.where((frame) =>
        _filter == 'all' || frame.category.name == _filter ||
        (_filter == 'favorites' && Favorites.instance.contains(frame.id)),
      ).toList();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 39,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final entry in labels.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: ChoiceChip(
                      label: Text(entry.value), selected: _filter == entry.key,
                      showCheckmark: false,
                      selectedColor: blue, backgroundColor: const Color(0xFFE6EDF5),
                      labelStyle: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700,
                        color: _filter == entry.key ? Colors.white : ink,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                      onSelected: (_) => setState(() => _filter = entry.key),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          SizedBox(
            height: 82,
            child: visible.isEmpty
                ? const Center(child: Text('Save frames with the star button.'))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 9),
                    itemBuilder: (context, i) {
                      final item = visible[i];
                      final selected = item.id == widget.selected.id;
                      return Semantics(
                        label: item.name, selected: selected, button: true,
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(13),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => widget.onSelect(item),
                            child: Container(
                              width: 93, padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: selected ? blue : const Color(0xFFE0E9F4), width: selected ? 2 : 1),
                              ),
                              child: Stack(
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Image.asset(item.asset, width: 78, height: 35, fit: BoxFit.contain),
                                      const SizedBox(height: 4),
                                      Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                  if (Favorites.instance.contains(item.id))
                                    const Positioned(top: 0, right: 0, child: Icon(Icons.star, size: 13, color: blue)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}
