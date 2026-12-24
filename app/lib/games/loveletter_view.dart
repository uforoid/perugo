import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Colour of each card, so a name is recognisable at a glance.
const Map<String, Color> _coloriCarte = {
  'guardia': Color(0xFF546E7A),
  'sacerdote': Color(0xFF00897B),
  'barone': Color(0xFF8D6E63),
  'ancella': Color(0xFF43A047),
  'principe': Color(0xFF3949AB),
  're': Color(0xFFEF6C00),
  'contessa': Color(0xFF6A1B9A),
  'principessa': Color(0xFFD81B60),
};

Color _coloreCarta(String carta) =>
    _coloriCarte[carta] ?? const Color(0xFF5E35B1);

String _nomeCarta(String carta) {
  if (carta.isEmpty) return 'Carta';
  return carta[0].toUpperCase() + carta.substring(1);
}

List<Map<String, dynamic>> _lista(dynamic raw) =>
    ((raw as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);

/// Love Letter — la tua mano, gli scarti e le giocate possibili.
class LoveLetterView extends StatelessWidget {
  const LoveLetterView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final turn = c.pub['turn'] as String?;
    final myTurn = sub == 'turn' && turn == c.myId;
    final mano = _lista(c.me['mano']);
    final sbirciata = (c.me['sbirciata'] as Map?)?.cast<String, dynamic>();
    final azione = (c.pub['azione'] as Map?)?.cast<String, dynamic>();
    final scarti = _lista(c.pub['scarti']);
    final round = (c.pub['round'] as num?)?.toInt() ?? 1;
    final target = (c.pub['target'] as num?)?.toInt() ?? 4;
    final deckCount = (c.pub['deckCount'] as num?)?.toInt() ?? 0;
    final removed = (c.pub['removed'] as num?)?.toInt() ?? 0;

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, round, target),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _banner(accent, sub, myTurn, turn, round),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _mano(context, accent, mano, myTurn, sub),
                  if (sbirciata != null) ...[
                    const SizedBox(height: 12),
                    _sbirciata(accent, sbirciata),
                  ],
                  const SizedBox(height: 12),
                  _azione(accent, azione),
                  const SizedBox(height: 12),
                  _mazzo(accent, deckCount, removed, scarti),
                  const SizedBox(height: 12),
                  _risultato(accent),
                ],
              ),
            ),
          ),
          _controlli(context, accent, sub, myTurn),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- barra top ---

  Widget _topBar(Color accent, int round, int target) {
    final players = _lista(c.pub['players']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('Round $round', accent),
            const SizedBox(width: 8),
            _chip('Favori per vincere: $target', Colors.white24),
            ...players.map((p) {
              final id = '${p['id']}';
              final favori = (p['tokens'] as num?)?.toInt() ?? 0;
              return Padding(
                padding: const EdgeInsets.only(left: 6, top: 6, bottom: 6),
                child: SeatPill(
                  name: '${p['name']}',
                  accent: accent,
                  highlight: c.isTurn(id) && c.phase == 'playing',
                  dim: p['out'] == true,
                  leading: p['protected'] == true
                      ? const Icon(Icons.shield, size: 14, color: Colors.white70)
                      : null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < favori; i++)
                        Icon(Icons.mail, size: 12, color: accent),
                      if (p['out'] == true)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Text('fuori',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.white54)),
                        ),
                    ],
                  ),
                ),
              );
            }),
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

  Widget _banner(Color accent, String sub, bool myTurn, String? turn, int round) {
    String testo;
    var mine = false;
    switch (sub) {
      case 'turn':
        mine = myTurn;
        testo = myTurn
            ? 'Tocca a te: gioca una delle tue due carte'
            : 'Tocca a ${c.nameOf(turn)}…';
        break;
      case 'roundOver':
        testo = 'Round $round finito';
        break;
      case 'over':
        testo = 'Partita finita';
        break;
      default:
        testo = 'Aspetto gli altri giocatori…';
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: TurnBanner(
        key: ValueKey('banner-$sub-$turn'),
        text: testo,
        accent: accent,
        mine: mine,
      ),
    );
  }

  // ----------------------------------------------------------------- mano ---

  Widget _mano(BuildContext context, Color accent,
      List<Map<String, dynamic>> mano, bool myTurn, String sub) {
    final out = (c.pub['players'] as List?)?.any(
            (p) => (p as Map)['id'] == c.myId && p['out'] == true) ??
        false;
    String titolo;
    if (mano.isEmpty) {
      titolo = out ? 'Sei fuori da questo round' : 'Non hai carte in mano';
    } else if (myTurn) {
      titolo = 'Le tue carte: scegline una da giocare';
    } else {
      titolo = 'Le tue carte';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titolo,
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 6),
        if (mano.isEmpty)
          GlassCard(
            accent: accent,
            child: Row(
              children: [
                const Icon(Icons.hourglass_bottom,
                    size: 20, color: Colors.white54),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    out
                        ? 'La tua carta è sul tavolo: guarda gli altri.'
                        : 'Aspetta il tuo turno.',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(
              key: ValueKey('mano-${mano.map((m) => m['carta']).join('-')}-$sub'),
              children: [
                for (var i = 0; i < mano.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FlipIn(
                      delay: Duration(milliseconds: 70 * i),
                      child: _CartaGrande(
                        carta: '${mano[i]['carta']}',
                        valore: (mano[i]['valore'] as num?)?.toInt() ?? 0,
                        effetto: '${mano[i]['effetto']}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ sbirciata ---

  Widget _sbirciata(Color accent, Map<String, dynamic> s) {
    final carta = '${s['carta']}';
    return GlassCard(
      accent: accent,
      highlight: true,
      child: Row(
        children: [
          Icon(Icons.visibility, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hai sbirciato la mano di ${s['nome'] ?? 'un giocatore'}',
                  style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white70,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                FlipIn(
                  child: Row(
                    children: [
                      _CartaPiccola(
                          carta: carta,
                          valore: (s['valore'] as num?)?.toInt() ?? 0),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${s['effetto']}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white60)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Lo sai solo tu.',
                    style: TextStyle(fontSize: 11, color: Colors.white38)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- azione ---

  Widget _azione(Color accent, Map<String, dynamic>? azione) {
    if (azione == null) return const SizedBox.shrink();
    final by = '${azione['by']}';
    final carta = '${azione['carta']}';
    final bersaglio = azione['bersaglio'];
    final nome = azione['nome'];
    final esiti = (azione['esito'] as List?)?.map((e) => '$e').toList() ??
        const <String>[];
    final testa = '${c.nameOf(by)} gioca ${_nomeCarta(carta)}'
        '${bersaglio == null ? '' : ' su ${c.nameOf('$bersaglio')}'}'
        '${nome == null ? '' : ', nominando ${_nomeCarta('$nome')}'}';
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: GlassCard(
        key: ValueKey('azione-$by-$carta-$nome-$bersaglio'),
        accent: accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.play_circle_outline, size: 20, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(testa,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            for (final e in esiti)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• $e',
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white70)),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- mazzo/scarti ---

  Widget _mazzo(Color accent, int deckCount, int removed,
      List<Map<String, dynamic>> scarti) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _mazzoCoperto(accent, deckCount),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mazzo: $deckCount carte',
                      style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                          fontWeight: FontWeight.w700)),
                  if (removed > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('$removed carte coperte fuori dal round',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white54)),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          scarti.isEmpty ? 'Scarti: nessuno' : 'Scarti (${scarti.length})',
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 6),
        if (scarti.isEmpty)
          const Text('Le carte giocate finiscono qui, davanti a tutti.',
              style: TextStyle(fontSize: 12, color: Colors.white38))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < scarti.length; i++)
                FlipIn(
                  key: ValueKey('scarto-$i-${scarti[i]['carta']}'),
                  delay: Duration(milliseconds: 30 * i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CartaPiccola(
                        carta: '${scarti[i]['carta']}',
                        valore: (scarti[i]['valore'] as num?)?.toInt() ?? 0,
                      ),
                      SizedBox(
                        width: 58,
                        child: Text(
                          c.nameOf('${scarti[i]['by']}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 9, color: Colors.white54),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _mazzoCoperto(Color accent, int deckCount) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      width: 58,
      height: 78,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(accent, Colors.black, 0.35) ?? accent,
            const Color(0xFF241733),
          ],
        ),
        border: Border.all(
            color: accent.withValues(alpha: deckCount > 0 ? 0.7 : 0.2)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.asset(
            'assets/games/loveletter.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(Icons.mail_outline,
                color: Colors.white.withValues(alpha: 0.55), size: 26),
          ),
          Positioned(
            bottom: 4,
            child: Text('$deckCount',
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- risultato ---

  Widget _risultato(Color accent) {
    final over = c.isOver;
    final result = (c.pub['result'] as Map?)?.cast<String, dynamic>();
    final last = (c.pub['lastResult'] as Map?)?.cast<String, dynamic>();
    if (over && result != null) {
      final winner = '${result['winner']}';
      final mine = winner == c.myId;
      return GlassCard(
        accent: accent,
        highlight: true,
        child: Column(
          children: [
            WinBurst(color: accent, size: 96),
            Text(
              mine
                  ? 'Hai vinto tu! La lettera è arrivata.'
                  : '${c.nameOf(winner)} vince la partita!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text('${result['tokens'] ?? ''} favori conquistati',
                style: const TextStyle(fontSize: 12, color: Colors.white60)),
          ],
        ),
      );
    }
    if (last == null) return const SizedBox.shrink();
    final winner = last['winner'];
    final motivo = '${last['motivo']}';
    String perche;
    switch (motivo) {
      case 'unico':
        perche = 'unico rimasto in gioco';
        break;
      case 'carte':
        perche = 'mazzo finito: la carta più alta era la sua'
            '${last['valore'] == null ? '' : ' (${last['valore']})'}';
        break;
      default:
        perche = 'Principessa scartata';
    }
    return GlassCard(
      accent: accent,
      highlight: true,
      child: Row(
        children: [
          Icon(Icons.emoji_events, color: accent, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  winner == null
                      ? 'Round ${last['round']} senza vincitore'
                      : '${c.nameOf('$winner')} vince il round ${last['round']}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(perche,
                      style: const TextStyle(
                          fontSize: 12, color: Colors.white60)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- controlli ---

  Widget _controlli(
      BuildContext context, Color accent, String sub, bool myTurn) {
    Widget child;
    if (sub == 'turn') {
      final giocate = _lista(c.me['giocate']);
      if (myTurn && giocate.isNotEmpty) {
        child = _SceltaMossa(
          key: ValueKey('scelta-${c.pub['round']}-${c.pub['turn']}'),
          c: c,
          accent: accent,
          giocate: giocate,
        );
      } else {
        child = Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            myTurn
                ? 'Nessuna carta giocabile'
                : 'Aspetto gli altri giocatori…',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.white54),
          ),
        );
      }
    } else if (sub == 'roundOver') {
      child = Column(
        children: [
          PartyButton(
            label: 'Prossimo round',
            icon: Icons.skip_next,
            accent: accent,
            onPressed: () => c.onIntent('next'),
          ),
        ],
      );
    } else if (sub == 'over') {
      if (c.isHostPhone || c.ownerId == null || c.ownerId == c.myId) {
        child = PartyButton(
          label: 'Nuova partita',
          icon: Icons.replay,
          accent: accent,
          onPressed: c.onRestart,
        );
      } else {
        child = const Text(
          'Aspetta chi ha creato la stanza per ricominciare',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60),
        );
      }
    } else {
      child = const SizedBox(height: 18);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Scelta della giocata: carta -> bersaglio -> carta da nominare.
// ---------------------------------------------------------------------------

class _SceltaMossa extends StatefulWidget {
  const _SceltaMossa({
    super.key,
    required this.c,
    required this.accent,
    required this.giocate,
  });

  final GameCtx c;
  final Color accent;
  final List<Map<String, dynamic>> giocate;

  @override
  State<_SceltaMossa> createState() => _SceltaMossaState();
}

class _SceltaMossaState extends State<_SceltaMossa> {
  String? _carta;
  String? _bersaglio;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final giocate = widget.giocate;

    // Le carte giocabili, nell'ordine in cui il server le propone.
    final carte = <String>[];
    final perCarta = <String, List<Map<String, dynamic>>>{};
    for (final m in giocate) {
      final k = '${m['carta']}';
      carte.add(k);
      (perCarta[k] ??= []).add(m);
    }
    final carteDistinte = <String>[];
    for (final k in carte) {
      if (!carteDistinte.contains(k)) carteDistinte.add(k);
    }
    final sel = _carta != null && carteDistinte.contains(_carta)
        ? _carta!
        : carteDistinte.first;
    final mosse = perCarta[sel]!;
    final bersagli = <String>[];
    final nomiPerBersaglio = <String, List<String>>{};
    for (final m in mosse) {
      if (m['bersaglio'] == null) continue;
      final b = '${m['bersaglio']}';
      if (!bersagli.contains(b)) bersagli.add(b);
      final n = m['nome'] == null ? null : '${m['nome']}';
      if (n != null) (nomiPerBersaglio[b] ??= []).add(n);
    }
    final selBersaglio =
        _bersaglio != null && bersagli.contains(_bersaglio) ? _bersaglio : null;
    final nomi = selBersaglio == null
        ? const <String>[]
        : (nomiPerBersaglio[selBersaglio] ?? const <String>[]);

    void gioca(Map<String, dynamic> m) {
      widget.c.onIntent('gioca', {
        'carta': '${m['carta']}',
        if (m['bersaglio'] != null) 'bersaglio': '${m['bersaglio']}',
        if (m['nome'] != null) 'nome': '${m['nome']}',
      });
      setState(() {
        _carta = null;
        _bersaglio = null;
      });
    }

    final righe = <Widget>[
      Text(
        selBersaglio == null
            ? 'Carta da giocare'
            : (nomi.isEmpty
                ? 'Su chi la giochi?'
                : 'Quale carta nomini?'),
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final k in carteDistinte)
            _ChipScelta(
              testo: _nomeCarta(k),
              colore: _coloreCarta(k),
              attivo: k == sel && selBersaglio == null,
              onTap: () {
                final senza = perCarta[k]!
                    .where((m) => m['bersaglio'] == null)
                    .toList(growable: false);
                if (senza.isNotEmpty) {
                  gioca(senza.first);
                  return;
                }
                setState(() {
                  _carta = k;
                  _bersaglio = null;
                });
              },
            ),
        ],
      ),
    ];

    if (selBersaglio == null && bersagli.isNotEmpty) {
      righe.addAll([
        const SizedBox(height: 10),
        const Text('Scegli il bersaglio',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in bersagli)
              _ChipScelta(
                testo: b == widget.c.myId ? 'te stesso' : widget.c.nameOf(b),
                colore: accent,
                attivo: false,
                onTap: () {
                  final conNome =
                      mosse.where((m) => m['bersaglio'] == b && m['nome'] != null);
                  if (conNome.isNotEmpty) {
                    setState(() => _bersaglio = b);
                    return;
                  }
                  final senzaNome = mosse
                      .where((m) => m['bersaglio'] == b)
                      .toList(growable: false);
                  if (senzaNome.isNotEmpty) gioca(senzaNome.first);
                },
              ),
          ],
        ),
      ]);
    }

    if (selBersaglio != null && nomi.isNotEmpty) {
      righe.addAll([
        const SizedBox(height: 10),
        Text('Bersaglio: ${widget.c.nameOf(selBersaglio)}',
            style: const TextStyle(
                fontSize: 12,
                color: Colors.white70,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in nomi)
              _ChipScelta(
                testo: _nomeCarta(n),
                colore: _coloreCarta(n),
                attivo: false,
                onTap: () {
                  final m = mosse.firstWhere(
                      (x) => x['bersaglio'] == selBersaglio && x['nome'] == n);
                  gioca(m);
                },
              ),
          ],
        ),
      ]);
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 260),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: righe,
        ),
      ),
    );
  }
}

/// Small tappable chip with a gentle pulse when it is the suggested one.
class _ChipScelta extends StatefulWidget {
  const _ChipScelta({
    required this.testo,
    required this.colore,
    required this.attivo,
    required this.onTap,
  });

  final String testo;
  final Color colore;
  final bool attivo;
  final VoidCallback onTap;

  @override
  State<_ChipScelta> createState() => _ChipSceltaState();
}

class _ChipSceltaState extends State<_ChipScelta>
    with SingleTickerProviderStateMixin {
  late final AnimationController _p = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.attivo) _p.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _ChipScelta old) {
    super.didUpdateWidget(old);
    if (widget.attivo && !_p.isAnimating) {
      _p.repeat(reverse: true);
    } else if (!widget.attivo && _p.isAnimating) {
      _p.stop();
      _p.value = 0;
    }
  }

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _p,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_p.value);
        return Transform.scale(scale: 1 + 0.04 * t, child: child);
      },
      child: Material(
        color: widget.colore.withValues(alpha: widget.attivo ? 0.85 : 0.35),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              widget.testo,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Le carte disegnate.
// ---------------------------------------------------------------------------

class _CartaGrande extends StatelessWidget {
  const _CartaGrande({
    required this.carta,
    required this.valore,
    required this.effetto,
  });

  final String carta;
  final int valore;
  final String effetto;

  @override
  Widget build(BuildContext context) {
    final colore = _coloreCarta(carta);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(colore, Colors.white, 0.18) ?? colore,
            Color.lerp(colore, Colors.black, 0.55) ?? colore,
          ],
        ),
        border: Border.all(color: colore.withValues(alpha: 0.9), width: 1.4),
        boxShadow: [
          BoxShadow(color: colore.withValues(alpha: 0.35), blurRadius: 14),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ValoreBadge(valore: valore, colore: colore),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nomeCarta(carta),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  effetto,
                  style: const TextStyle(
                      fontSize: 12.5, height: 1.3, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartaPiccola extends StatelessWidget {
  const _CartaPiccola({required this.carta, required this.valore});

  final String carta;
  final int valore;

  @override
  Widget build(BuildContext context) {
    final colore = _coloreCarta(carta);
    return Container(
      width: 58,
      height: 78,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(colore, Colors.white, 0.12) ?? colore,
            Color.lerp(colore, Colors.black, 0.5) ?? colore,
          ],
        ),
        border: Border.all(color: colore.withValues(alpha: 0.85)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _ValoreBadge(valore: valore, colore: colore, small: true),
          Flexible(
            child: Center(
              child: Text(
                _nomeCarta(carta),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ValoreBadge extends StatelessWidget {
  const _ValoreBadge({
    required this.valore,
    required this.colore,
    this.small = false,
  });

  final int valore;
  final Color colore;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final size = small ? 20.0 : 34.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.35),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
      ),
      child: Text(
        '$valore',
        style: TextStyle(
          fontSize: small ? 10 : 16,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}
