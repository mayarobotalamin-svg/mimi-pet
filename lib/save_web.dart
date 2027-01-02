import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> saveImageBytes(Uint8List bytes) async {
  try {
    final b64 = base64Encode(bytes);
    final a = html.AnchorElement(href: 'data:image/png;base64,$b64')
      ..download = 'mimi_photo_${DateTime.now().millisecondsSinceEpoch}.png';
    html.document.body?.append(a);
    a.click();
    a.remove();
    return null;
  } catch (e) {
    return '$e';
  }
}

String get saveSuccessMsg => 'Downloaded ✅ / ডাউনলোড হয়েছে';
