import 'dart:math';
import 'package:flutter/material.dart';

// দাবার বটের চিন্তার গভীরতা: 2 = সহজ-মাঝারি, 3 = কঠিন (একটু ধীর)
const int chessBotDepth = 2;

const _kn = [
  [-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]
];
const _kg = [
  [-1, -1], [-1, 0], [-1, 1], [0, -1], [0, 1], [1, -1], [1, 0], [1, 1]
];
const _dg = [
  [-1, -1], [-1, 1], [1, -1], [1, 1]
];
const _or = [
  [-1, 0], [1, 0], [0, -1], [0, 1]
];
const _pl = {2: 'n', 3: 'b', 4: 'r', 5: 'q'};
const _val = [0, 100, 320, 330, 500, 900, 0];

String _sqName(int s) => String.fromCharCode(97 + s % 8) + (8 - s ~/ 8).toString();

class Mv {
  final int from, to, promo;
  const Mv(this.from, this.to, [this.promo = 0]);
  String get str => _sqName(from) + _sqName(to) + (promo == 0 ? '' : _pl[promo]!);
}

// b[0] = a8 (উপরের বাঁ কোণ), b[63] = h1. সাদা = ধনাত্মক, কালো = ঋণাত্মক
// 1=বোড়ে 2=ঘোড়া 3=গজ 4=নৌকা 5=মন্ত্রী 6=রাজা
class Pos {
  final List<int> b;
  final bool white;
  final int castle; // 1=সাদা রাজার দিক, 2=সাদা মন্ত্রীর দিক, 4=কালো রাজার দিক, 8=কালো মন্ত্রীর দিক
  final int ep;
  Pos(this.b, this.white, this.castle, this.ep);

  factory Pos.start() {
    final b = List<int>.filled(64, 0);
    const back = [4, 2, 3, 5, 6, 3, 2, 4];
    for (var c = 0; c < 8; c++) {
      b[c] = -back[c];
      b[8 + c] = -1;
      b[48 + c] = 1;
      b[56 + c] = back[c];
    }
    return Pos(b, true, 15, -1);
  }
}

bool attacked(List<int> b, int sq, bool byWhite) {
  final r = sq ~/ 8, c = sq % 8;
  final s = byWhite ? 1 : -1;
  final pr = r + (byWhite ? 1 : -1);
  if (pr >= 0 && pr < 8) {
    for (final dc in const [-1, 1]) {
      final pc = c + dc;
      if (pc >= 0 && pc < 8 && b[pr * 8 + pc] == s) return true;
    }
  }
  for (final d in _kn) {
    final nr = r + d[0], nc = c + d[1];
    if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && b[nr * 8 + nc] == 2 * s) return true;
  }
  for (final d in _kg) {
    final nr = r + d[0], nc = c + d[1];
    if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8 && b[nr * 8 + nc] == 6 * s) return true;
  }
  for (final d in _dg) {
    var nr = r + d[0], nc = c + d[1];
    while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
      final v = b[nr * 8 + nc];
      if (v != 0) {
        if (v == 3 * s || v == 5 * s) return true;
        break;
      }
      nr += d[0];
      nc += d[1];
    }
  }
  for (final d in _or) {
    var nr = r + d[0], nc = c + d[1];
    while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
      final v = b[nr * 8 + nc];
      if (v != 0) {
        if (v == 4 * s || v == 5 * s) return true;
        break;
      }
      nr += d[0];
      nc += d[1];
    }
  }
  return false;
}

int _kingSq(List<int> b, bool white) {
  final k = white ? 6 : -6;
  for (var i = 0; i < 64; i++) {
    if (b[i] == k) return i;
  }
  return -1;
}

bool inCheck(Pos p) {
  final k = _kingSq(p.b, p.white);
  return k >= 0 && attacked(p.b, k, !p.white);
}

