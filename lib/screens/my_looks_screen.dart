import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import '../services/look_store.dart';
import '../widgets/theme.dart';

class MyLooksScreen extends StatefulWidget {
  const MyLooksScreen({super.key});
  @override
  State<MyLooksScreen> createState() => _MyLooksScreenState();
}

class _MyLooksScreenState extends State<MyLooksScreen> {
  final store = LookStore.instance;
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await store.load();
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load saved looks.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Looks')),
        body: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!),
                        TextButton(onPressed: _load, child: const Text('Retry'))
                      ]))
                    : ListenableBuilder(
                        listenable: store,
                        builder: (context, _) {
                          final looks = store.looks;
                          if (looks.isEmpty)
                            return Center(
                                child: Padding(
                                    padding: const EdgeInsets.all(26),
                                    child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                              Icons.photo_library_outlined,
                                              size: 64,
                                              color: blue),
                                          const SizedBox(height: 16),
                                          const Text('No saved looks yet',
                                              style: TextStyle(
                                                  fontSize: 21,
                                                  fontWeight: FontWeight.w800)),
                                          const SizedBox(height: 8),
                                          const Text(
                                              'Save a try-on preview or comparison here to revisit it anytime.',
                                              textAlign: TextAlign.center),
                                          const SizedBox(height: 18),
                                          FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text('Try glasses')),
                                        ])));
                          return GridView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: looks.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: .78),
                              itemBuilder: (context, i) {
                                final look = looks[i];
                                return DecoratedBox(
                                    decoration: whiteCard(),
                                    child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(17),
                                          onTap: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      _LookDetail(look))),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                    child: ClipRRect(
                                                        borderRadius:
                                                            const BorderRadius
                                                                .vertical(
                                                                top:
                                                                    Radius.circular(
                                                                        17)),
                                                        child: Image.file(
                                                            look.image,
                                                            width:
                                                                double.infinity,
                                                            fit: BoxFit.cover,
                                                            errorBuilder: (_,
                                                                    __, ___) =>
                                                                const Center(
                                                                    child: Icon(
                                                                        Icons.broken_image_outlined))))),
                                                Padding(
                                                    padding:
                                                        const EdgeInsets.all(9),
                                                    child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(look.title,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700)),
                                                          const SizedBox(
                                                              height: 3),
                                                          Text(look.kind,
                                                              style: const TextStyle(
                                                                  fontSize: 12,
                                                                  color: Color(
                                                                      0xff536075))),
                                                        ])),
                                              ]),
                                        )));
                              });
                        })),
      );
}

class _LookDetail extends StatefulWidget {
  final SavedLook look;
  const _LookDetail(this.look);
  @override
  State<_LookDetail> createState() => _LookDetailState();
}

class _LookDetailState extends State<_LookDetail> {
  bool _busy = false;
  Future<void> _action(Future<void> Function() op, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await op();
      if (mounted && success != null) message(context, success);
    } catch (_) {
      if (mounted)
        message(context, 'Could not complete this action. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Delete this look?'),
                content:
                    const Text('This removes the saved copy from My Looks.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete')),
                ]));
    if (yes != true || !mounted) return;
    await _action(() async {
      await LookStore.instance.delete(widget.look);
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.look.title), actions: [
          IconButton(
              tooltip: 'Delete look',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline))
        ]),
        body: SafeArea(
            child: Column(children: [
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child:
                          Image.file(widget.look.image, fit: BoxFit.contain)))),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(children: [
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _action(() async {
                                  if (!await Gal.hasAccess(toAlbum: true)) {
                                    await Gal.requestAccess(toAlbum: true);
                                  }
                                  if (!await Gal.hasAccess(toAlbum: true))
                                    throw StateError('Permission denied');
                                  await Gal.putImage(widget.look.image.path,
                                      album: 'Try On Glass');
                                }, success: 'Saved to gallery.'),
                        icon: const Icon(Icons.download),
                        label: const Text('Save'))),
                const SizedBox(width: 10),
                Expanded(
                    child: FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _action(() async {
                                  await Share.shareXFiles(
                                      [XFile(widget.look.image.path)],
                                      text: 'Made with Try On Glass');
                                }),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Share'))),
              ])),
        ])),
      );
}
