import 'dart:typed_data';
import 'package:gal/gal.dart';

// সফল হলে null, ব্যর্থ হলে এরর লেখা ফেরত দেয়
Future<String?> saveImageBytes(Uint8List bytes) async {
  try {
    if (!await Gal.hasAccess()) await Gal.requestAccess();
    await Gal.putImageBytes(bytes);
    return null;
  } catch (e) {
    return '$e';
  }
}

String get saveSuccessMsg => 'Saved to gallery ✅ / গ্যালারিতে সেভ হয়েছে';
