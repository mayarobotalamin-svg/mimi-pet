import 'dart:convert';
import 'dart:ffi' show Abi;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'firebase_config.dart';
import 'main.dart';
import 'notify.dart';

// বিল্ডের সময় GitHub Actions এই দুটো মান বসিয়ে দেয়
const _repo = String.fromEnvironment('REPO', defaultValue: '');
const currentBuild = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);

class UpdateInfo {
  final int build;
  final String url;
  UpdateInfo(this.build, this.url);
}

class Updater {
  static bool _autoDone = false;

  static String _assetName() {
    final a = Abi.current();
    if (a == Abi.androidArm) return 'app-armeabi-v7a-release.apk';
    if (a == Abi.androidX64) return 'app-x86_64-release.apk';
    return 'app-arm64-v8a-release.apk';
  }

  // নতুন ভার্সন থাকলে তথ্য দেয়, না থাকলে null, সমস্যা হলে লেখাসহ throw
  static Future<UpdateInfo?> check() async {
    if (_repo.isEmpty) throw 'This build has no repository info.';
    final r = await http
        .get(Uri.parse('https://api.github.com/repos/$_repo/releases/latest'),
            headers: {'Accept': 'application/vnd.github+json'})
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 404) {
      throw 'No release found (is the repository public?)';
    }
    if (r.statusCode != 200) throw 'GitHub error ${r.statusCode}';
    final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final n = int.tryParse('${d['tag_name']}'.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (n <= currentBuild) return null;
    final want = _assetName();
    String? url;
    for (final a in (d['assets'] as List? ?? [])) {
      if ('${a['name']}' == want) url = '${a['browser_download_url']}';
    }
    if (url == null) throw 'APK "$want" not found in the release.';
    return UpdateInfo(n, url);
  }

  static Future<void> _open(UpdateInfo u) async {
    try {
      await launchUrl(Uri.parse(u.url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // Settings থেকে হাতে চাপলে
  static Future<void> manual(BuildContext context, Lang l) async {
    final m = ScaffoldMessenger.of(context);
    m.showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(tx(l, 'Checking...', 'দেখা হচ্ছে...', 'Sinusuri...'))));
    UpdateInfo? u;
    try {
      u = await check();
    } catch (e) {
      m.hideCurrentSnackBar();
      m.showSnackBar(SnackBar(content: Text('$e')));
      return;
    }
    m.hideCurrentSnackBar();
    if (u == null) {
      m.showSnackBar(SnackBar(
          content: Text(tx(l, 'You are up to date ✅', 'আপনার অ্যাপ সর্বশেষ ভার্সনে আছে ✅',
              'Updated na ang app mo ✅'))));
      return;
    }
    final info = u;
    if (!context.mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tx(l, 'Update available 🎉', 'নতুন আপডেট আছে 🎉', 'May bagong update 🎉')),
        content: Text(tx(
            l,
            'Version ${info.build} is ready. Download it, then open the file and tap Install.',
            'ভার্সন ${info.build} তৈরি। ডাউনলোড করে ফাইলটা খুলে Install চাপুন।',
            'Handa na ang bersyon ${info.build}. I-download, buksan ang file at i-tap ang Install.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tx(l, 'Later', 'পরে', 'Mamaya'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tx(l, 'Download', 'ডাউনলোড', 'I-download'))),
        ],
      ),
    );
    if (go == true) await _open(info);
  }

  // অ্যাপ খুললে একবার চুপচাপ দেখা
  static Future<void> auto(Lang l) async {
    if (_autoDone) return;
    _autoDone = true;
    try {
      final u = await check();
      if (u == null) return;
      Notify.messengerKey.currentState?.showSnackBar(SnackBar(
        duration: const Duration(seconds: 10),
        content: Text(tx(l, 'Update available (version ${u.build})',
            'নতুন আপডেট আছে (ভার্সন ${u.build})', 'May bagong update (bersyon ${u.build})')),
        action: SnackBarAction(
            label: tx(l, 'Download', 'ডাউনলোড', 'I-download'), onPressed: () => _open(u)),
      ));
    } catch (_) {}
  }
}
