import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_config.dart';
import 'main.dart';

class PrivacyLock {
  static int _fails = 0;
  static DateTime? _until;

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static String _hash(String pw, String salt) =>
      sha256.convert(utf8.encode('$salt:$pw')).toString();

  static Future<bool> isSet() async {
    final uid = _uid;
    if (uid == null) return false;
    final p = await SharedPreferences.getInstance();
    return p.getString('pl_hash_$uid') != null;
  }

  static Future<void> setPassword(String pw) async {
    final uid = _uid;
    if (uid == null) return;
    final p = await SharedPreferences.getInstance();
    final rnd = Random.secure();
    final salt = base64Url.encode(List<int>.generate(12, (_) => rnd.nextInt(256)));
    await p.setString('pl_salt_$uid', salt);
    await p.setString('pl_hash_$uid', _hash(pw, salt));
  }

  static Future<bool> verify(String pw) async {
    final uid = _uid;
    if (uid == null) return false;
    final p = await SharedPreferences.getInstance();
    final salt = p.getString('pl_salt_$uid');
    final h = p.getString('pl_hash_$uid');
    if (salt == null || h == null) return false;
    return _hash(pw, salt) == h;
  }

  static Future<void> remove() async {
    final uid = _uid;
    if (uid == null) return;
    final p = await SharedPreferences.getInstance();
    await p.remove('pl_salt_$uid');
    await p.remove('pl_hash_$uid');
  }

  static InputDecoration _dec(String label, bool hide, VoidCallback toggle) => InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
            icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: toggle),
      );

  // পাসওয়ার্ড দিয়ে আনলক করার ডায়ালগ
  static Future<bool> askUnlock(BuildContext context, Lang l, {String? title}) async {
    final c = TextEditingController();
    String? err;
    bool hide = true;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        Future<void> submit() async {
          final u = _until;
          if (u != null && DateTime.now().isBefore(u)) {
            final s = u.difference(DateTime.now()).inSeconds + 1;
            setS(() => err = tx(l, 'Too many wrong attempts. Wait $s seconds.',
                'অনেকবার ভুল হয়েছে। $s সেকেন্ড অপেক্ষা করুন।', 'Maraming mali. Maghintay ng $s segundo.'));
            return;
          }
          if (await verify(c.text)) {
            _fails = 0;
            if (ctx.mounted) Navigator.pop(ctx, true);
          } else {
            _fails++;
            if (_fails >= 5) {
              _fails = 0;
              _until = DateTime.now().add(const Duration(seconds: 30));
            }
            setS(() => err = tx(l, 'Wrong password.', 'পাসওয়ার্ড ভুল।', 'Maling password.'));
          }
        }

        return AlertDialog(
          title: Text(title ?? tx(l, '🔒 Enter password', '🔒 পাসওয়ার্ড দিন', '🔒 Ilagay ang password')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: c,
              obscureText: hide,
              autofocus: true,
              onSubmitted: (_) => submit(),
              decoration: _dec(tx(l, 'Password', 'পাসওয়ার্ড', 'Password'), hide,
                  () => setS(() => hide = !hide)),
            ),
            if (err != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(err!, style: const TextStyle(color: Colors.red)),
              ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tx(l, 'Cancel', 'বাতিল', 'Kanselahin'))),
            FilledButton(onPressed: submit, child: Text(tx(l, 'Unlock', 'আনলক', 'I-unlock'))),
          ],
        );
      }),
    );
    return ok == true;
  }

  // নতুন পাসওয়ার্ড সেট করার ডায়ালগ
  static Future<bool> askNew(BuildContext context, Lang l, {String? title}) async {
    final a = TextEditingController();
    final b = TextEditingController();
    String? err;
    bool hide = true;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        Future<void> submit() async {
          if (a.text.length < 4) {
            setS(() => err = tx(l, 'At least 4 characters.', 'কমপক্ষে ৪ অক্ষর দিন।', 'Hindi bababa sa 4 na character.'));
            return;
          }
          if (a.text != b.text) {
            setS(() => err = tx(l, 'Passwords do not match.', 'পাসওয়ার্ড দুটো মিলছে না।', 'Hindi magkapareho ang password.'));
            return;
          }
          await setPassword(a.text);
          if (ctx.mounted) Navigator.pop(ctx, true);
        }

        return AlertDialog(
          title: Text(title ?? tx(l, '🔒 Set password', '🔒 পাসওয়ার্ড সেট করুন', '🔒 Mag-set ng password')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: a,
                obscureText: hide,
                autofocus: true,
                decoration: _dec(tx(l, 'New password', 'নতুন পাসওয়ার্ড', 'Bagong password'), hide,
                    () => setS(() => hide = !hide)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: b,
                obscureText: hide,
                onSubmitted: (_) => submit(),
                decoration: _dec(tx(l, 'Confirm password', 'আবার লিখুন', 'Kumpirmahin'), hide,
                    () => setS(() => hide = !hide)),
              ),
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(err!, style: const TextStyle(color: Colors.red)),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tx(l, 'Cancel', 'বাতিল', 'Kanselahin'))),
            FilledButton(onPressed: submit, child: Text(tx(l, 'Save', 'সেভ', 'I-save'))),
          ],
        );
      }),
    );
    return ok == true;
  }

  // Settings থেকে Privacy settings খোলা
  static Future<void> openSettings(BuildContext context, Lang l) async {
    final m = ScaffoldMessenger.of(context);
    if (_uid == null) {
      m.showSnackBar(SnackBar(
          content: Text(tx(l, 'Please log in first.', 'আগে লগইন করুন।', 'Mag-log in muna.'))));
      return;
    }
    if (!await isSet()) {
      final ok = await askNew(context, l);
      if (ok) {
        m.showSnackBar(SnackBar(
            content: Text(tx(l, 'Password set ✅ Chat is now locked.',
                'পাসওয়ার্ড সেট হয়েছে ✅ চ্যাট এখন লক।', 'Na-set na ang password ✅ Naka-lock na ang chat.'))));
      }
      return;
    }
    if (!context.mounted) return;
    final unlocked = await askUnlock(context, l,
        title: tx(l, '🔒 Privacy settings', '🔒 প্রাইভেসি সেটিংস', '🔒 Privacy settings'));
    if (!unlocked || !context.mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => PrivacyPage(lang: l)));
  }
}

