import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class SavedLook {
  final String id, title, kind;
  final DateTime createdAt;
  final File image;
  const SavedLook(this.id, this.title, this.kind, this.createdAt, this.image);
}

/// Explicitly saved PNGs only, in app-private persistent storage.
class LookStore extends ChangeNotifier {
  LookStore({Directory? directory}) : _directory = directory;
  static final instance = LookStore();
  Directory? _directory;
  List<SavedLook> _looks = [];
  List<SavedLook> get looks => List.unmodifiable(_looks);
  Future<Directory> _dir() async {
    final d = _directory ??= Directory(
        '${(await getApplicationDocumentsDirectory()).path}/my_looks');
    await d.create(recursive: true);
    return d;
  }

  Future<void> load() async {
    final dir = await _dir();
    final found = <SavedLook>[];
    await for (final f in dir.list(followLinks: false)) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        final id = f.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), '');
        if (!RegExp(r'^[0-9]+_[0-9]+$').hasMatch(id)) continue;
        final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final image = File('${dir.path}/$id.png');
        if (!await image.exists()) continue;
        found.add(SavedLook(id, data['title'] as String, data['kind'] as String,
            DateTime.parse(data['createdAt'] as String), image));
      } catch (_) {/* Ignore a damaged record without losing other looks. */}
    }
    found.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _looks = found;
    notifyListeners();
  }

  Future<SavedLook> save(File source,
      {required String title, required String kind}) async {
    final dir = await _dir();
    final created = DateTime.now().toUtc();
    final id =
        '${created.microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 31)}';
    final image = File('${dir.path}/$id.png');
    final meta = File('${dir.path}/$id.json');
    final tmp = File('${meta.path}.tmp');
    try {
      await source.copy(image.path);
      await tmp.writeAsString(
          jsonEncode({
            'title': title,
            'kind': kind,
            'createdAt': created.toIso8601String()
          }),
          flush: true);
      await tmp.rename(meta.path);
    } catch (_) {
      for (final f in [image, tmp]) {
        try {
          await f.delete();
        } catch (_) {}
      }
      rethrow;
    }
    final look = SavedLook(id, title, kind, created, image);
    _looks = [look, ..._looks];
    notifyListeners();
    return look;
  }

  Future<void> delete(SavedLook look) async {
    if (!RegExp(r'^[0-9]+_[0-9]+$').hasMatch(look.id))
      throw ArgumentError('Invalid look');
    final dir = await _dir();
    for (final ext in ['png', 'json']) {
      final file = File('${dir.path}/${look.id}.$ext');
      if (await file.exists()) await file.delete();
    }
    _looks = _looks.where((f) => f.id != look.id).toList();
    notifyListeners();
  }
}
