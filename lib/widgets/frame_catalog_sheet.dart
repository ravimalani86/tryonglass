import 'package:flutter/material.dart';
import '../models/glasses.dart';
import '../services/style_profile.dart';
import '../services/frame_colors.dart';
import 'frame_thumbnail.dart';
import 'theme.dart';

Future<GlassesFrame?> showFrameCatalog(BuildContext context,
        {GlassesFrame? selected}) =>
    showModalBottomSheet<GlassesFrame>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => _Catalog(selected: selected));

class _Catalog extends StatefulWidget {
  final GlassesFrame? selected;
  const _Catalog({this.selected});
  @override
  State<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends State<_Catalog> {
  String _query = '';
  FrameCategory? _category;
  @override
  Widget build(BuildContext context) {
    final items = StyleProfile.instance.available
        .where((f) =>
            (_category == null || f.category == _category) &&
            f.name.toLowerCase().contains(_query.toLowerCase().trim()))
        .toList();
    return SafeArea(
        child: Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .70,
                child: Column(children: [
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        const Expanded(
                            child: Text('Explore Glasses',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 21))),
                        Text(
                            '${items.length} ${items.length == 1 ? 'design' : 'designs'}',
                            style: const TextStyle(color: Color(0xff536075))),
                      ])),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                      child: TextField(
                          onChanged: (q) => setState(() => _query = q),
                          decoration: InputDecoration(
                              hintText: 'Search frames',
                              prefixIcon: const Icon(Icons.search),
                              filled: true,
                              fillColor: background,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none)))),
                  SizedBox(
                      height: 44,
                      child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final c in [null, ...FrameCategory.values])
                              Padding(
                                  padding: const EdgeInsets.only(right: 7),
                                  child: ChoiceChip(
                                      label: Text(c == null
                                          ? 'All'
                                          : c.name[0].toUpperCase() +
                                              c.name.substring(1)),
                                      selected: _category == c,
                                      onSelected: (_) =>
                                          setState(() => _category = c))),
                          ])),
                  Expanded(
                      child: items.isEmpty
                          ? const Center(child: Text('No matching frames'))
                          : GridView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 10, 16, 16),
                              itemCount: items.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 10,
                                      mainAxisSpacing: 10,
                                      childAspectRatio: 1.55),
                              itemBuilder: (context, i) {
                                final selected =
                                    items[i].id == widget.selected?.id;
                                final frame = selected
                                    ? widget.selected!
                                    : FrameColors.instance.apply(items[i]);
                                return DecoratedBox(
                                    decoration: whiteCard(radius: 13).copyWith(
                                        border: Border.all(
                                            color: selected
                                                ? blue
                                                : const Color(0xffe1eaf5),
                                            width: selected ? 2 : 1)),
                                    child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(13),
                                            onTap: () =>
                                                Navigator.pop(context, frame),
                                            child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  FrameThumbnail(frame,
                                                      height: 45, width: 125),
                                                  const SizedBox(height: 7),
                                                  Padding(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 5),
                                                      child: Text(frame.name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: const TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700))),
                                                ]))));
                              })),
                ]))));
  }
}