List<Mv> _pseudo(Pos p) {
  final out = <Mv>[];
  final b = p.b;
  final s = p.white ? 1 : -1;
  for (var sq = 0; sq < 64; sq++) {
    final pc = b[sq];
    if (pc == 0 || (pc > 0) != p.white) continue;
    final r = sq ~/ 8, c = sq % 8;
    final t = pc.abs();
    if (t == 1) {
      final dr = -s;
      final nr = r + dr;
      if (nr < 0 || nr > 7) continue;
      final promoRow = p.white ? 0 : 7;
      void add(int to) {
        if (nr == promoRow) {
          for (final q in const [5, 4, 3, 2]) {
            out.add(Mv(sq, to, q));
          }
        } else {
          out.add(Mv(sq, to));
        }
      }

      if (b[nr * 8 + c] == 0) {
        add(nr * 8 + c);
        final startRow = p.white ? 6 : 1;
        if (r == startRow && b[(r + 2 * dr) * 8 + c] == 0) {
          out.add(Mv(sq, (r + 2 * dr) * 8 + c));
        }
      }
      for (final dc in const [-1, 1]) {
        final nc = c + dc;
        if (nc < 0 || nc > 7) continue;
        final to = nr * 8 + nc;
        if ((b[to] != 0 && (b[to] > 0) != p.white) || to == p.ep) add(to);
      }
    } else if (t == 2 || t == 6) {
      for (final d in (t == 2 ? _kn : _kg)) {
        final nr = r + d[0], nc = c + d[1];
        if (nr < 0 || nr > 7 || nc < 0 || nc > 7) continue;
        final to = nr * 8 + nc;
        if (b[to] == 0 || (b[to] > 0) != p.white) out.add(Mv(sq, to));
      }
    } else {
      final dirs = t == 3 ? _dg : (t == 4 ? _or : [..._dg, ..._or]);
      for (final d in dirs) {
        var nr = r + d[0], nc = c + d[1];
        while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
          final to = nr * 8 + nc;
          if (b[to] == 0) {
            out.add(Mv(sq, to));
          } else {
            if ((b[to] > 0) != p.white) out.add(Mv(sq, to));
            break;
          }
          nr += d[0];
          nc += d[1];
        }
      }
    }
  }
  // ক্যাসলিং
  if (p.white) {
    if (b[60] == 6 && !attacked(b, 60, false)) {
      if ((p.castle & 1) != 0 && b[61] == 0 && b[62] == 0 && b[63] == 4 &&
          !attacked(b, 61, false) && !attacked(b, 62, false)) {
        out.add(const Mv(60, 62));
      }
      if ((p.castle & 2) != 0 && b[59] == 0 && b[58] == 0 && b[57] == 0 && b[56] == 4 &&
          !attacked(b, 59, false) && !attacked(b, 58, false)) {
        out.add(const Mv(60, 58));
      }
    }
  } else {
    if (b[4] == -6 && !attacked(b, 4, true)) {
      if ((p.castle & 4) != 0 && b[5] == 0 && b[6] == 0 && b[7] == -4 &&
          !attacked(b, 5, true) && !attacked(b, 6, true)) {
        out.add(const Mv(4, 6));
      }
      if ((p.castle & 8) != 0 && b[3] == 0 && b[2] == 0 && b[1] == 0 && b[0] == -4 &&
          !attacked(b, 3, true) && !attacked(b, 2, true)) {
        out.add(const Mv(4, 2));
      }
    }
  }
  return out;
}

Pos applyMv(Pos p, Mv m) {
  final b = List<int>.from(p.b);
  final piece = b[m.from];
  final white = piece > 0;
  var castle = p.castle;
  var ep = -1;
  if (piece.abs() == 1 && p.ep != -1 && m.to == p.ep && b[m.to] == 0 && m.from % 8 != m.to % 8) {
    b[m.to + (white ? 8 : -8)] = 0;
  }
  b[m.to] = piece;
  b[m.from] = 0;
  if (piece.abs() == 1 && (m.to - m.from).abs() == 16) ep = (m.from + m.to) ~/ 2;
  if (m.promo != 0) b[m.to] = white ? m.promo : -m.promo;
  if (piece.abs() == 6 && (m.to - m.from).abs() == 2) {
    if (m.to > m.from) {
      b[m.from + 1] = b[m.from + 3];
      b[m.from + 3] = 0;
    } else {
      b[m.from - 1] = b[m.from - 4];
      b[m.from - 4] = 0;
    }
  }
  if (piece == 6) castle &= ~3;
  if (piece == -6) castle &= ~12;
  for (final sq in [m.from, m.to]) {
    if (sq == 63) castle &= ~1;
    if (sq == 56) castle &= ~2;
    if (sq == 7) castle &= ~4;
    if (sq == 0) castle &= ~8;
  }
  return Pos(b, !p.white, castle, ep);
}

