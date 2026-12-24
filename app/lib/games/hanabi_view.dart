import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Hanabi — the fireworks table, everybody else's cards and your own backs.
class HanabiView extends StatelessWidget {
  const HanabiView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final turn = c.pub['turn'] as String?;
    final myTurn = sub == 'turn' && turn == c.myId;
    final info = (c.pub['info'] as num?)?.toInt() ?? 0;
    final strikes = (c.pub['strikes'] as num?)?.toInt() ?? 0;
    final maxInfo = (c.pub['maxInfo'] as num?)?.toInt() ?? 8;
    final maxStrikes = (c.pub['maxStrikes'] as num?)?.toInt() ?? 3;
    final score = (c.pub['score'] as num?)?.toInt() ?? 0;
    final maxScore = (c.pub['maxScore'] as num?)?.toInt() ?? 25;
    final deck = (c.pub['deck'] as num?)?.toInt() ?? 0;
    final marks = _map(c.pub['marks']);
    final othersMe = _map(c.me['hands']);
    final myIds = _list(c.me['mine']).map((e) => '${e['id']}').toList();
    final others = c.seats.where((s) => s['id'] != c.myId).toList();

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, info, maxInfo, strikes, maxStrikes, deck, score,
              maxScore),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _banner(accent, sub, myTurn, turn, info),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _piles(),
                  const SizedBox(height: 12),
                  _lastMoveCard(accent),
                  const SizedBox(height: 12),
                  for (final s in others) ...[
                    _otherHand(
                      context,
                      accent,
                      '${s['id']}',
                      _list(othersMe['${s['id']}']),
                      myTurn && info > 0,
                      marks,
                    ),
                    const SizedBox(height: 10),
                  ],
                  _resultCard(accent, sub),
                ],
              ),
            ),
          ),
          _myHand(context, accent, myIds, marks, myTurn, sub),
          _controls(context, accent, sub, myTurn, info, others, score, maxScore),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- helpers ---

  static Map<String, dynamic> _map(dynamic raw) =>
      raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};

  static List<Map<String, dynamic>> _list(dynamic raw) => raw is List
      ? raw.map((e) => _map(e)).toList(growable: false)
      : const <Map<String, dynamic>>[];

  static Map<String, dynamic> _markOf(
      Map<String, dynamic> marks, String cardId) {
    final raw = marks[cardId];
    return raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};
  }

  // ------------------------------------------------------------------ bar ---

  Widget _topBar(Color accent, int info, int maxInfo, int strikes, int maxStrikes,
      int deck, int score, int maxScore) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('Punti $score/$maxScore', accent),
            const SizedBox(width: 8),
            _chip('Mazzo $deck', Colors.white24),
            const SizedBox(width: 8),
            _chip('Indizi $info/$maxInfo', Colors.white24),
            const SizedBox(width: 8),
            _chip('Errori $strikes/$maxStrikes',
                strikes > 0 ? Colors.redAccent : Colors.white24),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      );

  // --------------------------------------------------------------- banner ---

  Widget _banner(
      Color accent, String sub, bool myTurn, String? turn, int info) {
    String text;
    var mine = false;
    if (sub == 'over') {
      text = 'Fuochi finiti';
    } else if (myTurn) {
      text = info > 0
          ? 'Tocca a te: gioca, scarta o indizio'
          : 'Tocca a te: gioca o scarta (nessun indizio)';
      mine = true;
    } else {
      text = turn == null
          ? 'Aspetto gli altri giocatori…'
          : 'Tocca a ${c.nameOf(turn)}';
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: TurnBanner(
        key: ValueKey('banner-$text'),
        text: text,
        accent: accent,
        mine: mine,
      ),
    );
  }

  // ---------------------------------------------------------------- piles ---

  Widget _piles() {
    final piles = _list(c.pub['piles']);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in piles)
          _Pile(
            key: ValueKey('pile-${p['seme']}'),
            suit: '${p['seme']}',
            top: (p['top'] as num?)?.toInt() ?? 0,
          ),
      ],
    );
  }

  // ----------------------------------------------------------- last move ---

  Widget _lastMoveCard(Color accent) {
    final move = _map(c.pub['lastMove']);
    if (move.isEmpty) return const SizedBox.shrink();
    final who = c.nameOf('${move['by']}');
    final tipo = '${move['tipo']}';
    final seme = '${move['seme']}';
    final numero = move['numero'];
    String text;
    IconData icon;
    if (tipo == 'gioca' && move['ok'] == true) {
      text = '$who ha giocato il $numero ${_suitLabel(seme)}';
      icon = Icons.local_fire_department;
    } else if (tipo == 'gioca') {
      text = '$who ha sbagliato: il $numero ${_suitLabel(seme)} va scartato';
      icon = Icons.dangerous;
    } else if (tipo == 'scarta') {
      text = '$who ha scartato una carta';
      icon = Icons.delete_outline;
    } else {
      final to = c.nameOf('${move['bersaglio']}');
      final valore = move['valore'];
      final shown = move['tipoIndizio'] == 'colore'
          ? _suitLabel('$valore')
          : '$valore';
      text = '$who ha indicato "$shown" a $to';
      icon = Icons.visibility;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: GlassCard(
        key: ValueKey('move-${move['carta']}-${move['tipo']}-$seme-$numero'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        accent: accent,
        child: Row(
          children: [
            Icon(icon,
                size: 18,
                color: tipo == 'gioca' && move['ok'] != true
                    ? Colors.redAccent
                    : accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- other hands ---

  Widget _otherHand(BuildContext context, Color accent, String id,
      List<Map<String, dynamic>> cards, bool canClue, Map<String, dynamic> marks) {
    final isTurn = c.pub['turn'] == id && c.phaseName == 'turn';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SeatPill(
              name: c.nameOf(id),
              accent: accent,
              highlight: isTurn,
              trailing: Text('${cards.length}',
                  style: const TextStyle(
                      fontSize: 11, color: Colors.white54)),
            ),
            const Spacer(),
            if (canClue)
              PartyButton(
                label: 'Indizio',
                icon: Icons.visibility,
                tone: PartyButtonTone.ghost,
                accent: accent,
                expand: false,
                onPressed: () => _openClue(context, id, cards),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (cards.isEmpty)
          const Text('Mano vuota',
              style: TextStyle(fontSize: 12, color: Colors.white38))
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final card in cards)
                FlipIn(
                  key: ValueKey('other-${card['id']}'),
                  child: GestureDetector(
                    onTap: canClue ? () => _openClue(context, id, cards) : null,
                    child: _HanabiCardTile(
                      key: ValueKey('tile-${card['id']}'),
                      suit: '${card['suit']}',
                      value: (card['value'] as num?)?.toInt() ?? 0,
                      mark: _markOf(marks, '${card['id']}'),
                      accent: accent,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  // -------------------------------------------------------------- my hand ---

  Widget _myHand(BuildContext context, Color accent, List<String> myIds,
      Map<String, dynamic> marks, bool myTurn, String sub) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sub == 'over'
                ? 'Le tue carte'
                : (myTurn
                    ? 'Le tue carte — tocca per giocare o scartare'
                    : 'Le tue carte (le vedono gli altri)'),
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < myIds.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FlipIn(
                      key: ValueKey('mine-${myIds[i]}'),
                      child: GestureDetector(
                        onTap: myTurn && sub == 'turn'
                            ? () => _openCard(context, myIds[i], i)
                            : null,
                        child: _TapPulse(
                          active: myTurn && sub == 'turn',
                          child: _HanabiCardTile(
                            key: ValueKey('back-${myIds[i]}'),
                            faceDown: true,
                            mark: _markOf(marks, myIds[i]),
                            accent: accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (myIds.isEmpty)
                  const Text('Non hai più carte',
                      style: TextStyle(fontSize: 12, color: Colors.white38)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- result ---

  Widget _resultCard(Color accent, String sub) {
    final res = _map(c.pub['result']);
    if (sub != 'over' || res.isEmpty) return const SizedBox.shrink();
    final score = (res['score'] as num?)?.toInt() ?? 0;
    final perfect = res['perfect'] == true;
    final defeated = res['defeated'] == true;
    final mistakes = _list(res['mistakes']);
    return GlassCard(
      accent: accent,
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                perfect
                    ? Icons.auto_awesome
                    : (defeated ? Icons.dangerous : Icons.local_fire_department),
                size: 30,
                color: defeated ? Colors.redAccent : accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      perfect
                          ? 'Spettacolo perfetto: 25!'
                          : (defeated
                              ? 'Tre errori: i fuochi si fermano qui'
                              : 'Punteggio: $score su 25'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(_scoreLabel(score),
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          if (mistakes.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Errori',
                style: TextStyle(fontSize: 12, color: Colors.white60)),
            const SizedBox(height: 4),
            for (final m in mistakes)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${c.nameOf('${m['by']}')}: ${m['numero']} ${_suitLabel('${m['seme']}')} fuori ordine',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _scoreLabel(int score) {
    if (score >= 25) return 'La partita perfetta.';
    if (score >= 20) return 'Ottimo spettacolo!';
    if (score >= 15) return 'Bel gioco.';
    if (score >= 10) return 'Si poteva fare meglio.';
    return 'I fuochi non sono partiti.';
  }

  // ------------------------------------------------------------ controls ---

  Widget _controls(BuildContext context, Color accent, String sub, bool myTurn,
      int info, List<Map<String, dynamic>> others, int score, int maxScore) {
    final children = <Widget>[];
    if (sub == 'turn' && myTurn) {
      children.add(Text(
        info > 0
            ? 'Tocca una tua carta per giocarla o scartarla, oppure dai un indizio a un compagno.'
            : 'Tocca una tua carta per giocarla o scartarla. Scartando recuperi un segnalino indizio.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      if (info > 0 && others.isNotEmpty) {
        children.add(const SizedBox(height: 10));
        children.add(Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in others)
              PartyButton(
                label: 'Indizio a ${c.nameOf('${s['id']}')}',
                icon: Icons.visibility_outlined,
                tone: PartyButtonTone.ghost,
                accent: accent,
                expand: false,
                onPressed: () => _openClue(context, '${s['id']}',
                    _list(_map(c.me['hands'])['${s['id']}'])),
              ),
          ],
        ));
      }
    } else if (sub == 'turn') {
      children.add(const Text('Aspetto gli altri giocatori…',
          style: TextStyle(fontSize: 12, color: Colors.white60)));
    }

    if (sub == 'over') {
      if (score >= maxScore) {
        children.add(WinBurst(color: accent, size: 84));
      }
      children.add(Text(
        score >= maxScore ? '25 su 25: perfetto!' : 'Punteggio finale: $score su $maxScore',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ));
      children.add(const SizedBox(height: 10));
      if (c.isHostPhone || c.ownerId == null || c.ownerId == c.myId) {
        children.add(PartyButton(
          label: 'Nuova partita',
          icon: Icons.replay,
          accent: accent,
          onPressed: c.onRestart,
        ));
      } else {
        children.add(const Text(
            'Aspetta chi ha creato la stanza per ricominciare',
            style: TextStyle(fontSize: 12, color: Colors.white60)));
      }
    }

    if (children.isEmpty) return const SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(children: children),
    );
  }

  // --------------------------------------------------------------- sheets ---

  Future<void> _openCard(BuildContext context, String cardId, int index) {
    final accent = PartyStyle.accent(c.info);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1B1226),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Carta ${index + 1}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Non conosci il suo valore: decidi tu.',
                  style: TextStyle(fontSize: 12, color: Colors.white60)),
              const SizedBox(height: 14),
              PartyButton(
                label: 'Gioca',
                icon: Icons.local_fire_department,
                accent: accent,
                onPressed: () {
                  Navigator.of(sheet).pop();
                  c.onIntent('gioca', {'carta': cardId});
                },
              ),
              const SizedBox(height: 10),
              PartyButton(
                label: 'Scarta (+1 indizio)',
                icon: Icons.delete_outline,
                tone: PartyButtonTone.ghost,
                accent: accent,
                onPressed: () {
                  Navigator.of(sheet).pop();
                  c.onIntent('scarta', {'carta': cardId});
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openClue(
      BuildContext context, String targetId, List<Map<String, dynamic>> hand) {
    final accent = PartyStyle.accent(c.info);
    final suits = <String>[];
    final numbers = <int>[];
    for (final card in hand) {
      final s = '${card['suit']}';
      final v = (card['value'] as num?)?.toInt() ?? 0;
      if (!suits.contains(s)) suits.add(s);
      if (!numbers.contains(v)) numbers.add(v);
    }
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1B1226),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Indizio a ${c.nameOf(targetId)}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Costa 1 segnalino. Scegli un colore o un numero.',
                  style: TextStyle(fontSize: 12, color: Colors.white60)),
              if (suits.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('Colore',
                    style: TextStyle(fontSize: 12, color: Colors.white60)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in suits)
                      _ClueButton(
                        label: _suitLabel(s),
                        color: _suitColor(s),
                        accent: accent,
                        onTap: () {
                          Navigator.of(sheet).pop();
                          c.onIntent('indizio', {
                            'bersaglio': targetId,
                            'tipo': 'colore',
                            'valore': s,
                          });
                        },
                      ),
                  ],
                ),
              ],
              if (numbers.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('Numero',
                    style: TextStyle(fontSize: 12, color: Colors.white60)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final n in numbers)
                      _ClueButton(
                        label: '$n',
                        color: accent,
                        accent: accent,
                        onTap: () {
                          Navigator.of(sheet).pop();
                          c.onIntent('indizio', {
                            'bersaglio': targetId,
                            'tipo': 'numero',
                            'valore': n,
                          });
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- palette ---

String _suitLabel(String suit) {
  switch (suit) {
    case 'rosso':
      return 'rosso';
    case 'giallo':
      return 'giallo';
    case 'verde':
      return 'verde';
    case 'blu':
      return 'blu';
    case 'bianco':
      return 'bianco';
    default:
      return suit;
  }
}

Color _suitColor(String suit) {
  switch (suit) {
    case 'rosso':
      return const Color(0xFFE53935);
    case 'giallo':
      return const Color(0xFFFDD835);
    case 'verde':
      return const Color(0xFF43A047);
    case 'blu':
      return const Color(0xFF1E88E5);
    case 'bianco':
      return const Color(0xFFECEFF1);
    default:
      return const Color(0xFF90A4AE);
  }
}

// --------------------------------------------------------------- widgets ---

/// One firework pile: the cards laid down in order for a single suit.
class _Pile extends StatelessWidget {
  const _Pile({super.key, required this.suit, required this.top});

  final String suit;
  final int top;

  @override
  Widget build(BuildContext context) {
    final color = _suitColor(suit);
    return Container(
      width: 62,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: top > 0 ? 0.85 : 0.22),
            color.withValues(alpha: top > 0 ? 0.45 : 0.10),
          ],
        ),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            transitionBuilder: (child, anim) => FlipIn(child: child),
            child: Text(
              top == 0 ? '–' : '$top',
              key: ValueKey('top-$suit-$top'),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: suit == 'bianco' ? const Color(0xFF1B1226) : Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _suitLabel(suit),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: suit == 'bianco'
                  ? const Color(0xFF1B1226)
                  : Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var v = 1; v <= 5; v++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Icon(
                    Icons.circle,
                    size: 6,
                    color: v <= top
                        ? Colors.white.withValues(alpha: 0.9)
                        : Colors.white.withValues(alpha: 0.18),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A card: face up (suit + number) or face down (your own, a back with the
/// clue marks on it).
class _HanabiCardTile extends StatelessWidget {
  const _HanabiCardTile({
    super.key,
    this.suit,
    this.value,
    this.mark,
    this.faceDown = false,
    required this.accent,
  });

  final String? suit;
  final int? value;
  final Map<String, dynamic>? mark;
  final bool faceDown;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final m = mark ?? const <String, dynamic>{};
    final marked = m.isNotEmpty;
    final suitColor = _suitColor(suit ?? '');
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      width: 46,
      height: 62,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: faceDown
              ? [const Color(0xFF3B2C55), const Color(0xFF20172E)]
              : [
                  Color.lerp(suitColor, Colors.white, 0.10) ?? suitColor,
                  Color.lerp(suitColor, Colors.black, 0.35) ?? suitColor,
                ],
        ),
        border: Border.all(
          color: marked
              ? accent.withValues(alpha: 0.95)
              : Colors.white.withValues(alpha: faceDown ? 0.25 : 0.35),
          width: marked ? 2 : 1.2,
        ),
        boxShadow: marked
            ? [BoxShadow(color: accent.withValues(alpha: 0.45), blurRadius: 12)]
            : null,
      ),
      child: Stack(
        children: [
          if (faceDown)
            Center(
              child: Image.asset(
                'assets/games/hanabi.png',
                width: 34,
                height: 34,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.auto_awesome,
                    size: 22, color: Colors.white.withValues(alpha: 0.28)),
              ),
            )
          else
            Center(
              child: Text(
                '$value',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: suit == 'bianco'
                      ? const Color(0xFF1B1226)
                      : Colors.white,
                ),
              ),
            ),
          // clue marks: the colour token on top, the number token at the bottom
          if (m['colore'] != null)
            Positioned(
              top: 3,
              right: 3,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: _suitColor('${m['colore']}'),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white70, width: 1),
                ),
              ),
            ),
          if (m['numero'] != null)
            Positioned(
              bottom: 2,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${m['numero']}',
                    style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small button used inside the clue sheet.
class _ClueButton extends StatelessWidget {
  const _ClueButton({
    required this.label,
    required this.color,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final Color color;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = color.computeLuminance() > 0.6;
    return Material(
      color: color.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: dark ? const Color(0xFF1B1226) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// Cheap pulse for anything tappable.
class _TapPulse extends StatefulWidget {
  const _TapPulse({required this.child, this.active = true});

  final Widget child;
  final bool active;

  @override
  State<_TapPulse> createState() => _TapPulseState();
}

class _TapPulseState extends State<_TapPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _TapPulse old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.active && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.scale(scale: 1 + 0.02 * t, child: child);
      },
      child: widget.child,
    );
  }
}
