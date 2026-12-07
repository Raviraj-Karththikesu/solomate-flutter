import 'package:web/web.dart' as web;

Future<String?> readPack(String key) async =>
    web.window.localStorage.getItem('solomate.pack.$key');
Future<void> writePack(String key, String data) async =>
    web.window.localStorage.setItem('solomate.pack.$key', data);
