import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<File> _file(String key) async =>
    File('${(await getApplicationSupportDirectory()).path}/pack-$key.json');
Future<String?> readPack(String key) async {
  final f = await _file(key);
  return await f.exists() ? f.readAsString() : null;
}

Future<void> writePack(String key, String data) async {
  final f = await _file(key);
  await f.parent.create(recursive: true);
  final tmp = File('${f.path}.tmp');
  await tmp.writeAsString(data, flush: true);
  await tmp.rename(f.path);
}