List<Mv> legalMoves(Pos p) {
  final res = <Mv>[];
  for (final m in _pseudo(p)) {
    final n = applyMv(p, m);
    final k = _kingSq(n.b, p.white);
    if (k >= 0 && !attacked(n.b, k, !p.white)) res.add(m);
  }
  return res;
}

Mv? _find(Pos p, String s) {
  for (final m in legalMoves(p)) {
    if (m.str == s) return m;
  }
  return null;
}

class ChessGame {
  final Pos pos;
  final Mv? last;
  final List<Mv> legal;
  ChessGame(this.pos, this.last, this.legal);

  factory ChessGame.from(List<String> moves) {
    var p = Pos.start();
    Mv? last;
    for (final s in moves) {
      final m = _find(p, s);
      if (m == null) break;
      p = applyMv(p, m);
      last = m;
    }
    return ChessGame(p, last, legalMoves(p));
  }
}

bool _insufficient(List<int> b) {
  final others = <int>[];
  for (final v in b) {
    if (v != 0 && v.abs() != 6) others.add(v.abs());
  }
  if (others.isEmpty) return true;
  if (others.length == 1 && (others[0] == 2 || others[0] == 3)) return true;
  return false;
}

// 'first' = সাদা জিতেছে, 'second' = কালো জিতেছে, 'draw', অথবা null (খেলা চলছে)
String? chessResult(List<String> moves) {
  final g = ChessGame.from(moves);
  if (g.legal.isEmpty) {
    if (inCheck(g.pos)) return g.pos.white ? 'second' : 'first';
    return 'draw';
  }
  if (_insufficient(g.pos.b)) return 'draw';
  return null;
}

// ---------------- বট ----------------
int _eval(Pos p) {
  var s = 0;
  for (var sq = 0; sq < 64; sq++) {
    final pc = p.b[sq];
    if (pc == 0) continue;
    final t = pc.abs();
    final r = sq ~/ 8, c = sq % 8;
    var v = _val[t];
    if (t == 1) {
      final adv = pc > 0 ? 6 - r : r - 1;
      v += adv * 6;
    }
    if (t == 2 || t == 3) {
      final d = (r - 3.5).abs() + (c - 3.5).abs();
      v += ((7 - d) * 4).round();
    }
    s += pc > 0 ? v : -v;
  }
  return p.white ? s : -s;
}

int _nega(Pos p, int depth, int alpha, int beta) {
  final moves = legalMoves(p);
  if (moves.isEmpty) return inCheck(p) ? -100000 - depth : 0;
  if (depth == 0) return _eval(p);
  moves.sort((a, b) => (p.b[b.to] != 0 ? 1 : 0) - (p.b[a.to] != 0 ? 1 : 0));
  var best = -1000000;
  for (final m in moves) {
    final s = -_nega(applyMv(p, m), depth - 1, -beta, -alpha);
    if (s > best) best = s;
    if (best > alpha) alpha = best;
    if (alpha >= beta) break;
  }
  return best;
}

String? chessBotMove(List<String> moves) {
  final g = ChessGame.from(moves);
  if (g.legal.isEmpty) return null;
  final rnd = Random();
  Mv? bestMove;
  var bestScore = -10000000;
  for (final m in g.legal) {
    final s = -_nega(applyMv(g.pos, m), chessBotDepth - 1, -1000000, 1000000) + rnd.nextInt(25);
    if (s > bestScore) {
      bestScore = s;
      bestMove = m;
    }
  }
  return bestMove?.str;
}

// ---------------- বোর্ড ----------------
String _glyph(int t) =>
    const ['\u265F', '\u265E', '\u265D', '\u265C', '\u265B', '\u265A'][t - 1] + '\uFE0E';

const _light = Color(0xFFFFE0EC);
const _dark = Color(0xFFE8A0BF);

class ChessView extends StatefulWidget {
  final List<String> moves;
  final bool iAmWhite, enabled;
  final void Function(String) onMove;
  const ChessView({
    super.key,
    required this.moves,
    required this.iAmWhite,
    required this.enabled,
    required this.onMove,
  });
  @override
  State<ChessView> createState() => _ChessViewState();
}

