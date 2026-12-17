import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'firebase_config.dart';
import 'main.dart';

class ChangePasswordPage extends StatefulWidget {
  final Lang lang;
  const ChangePasswordPage({super.key, required this.lang});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final oldPw = TextEditingController();
  final newPw = TextEditingController();
  final confirmPw = TextEditingController();
  bool busy = false, hide = true;
  String? error;
  Lang get l => widget.lang;

  @override
  void dispose() {
    oldPw.dispose();
    newPw.dispose();
    confirmPw.dispose();
    super.dispose();
  }

  String _msg(String code) {
    switch (code) {
      case 'wrong-password':
      case 'invalid-credential':
        return tx(l, 'Old password is wrong.', 'পুরোনো পাসওয়ার্ড ভুল।', 'Mali ang lumang password.');
      case 'weak-password':
        return tx(l, 'New password must be at least 6 characters.',
            'নতুন পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।', 'Dapat 6 characters ang bagong password.');
      case 'network-request-failed':
        return tx(l, 'No internet connection.', 'ইন্টারনেট নেই।', 'Walang internet.');
      case 'too-many-requests':
        return tx(l, 'Too many attempts. Try again later.', 'অনেকবার চেষ্টা হয়েছে, পরে আবার চেষ্টা করুন।',
            'Maraming subok. Subukan ulit mamaya.');
      default:
        return code;
    }
  }

  Future<void> submit() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;
    if (oldPw.text.isEmpty) {
      setState(() => error = tx(l, 'Enter your old password.', 'পুরোনো পাসওয়ার্ড লিখুন।', 'Ilagay ang lumang password.'));
      return;
    }
    if (newPw.text.length < 6) {
      setState(() => error = _msg('weak-password'));
      return;
    }
    if (newPw.text != confirmPw.text) {
      setState(() => error = tx(l, 'New passwords do not match.', 'নতুন পাসওয়ার্ড দুটো মিলছে না।',
          'Hindi magkapareho ang mga bagong password.'));
      return;
    }
    if (newPw.text == oldPw.text) {
      setState(() => error = tx(l, 'New password must be different.', 'নতুন পাসওয়ার্ড আলাদা হতে হবে।',
          'Dapat iba ang bagong password.'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final cred = EmailAuthProvider.credential(email: user.email!, password: oldPw.text);
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPw.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tx(l, 'Password changed ✅', 'পাসওয়ার্ড বদলানো হয়েছে ✅', 'Napalitan na ang password ✅'))));
      Navigator.pop(context);
      return;
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => error = _msg(e.code));
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: hide,
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: Colors.white,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tx(l, 'Change password', 'পাসওয়ার্ড বদলান', 'Palitan ang password')),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => hide = !hide),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Text('🔑', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            _field(oldPw, tx(l, 'Old password', 'পুরোনো পাসওয়ার্ড', 'Lumang password')),
            _field(newPw, tx(l, 'New password', 'নতুন পাসওয়ার্ড', 'Bagong password')),
            _field(confirmPw, tx(l, 'Confirm new password', 'নতুন পাসওয়ার্ড আবার লিখুন', 'Kumpirmahin ang bagong password')),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tx(l, 'Change password', 'পাসওয়ার্ড বদলান', 'Palitan ang password')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
