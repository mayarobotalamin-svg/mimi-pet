import 'package:flutter/material.dart';

const romanticEmojis = [
  '❤️', '💕', '💖', '💘', '💝', '💗', '💓', '💞', '😘', '😍',
  '🥰', '😻', '💍', '🌹', '🥂', '🍫', '🎀', '💋', '💑', '🫶',
  '🌙', '✨', '👩‍❤️‍👨', '💐', '🦋', '🎶', '🧸', '🌷', '💌', '🔥',
];

Future<void> showRomanticEmojiPicker(
  BuildContext context,
  void Function(String emoji) onPick,
) {
  return showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in romanticEmojis)
              GestureDetector(
                onTap: () {
                  onPick(e);
                  Navigator.pop(ctx);
                },
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(e, style: const TextStyle(fontSize: 28)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
