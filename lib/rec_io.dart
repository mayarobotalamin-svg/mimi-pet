import 'dart:io';
import 'dart:typed_data';

class RecPlatform {
  static Future<String> tempPath() async =>
      '${Directory.systemTemp.path}/v${DateTime.now().millisecondsSinceEpoch}.m4a';

  static Future<Uint8List> readBytes(String path) => File(path).readAsBytes();

  static Future<void> cleanup(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }
}
