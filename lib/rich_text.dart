import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

final _urlRe = RegExp(r'((https?:\/\/|www\.)[^\s]+)', caseSensitive: false);

class LinkText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  const LinkText(this.text, {super.key, this.style});
  @override
  State<LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<LinkText> {
  final _recs = <TapGestureRecognizer>[];

  void _clear() {
    for (final r in _recs) {
      r.dispose();
    }
    _recs.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  Future<void> _open(String url) async {
    var u = url;
    if (!u.toLowerCase().startsWith('http')) u = 'https://$u';
    try {
      await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final text = widget.text;
    final spans = <InlineSpan>[];
    int last = 0;
    for (final m in _urlRe.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      var url = m.group(0)!;
      var trail = '';
      while (url.isNotEmpty && '.,!?)'.contains(url[url.length - 1])) {
        trail = url[url.length - 1] + trail;
        url = url.substring(0, url.length - 1);
      }
      final link = url;
      final rec = TapGestureRecognizer()..onTap = () => _open(link);
      _recs.add(rec);
      spans.add(TextSpan(
        text: link,
        style: const TextStyle(
            color: Color(0xFF1565C0), decoration: TextDecoration.underline),
        recognizer: rec,
      ));
      if (trail.isNotEmpty) spans.add(TextSpan(text: trail));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(
        style: widget.style ?? DefaultTextStyle.of(context).style, children: spans));
  }
}
