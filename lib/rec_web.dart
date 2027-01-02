import 'dart:typed_data';
import 'package:http/http.dart' as http;

class RecPlatform {
  // ওয়েবে রেকর্ডার নিজে একটা blob লিংক বানায়, ফাইল পথ লাগে না
  static Future<String> tempPath() async => 'recording.m4a';

  static Future<Uint8List> readBytes(String path) async {
    final r = await http.get(Uri.parse(path));
    return r.bodyBytes;
  }

  static Future<void> cleanup(String path) async {}
}