class PrivacyPage extends StatefulWidget {
  final Lang lang;
  const PrivacyPage({super.key, required this.lang});
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  bool locked = true;
  Lang get l => widget.lang;

  @override
  void initState() {
    super.initState();
    PrivacyLock.isSet().then((v) {
      if (mounted) setState(() => locked = v);
    });
  }

  Future<void> _change() async {
    final ok = await PrivacyLock.askNew(context, l,
        title: tx(l, '🔑 Change password', '🔑 পাসওয়ার্ড বদলান', '🔑 Palitan ang password'));
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tx(l, 'Password changed ✅', 'পাসওয়ার্ড বদলানো হয়েছে ✅', 'Napalitan na ang password ✅'))));
    }
  }

  Future<void> _remove() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tx(l, 'Turn off the lock?', 'লক বন্ধ করবেন?', 'I-off ang lock?')),
        content: Text(tx(l, 'Chat will open without a password.',
            'পাসওয়ার্ড ছাড়াই চ্যাট খুলবে।', 'Magbubukas ang chat nang walang password.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tx(l, 'Cancel', 'বাতিল', 'Kanselahin'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tx(l, 'Turn off', 'বন্ধ করুন', 'I-off'))),
        ],
      ),
    );
    if (yes != true) return;
    await PrivacyLock.remove();
    if (mounted) setState(() => locked = false);
  }

  Future<void> _set() async {
    final ok = await PrivacyLock.askNew(context, l);
    if (ok && mounted) setState(() => locked = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tx(l, '🔒 Privacy settings', '🔒 প্রাইভেসি সেটিংস', '🔒 Privacy settings')),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          ListTile(
            leading: Icon(locked ? Icons.lock : Icons.lock_open, color: const Color(0xFFD9446F)),
            title: Text(locked
                ? tx(l, 'Chat lock is ON', 'চ্যাট লক চালু আছে', 'Naka-ON ang chat lock')
                : tx(l, 'Chat lock is OFF', 'চ্যাট লক বন্ধ আছে', 'Naka-OFF ang chat lock')),
            subtitle: Text(tx(l, 'Applies to Chat with Al-Amin / Fei',
                'Al-Amin / Fei-র সাথে চ্যাটের জন্য', 'Para sa chat kay Al-Amin / Fei')),
          ),
          const Divider(),
          if (locked) ...[
            ListTile(
              leading: const Icon(Icons.key),
              title: Text(tx(l, 'Change password', 'পাসওয়ার্ড বদলান', 'Palitan ang password')),
              onTap: _change,
            ),
            ListTile(
              leading: const Icon(Icons.lock_open, color: Colors.red),
              title: Text(tx(l, 'Turn off lock', 'লক বন্ধ করুন', 'I-off ang lock'),
                  style: const TextStyle(color: Colors.red)),
              onTap: _remove,
            ),
          ] else
            ListTile(
              leading: const Icon(Icons.lock),
              title: Text(tx(l, 'Set password', 'পাসওয়ার্ড সেট করুন', 'Mag-set ng password')),
              onTap: _set,
            ),
        ]),
      ),
    );
  }
}
