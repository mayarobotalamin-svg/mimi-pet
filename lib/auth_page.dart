import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'firebase_config.dart';
import 'main.dart';

class AuthPage extends StatefulWidget {
  final Lang lang;
  const AuthPage({super.key, required this.lang});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final email = TextEditingController();
  final pass = TextEditingController();
  bool busy = false, hide = true;
  String? error;
  Lang get l => widget.lang;

  String _msg(String code) {
    switch (code) {
      case 'wrong-password':
      case 'invalid-credential':
      case 'user-not-found':
        return tx(l, 'Wrong email or password.', 'ইমেইল বা পাসওয়ার্ড ভুল।',
            'Maling email o password.');
      case 'weak-password':
        return tx(l, 'Password must be at least 6 characters.',
            'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।', 'Dapat 6 characters ang password.');
      case 'network-request-failed':
        return tx(l, 'No internet connection.', 'ইন্টারনেট নেই।', 'Walang internet.');
      default:
        return code;
    }
  }

  Future<void> submit() async {
    final e = email.text.trim().toLowerCase();
    if (!allowedEmails.contains(e)) {
      setState(() => error = tx(l, 'This email is not allowed to use this app.',
          'এই ইমেইল দিয়ে অ্যাপে ঢোকা যাবে না।', 'Hindi pinapayagan ang email na ito.'));
      return;
    }
    if (pass.text.length < 6) {
      setState(() => error = _msg('weak-password'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: e, password: pass.text);
      if (mounted) Navigator.pop(context, true);
      return;
    } on FirebaseAuthException catch (ex) {
      if (mounted) setState(() => error = _msg(ex.code));
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> reset() async {
    final e = email.text.trim().toLowerCase();
    if (!allowedEmails.contains(e)) {
      setState(() => error = tx(l, 'Enter your email first.', 'আগে ইমেইল লিখুন।', 'Ilagay muna ang email.'));
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: e);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tx(l, 'Password reset email sent.', 'পাসওয়ার্ড রিসেটের ইমেইল পাঠানো হয়েছে।',
              'Naipadala na ang reset email.'))));
    } on FirebaseAuthException catch (ex) {
      setState(() => error = _msg(ex.code));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tx(l, 'Log in', 'লগইন', 'Mag-log in')),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Text('🌸', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 8),
            Text(
                tx(l, 'Please log in first to continue', 'চালিয়ে যেতে আগে লগইন করুন',
                    'Mag-log in muna para magpatuloy'),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                  labelText: tx(l, 'Email', 'ইমেইল', 'Email'),
                  filled: true,
                  fillColor: Colors.white,
                  border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pass,
              obscureText: hide,
              decoration: InputDecoration(
                labelText: tx(l, 'Password', 'পাসওয়ার্ড', 'Password'),
                filled: true,
                fillColor: Colors.white,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                    icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => hide = !hide)),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tx(l, 'Log in', 'লগইন', 'Mag-log in')),
              ),
            ),
            TextButton(
                onPressed: reset,
                child: Text(tx(l, 'Forgot password?', 'পাসওয়ার্ড ভুলে গেছেন?', 'Nakalimutan ang password?'))),
          ]),
        ),
      ),
    );
  }
}