class _ChessViewState extends State<ChessView> {
  int? sel;

  @override
  void didUpdateWidget(covariant ChessView old) {
    super.didUpdateWidget(old);
    if (old.moves.length != widget.moves.length) sel = null;
  }

  Future<void> _promo(List<Mv> cands) async {
    final pick = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('♟ → ?'),
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final q in const [5, 4, 3, 2])
              GestureDetector(
                onTap: () => Navigator.pop(ctx, q),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(_glyph(q), style: const TextStyle(fontSize: 40)),
                ),
              ),
          ]),
        ],
      ),
    );
    if (pick == null) return;
    final m = cands.firstWhere((x) => x.promo == pick);
    widget.onMove(m.str);
    if (mounted) setState(() => sel = null);
  }

  void _tap(ChessGame g, int sq) {
    if (!widget.enabled) return;
    final pc = g.pos.b[sq];
    if (sel != null) {
      final cands = g.legal.where((m) => m.from == sel && m.to == sq).toList();
      if (cands.isNotEmpty) {
        if (cands.length > 1) {
          _promo(cands);
        } else {
          widget.onMove(cands.first.str);
          setState(() => sel = null);
        }
        return;
      }
    }
    if (pc != 0 && (pc > 0) == g.pos.white) {
      setState(() => sel = sq);
    } else {
      setState(() => sel = null);
    }
  }

  Widget _cell(ChessGame g, int sq, double cell, Set<int> targets, bool chk) {
    final pc = g.pos.b[sq];
    final r = sq ~/ 8, c = sq % 8;
    var bg = (r + c) % 2 == 0 ? _light : _dark;
    final last = g.last;
    if (last != null && (last.from == sq || last.to == sq)) {
      bg = Color.alphaBlend(const Color(0x66FFEB3B), bg);
    }
    if (sel == sq) bg = Color.alphaBlend(const Color(0x8866BB6A), bg);
    if (chk && pc.abs() == 6 && (pc > 0) == g.pos.white) {
      bg = Color.alphaBlend(const Color(0x99F44336), bg);
    }
    final isWhitePiece = pc > 0;
    return GestureDetector(
      onTap: () => _tap(g, sq),
      child: Container(
        width: cell,
        height: cell,
        color: bg,
        alignment: Alignment.center,
        child: Stack(alignment: Alignment.center, children: [
          if (pc != 0)
            Text(
              _glyph(pc.abs()),
              style: TextStyle(
                fontSize: cell * 0.74,
                height: 1,
                color: isWhitePiece ? Colors.white : const Color(0xFF2B1B24),
                shadows: isWhitePiece
                    ? const [
                        Shadow(offset: Offset(1, 1), color: Colors.black87),
                        Shadow(offset: Offset(-1, -1), color: Colors.black87),
                        Shadow(offset: Offset(1, -1), color: Colors.black87),
                        Shadow(offset: Offset(-1, 1), color: Colors.black87),
                      ]
                    : null,
              ),
            ),
          if (targets.contains(sq))
            Container(
              width: cell * (pc == 0 ? 0.28 : 0.86),
              height: cell * (pc == 0 ? 0.28 : 0.86),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pc == 0 ? const Color(0x55000000) : null,
                border: pc == 0 ? null : Border.all(color: const Color(0x88000000), width: 3),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = ChessGame.from(widget.moves);
    final chk = inCheck(g.pos);
    final targets = <int>{};
    if (sel != null) {
      for (final m in g.legal) {
        if (m.from == sel) targets.add(m.to);
      }
    }
    return LayoutBuilder(builder: (ctx, box) {
      final size = min(box.maxWidth, box.maxHeight);
      final cell = size / 8;
      return SizedBox(
        width: size,
        height: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Column(children: [
            for (var i = 0; i < 8; i++)
              Row(children: [
                for (var j = 0; j < 8; j++)
                  _cell(
                    g,
                    widget.iAmWhite ? i * 8 + j : (7 - i) * 8 + (7 - j),
                    cell,
                    targets,
                    chk,
                  ),
              ]),
          ]),
        ),
      );
    });
  }
}
