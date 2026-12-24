import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// How many illustrations the Dixit deck has (ids 0..35).
const int kDixitCarteTotali = 36;

/// Artwork of one card: `assets/dixit/card_00.png` … `card_35.png`.
String dixitCardAsset(int id) =>
    'assets/dixit/card_${id.toString().padLeft(2, '0')}.png';

/// The cover shown on the cards that are still face down.
const String dixitCoverAsset = 'assets/games/dixit.png';

int _i(dynamic v, [int fallback = 0]) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? fallback;
  return fallback;
}

int? _iOvunque(dynamic v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

List<int> _carte(dynamic raw) => ((raw as List?) ?? const [])
    .map(_iOvunque)
    .where((e) => e != null)
    .cast<int>()
    .toList(growable: false);

List<Map<String, dynamic>> _mappe(dynamic raw) => ((raw as List?) ?? const [])
    .map((e) => (e as Map).cast<String, dynamic>())
    .toList(growable: false);

/// A stable colour per card, so the face and the placeholder match.
Color _coloreCarta(int id) {
  final h = ((id * 47) % 360).toDouble();
  return HSLColor.fromAHSL(1, h, 0.55, 0.46).toColor();
}

/// Dixit — l'indizio, le carte al tavolo, il voto e il punteggio.
class DixitView extends StatelessWidget {
  const DixitView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final pub = c.pub;
    final me = c.me;
    final narratore = pub['narratore'] as String?;
    final testo = '${pub['testo'] ?? ''}';
    final round = _i(pub['round'], 1);
    final tavolo = _carte(pub['tavolo']);
    final riv = (pub['rivelazione'] as Map?)?.cast<String, dynamic>();

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, round, narratore),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _banner(accent, sub, narratore),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _indizio(accent, sub, testo, narratore),
                  const SizedBox(height: 12),
                  _tavolo(accent, sub, tavolo, riv, me),
                  if (riv != null) ...[
                    const SizedBox(height: 12),
                    _rivelazione(accent, riv),
                  ],
                  if (c.isOver) ...[
                    const SizedBox(height: 12),
                    _fine(accent),
                  ],
                ],
              ),
            ),
          ),
          _AreaGioco(c: c, accent: accent),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- barra top ---

  Widget _topBar(Color accent, int round, String? narratore) {
    final players = _mappe(c.pub['players']);
    final punti = _i(c.pub['puntiPerVincere'], 20);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('Round $round', accent),
            const SizedBox(width: 8),
            _chip('Si vince a $punti', Colors.white24),
            ...players.map((p) {
              final id = '${p['id']}';
              final puntiFatti = _i(p['score']);
              return Padding(
                padding: const EdgeInsets.only(left: 6, top: 6, bottom: 6),
                child: SeatPill(
                  name: '${p['name']}',
                  accent: accent,
                  highlight: id == narratore && c.phase == 'playing',
                  leading: id == narratore
                      ? const Icon(Icons.record_voice_over,
                          size: 14, color: Colors.white70)
                      : null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star, size: 12, color: accent),
                      const SizedBox(width: 3),
                      Text('$puntiFatti',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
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

  // ----------------------------------------------------------------- banner ---

  Widget _banner(Color accent, String sub, String? narratore) {
    final sonoNarratore = narratore != null && c.isMe(narratore);
    final puoiScegliere = c.me['puoiScegliere'] == true;
    final puoiVotare = c.me['puoiVotare'] == true;
    String testo;
    var mine = false;
    switch (sub) {
      case 'racconto':
        mine = sonoNarratore;
        testo = sonoNarratore
            ? 'Tocca a te: racconta una carta'
            : 'Tocca a ${c.nameOf(narratore)}: sta scrivendo l\'indizio…';
        break;
      case 'scelta':
        mine = puoiScegliere;
        testo = puoiScegliere
            ? 'Scegli una tua carta che sta bene con l\'indizio'
            : (sonoNarratore
                ? 'Aspetto le carte degli altri…'
                : 'Aspetto gli altri giocatori…');
        break;
      case 'voto':
        mine = puoiVotare;
        testo = puoiVotare
            ? 'Vota la carta che credi del narratore'
            : (sonoNarratore
                ? 'Il narratore guarda: si vota la sua carta'
                : 'Aspetto gli altri voti…');
        break;
      case 'risultato':
        testo = 'Round ${_i(c.pub['round'], 1)} finito';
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
        key: ValueKey('dixit-banner-$sub-$narratore'),
        text: testo,
        accent: accent,
        mine: mine,
      ),
    );
  }

  // ---------------------------------------------------------------- indizio ---

  Widget _indizio(Color accent, String sub, String testo, String? narratore) {
    if (testo.isEmpty) {
      final sonoNarratore = narratore == c.myId;
      return GlassCard(
        accent: accent,
        child: Row(
          children: [
            Icon(Icons.auto_stories_outlined, color: accent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                sonoNarratore
                    ? 'Scegli una carta e scrivi l\'indizio: una parola o una frase.'
                    : '${c.nameOf(narratore)} sta scegliendo la carta e l\'indizio…',
                style: const TextStyle(fontSize: 13, color: Colors.white70),
              ),
            ),
          ],
        ),
      );
    }
    return GlassCard(
      accent: accent,
      highlight: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_stories, color: accent, size: 18),
              const SizedBox(width: 8),
              Text('L\'indizio di ${c.nameOf(narratore)}',
                  style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white60,
                      fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            testo,
            key: const Key('dixit-indizio'),
            style: const TextStyle(
                fontSize: 21, fontWeight: FontWeight.w900, height: 1.25),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- tavolo ---

  Widget _tavolo(Color accent, String sub, List<int> tavolo,
      Map<String, dynamic>? riv, Map<String, dynamic> me) {
    if (tavolo.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Il tavolo è vuoto',
              style: TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 6),
          GlassCard(
            accent: accent,
            child: Row(
              children: [
                const Icon(Icons.layers_outlined,
                    size: 20, color: Colors.white54),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    c.pub['sub'] == 'racconto'
                        ? 'La carta del narratore e quelle scelte finiranno qui, mescolate.'
                        : 'Le carte scelte stanno arrivando sul tavolo…',
                    style: const TextStyle(
                        color: Colors.white60, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Where each card ended up in the reveal, if there is one.
    final carteRiv = riv == null ? const <Map<String, dynamic>>[] : _mappe(riv['carte']);
    final perCarta = <int, Map<String, dynamic>>{
      for (final r in carteRiv)
        if (_iOvunque(r['carta']) != null) _iOvunque(r['carta'])!: r,
    };
    final rivelandato = perCarta.isNotEmpty;
    final carteVotabili = _carte(me['carteVotabili']);
    final puoiVotare = me['puoiVotare'] == true;
    final miaScelta = _iOvunque(me['scelta']);
    final mioVoto = _iOvunque(me['voto']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rivelandato
              ? 'Le carte del round'
              : 'Sul tavolo: ${tavolo.length} carte coperte',
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 12,
          children: [
            for (var i = 0; i < tavolo.length; i++)
              _cartaTavolo(
                accent: accent,
                indice: i,
                carta: tavolo[i],
                rivelata: rivelandato
                    ? perCarta[tavolo[i]]
                    : null,
                puoVotare: puoiVotare && carteVotabili.contains(tavolo[i]),
                eMia: miaScelta == tavolo[i],
                votata: mioVoto == tavolo[i],
              ),
          ],
        ),
      ],
    );
  }

  Widget _cartaTavolo({
    required Color accent,
    required int indice,
    required int carta,
    required Map<String, dynamic>? rivelata,
    required bool puoVotare,
    required bool eMia,
    required bool votata,
  }) {
    final scoperta = rivelata != null;
    final narratore = rivelata != null && rivelata['narratore'] == true;
    final owner = rivelata == null ? null : rivelata['owner'];
    final nome = rivelata == null
        ? null
        : (rivelata['nome'] ?? (owner == null ? null : c.nameOf('$owner')));
    final voti = rivelata == null ? const <int>[] : _carte(rivelata['voti']);

    return SizedBox(
      width: 96,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FlipIn(
            key: ValueKey('dixit-tavolo-$carta-${scoperta ? 'su' : 'giu'}'),
            delay: Duration(milliseconds: 60 * indice),
            child: _CartaDixit(
              carta: carta,
              larghezza: 96,
              coperta: !scoperta,
              accent: accent,
              bordo: narratore
                  ? accent
                  : (eMia ? Colors.white54 : Colors.white24),
              spessore: narratore ? 2.4 : 1.4,
            ),
          ),
          const SizedBox(height: 5),
          if (scoperta)
            Column(
              children: [
                Text(
                  narratore ? '${nome ?? ''} · narratore' : '${nome ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: narratore ? FontWeight.w900 : FontWeight.w600,
                    color: narratore ? accent : Colors.white70,
                  ),
                ),
                if (voti.isNotEmpty)
                  Text(
                    voti.length == 1
                        ? '1 voto'
                        : '${voti.length} voti',
                    style: const TextStyle(
                        fontSize: 10, color: Colors.white54),
                  ),
              ],
            )
          else if (puoVotare)
            _BottoneVoto(
              accent: accent,
              etichetta: 'Carta ${indice + 1}',
              votata: votata,
              onTap: () => c.onIntent('voto', {'carta': carta}),
              chiave: ValueKey('dixit-voto-$carta'),
            )
          else
            Text(
              eMia ? 'Carta ${indice + 1} · tua' : 'Carta ${indice + 1}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.white54),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ rivelazione ---

  Widget _rivelazione(Color accent, Map<String, dynamic> riv) {
    final carte = _mappe(riv['carte']);
    final voti = _mappe(riv['voti']);
    final punti = (riv['punti'] as Map?)?.cast<String, dynamic>() ?? const {};
    final tipo = '${riv['tipo'] ?? ''}';
    final proprietario = <int, String>{
      for (final k in carte)
        if (_iOvunque(k['carta']) != null)
          _iOvunque(k['carta'])!: '${k['nome'] ?? ''}',
    };

    String perche;
    switch (tipo) {
      case 'tutti':
        perche = 'Hanno indovinato tutti: il narratore resta a secco.';
        break;
      case 'nessuno':
        perche = 'Non ha indovinato nessuno: il narratore resta a secco.';
        break;
      default:
        perche = 'Qualcuno ha indovinato: punti al narratore e a chi ha visto giusto.';
    }

    return GlassCard(
      accent: accent,
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Round ${_i(riv['round'], 1)} — il verdetto',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(perche,
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 10),
          for (var i = 0; i < carte.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(
                    carte[i]['narratore'] == true
                        ? Icons.record_voice_over
                        : Icons.person,
                    size: 15,
                    color: carte[i]['narratore'] == true
                        ? accent
                        : Colors.white54,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Carta ${i + 1}: ${carte[i]['nome'] ?? '—'}'
                      '${carte[i]['narratore'] == true ? ' (narratore)' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: carte[i]['narratore'] == true
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    _testoVoti(_carte(carte[i]['voti'])),
                    style: const TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const Text('Chi ha votato cosa',
              style: TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 4),
          for (final v in voti)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  Icon(
                    v['giusto'] == true ? Icons.check_circle : Icons.cancel,
                    size: 14,
                    color: v['giusto'] == true
                        ? const Color(0xFF66BB6A)
                        : Colors.white30,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${v['nome'] ?? c.nameOf('${v['chi']}')} → '
                      '${proprietario[_iOvunque(v['carta'])] ?? '—'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in punti.entries)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: Text(
                    '${c.nameOf(e.key)} +${_i(e.value)}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _testoVoti(List<int> voti) {
    if (voti.isEmpty) return 'nessun voto';
    if (voti.length == 1) return '1 voto: ${c.nameOf('${voti.first}')}';
    return '${voti.length} voti: '
        '${voti.map((e) => c.nameOf('$e')).join(', ')}';
  }

  // ------------------------------------------------------------------- fine ---

  Widget _fine(Color accent) {
    final res = (c.pub['result'] as Map?)?.cast<String, dynamic>();
    if (res == null) return const SizedBox.shrink();
    final vincitore = '${res['vincitore']}';
    final mio = vincitore == c.myId;
    final classifica = _mappe(res['classifica']);
    return GlassCard(
      accent: accent,
      highlight: true,
      child: Column(
        children: [
          WinBurst(color: accent, size: 96),
          Text(
            mio
                ? 'Hai vinto tu!'
                : '${res['nome'] ?? c.nameOf(vincitore)} vince la partita!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text('${res['punti'] ?? ''} punti',
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 10),
          for (var i = 0; i < classifica.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${i + 1}°',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: i == 0 ? accent : Colors.white54)),
                  ),
                  Expanded(
                    child: Text(
                      '${classifica[i]['nome'] ?? c.nameOf('${classifica[i]['seat']}')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Text('${_i(classifica[i]['punti'])} punti',
                      style: const TextStyle(
                          fontSize: 12, color: Colors.white70)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mano e comandi: la selezione della carta, l'indizio da scrivere, i pulsanti.
// ---------------------------------------------------------------------------

class _AreaGioco extends StatefulWidget {
  const _AreaGioco({required this.c, required this.accent});

  final GameCtx c;
  final Color accent;

  @override
  State<_AreaGioco> createState() => _AreaGiocoState();
}

class _AreaGiocoState extends State<_AreaGioco> {
  final TextEditingController _testo = TextEditingController();
  int? _sel;

  @override
  void didUpdateWidget(covariant _AreaGioco old) {
    super.didUpdateWidget(old);
    // A new round or a new phase starts: drop the old selection and the text.
    final prima = '${old.c.pub['round']}-${old.c.phaseName}';
    final ora = '${widget.c.pub['round']}-${widget.c.phaseName}';
    if (prima != ora) {
      _sel = null;
      _testo.clear();
    }
  }

  @override
  void dispose() {
    _testo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final accent = widget.accent;
    final sub = c.phaseName;
    final mano = _carte(c.me['mano']);
    final sonoNarratore = c.me['sonoNarratore'] == true;
    final puoiRaccontare = c.me['puoiRaccontare'] == true;
    final puoiScegliere = c.me['puoiScegliere'] == true;
    final puoiVotare = c.me['puoiVotare'] == true;
    final sel = mano.contains(_sel) ? _sel : null;

    final String titolo;
    if (mano.isEmpty) {
      titolo = 'Non hai più carte in mano';
    } else if (puoiRaccontare) {
      titolo = 'Le tue carte: toccane una da raccontare';
    } else if (puoiScegliere) {
      titolo = 'Le tue carte: scegline una da mettere sul tavolo';
    } else {
      titolo = 'Le tue carte';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titolo,
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 6),
          SizedBox(
            height: 102,
            child: mano.isEmpty
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Il tuo mazzo è vuoto per questo round.',
                        style: TextStyle(fontSize: 12, color: Colors.white38)),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final id in mano)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _cartaMano(
                              accent: accent,
                              id: id,
                              selezionata: sel == id,
                              toccabile: puoiRaccontare || puoiScegliere,
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          _comandi(
            c: c,
            accent: accent,
            sub: sub,
            sel: sel,
            sonoNarratore: sonoNarratore,
            puoiRaccontare: puoiRaccontare,
            puoiScegliere: puoiScegliere,
            puoiVotare: puoiVotare,
          ),
        ],
      ),
    );
  }

  Widget _cartaMano({
    required Color accent,
    required int id,
    required bool selezionata,
    required bool toccabile,
  }) {
    return GestureDetector(
      key: ValueKey('dixit-mano-$id'),
      onTap: toccabile
          ? () => setState(() => _sel = selezionata ? null : id)
          : null,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 160),
        scale: selezionata ? 1.0 : 0.94,
        child: _CartaDixit(
          carta: id,
          larghezza: 68,
          accent: accent,
          bordo: selezionata ? accent : Colors.white24,
          spessore: selezionata ? 2.6 : 1.2,
          alone: selezionata,
        ),
      ),
    );
  }

  Widget _comandi({
    required GameCtx c,
    required Color accent,
    required String sub,
    required int? sel,
    required bool sonoNarratore,
    required bool puoiRaccontare,
    required bool puoiScegliere,
    required bool puoiVotare,
  }) {
    final attesaScelte = _i(c.pub['attesaScelte']);
    final attesaVoti = _i(c.pub['attesaVoti']);

    Widget? child;

    if (sub == 'racconto' && puoiRaccontare) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('dixit-testo'),
            controller: _testo,
            maxLength: 80,
            maxLines: 2,
            minLines: 1,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _racconta(c, sel),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              labelText: 'Il tuo indizio (max 80 caratteri)',
              labelStyle: const TextStyle(fontSize: 13),
              counterText: '',
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.07),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: accent.withValues(alpha: 0.5)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: accent.withValues(alpha: 0.35)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          PartyButton(
            key: const Key('dixit-racconta'),
            label: sel == null ? 'Scegli prima una carta' : 'Racconta la carta',
            icon: Icons.auto_stories,
            accent: accent,
            onPressed: sel == null ? null : () => _racconta(c, sel),
          ),
        ],
      );
    } else if (sub == 'scelta' && puoiScegliere) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (attesaScelte > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                attesaScelte == 1
                    ? 'Manca ancora 1 giocatore'
                    : 'Mancano ancora $attesaScelte giocatori',
                style: const TextStyle(fontSize: 12, color: Colors.white54),
              ),
            ),
          PartyButton(
            key: const Key('dixit-scegli'),
            label: sel == null
                ? 'Tocca una carta per nasconderla'
                : 'Nascondi questa carta tra le altre',
            icon: Icons.visibility_off,
            accent: accent,
            onPressed:
                sel == null ? null : () => c.onIntent('scegli', {'carta': sel}),
          ),
        ],
      );
    } else if (sub == 'risultato' || sub == 'over') {
      if (sub == 'over') {
        if (c.isHostPhone || c.ownerId == null || c.ownerId == c.myId) {
          child = PartyButton(
            key: const Key('dixit-restart'),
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
        child = PartyButton(
          key: const Key('dixit-prossimo'),
          label: 'Prossimo round',
          icon: Icons.skip_next,
          accent: accent,
          onPressed: () => c.onIntent('prossimo'),
        );
      }
    } else if (sub == 'voto' && puoiVotare) {
      child = const Text(
        'Tocca «Carta N» sotto la carta che credi del narratore.',
        style: TextStyle(fontSize: 12, color: Colors.white60),
      );
    } else if (sub == 'voto') {
      child = Text(
        attesaVoti == 1
            ? 'Aspetto ancora 1 voto…'
            : (attesaVoti > 1
                ? 'Aspetto ancora $attesaVoti voti…'
                : 'Aspetto gli altri voti…'),
        style: const TextStyle(fontSize: 12, color: Colors.white54),
      );
    } else if (sub == 'scelta') {
      child = Text(
        attesaScelte <= 0
            ? 'Aspetto gli altri giocatori…'
            : 'Aspetto gli altri giocatori… ($attesaScelte)',
        style: const TextStyle(fontSize: 12, color: Colors.white54),
      );
    } else if (sub == 'racconto' && sonoNarratore) {
      child = const Text('Non hai carte da raccontare',
          style: TextStyle(fontSize: 12, color: Colors.white54));
    } else if (c.phase == 'lobby') {
      child = const Text('La partita non è ancora iniziata',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60));
    } else if (sub != 'over') {
      child = const Text('Aspetto gli altri giocatori…',
          style: TextStyle(fontSize: 12, color: Colors.white54));
    }

    return child ?? const SizedBox(height: 8);
  }

  void _racconta(GameCtx c, int? sel) {
    if (sel == null) return;
    final testo = _testo.text.trim();
    if (testo.isEmpty) return;
    c.onIntent('racconto', {'carta': sel, 'testo': testo});
    setState(() {
      _sel = null;
      _testo.clear();
    });
  }
}

// ---------------------------------------------------------------------------
// I pezzi disegnati: una carta, il coperchio, il pulsante di voto.
// ---------------------------------------------------------------------------

class _CartaDixit extends StatelessWidget {
  const _CartaDixit({
    required this.carta,
    required this.larghezza,
    required this.accent,
    this.coperta = false,
    this.bordo = Colors.white24,
    this.spessore = 1.2,
    this.alone = false,
  });

  final int carta;
  final double larghezza;
  final Color accent;
  final bool coperta;
  final Color bordo;
  final double spessore;
  final bool alone;

  @override
  Widget build(BuildContext context) {
    final altezza = larghezza * 1.4;
    final colore = _coloreCarta(carta);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: larghezza,
      height: altezza,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: coperta ? const Color(0xFF241733) : colore,
        border: Border.all(color: bordo, width: spessore),
        boxShadow: alone
            ? [BoxShadow(color: accent.withValues(alpha: 0.55), blurRadius: 16)]
            : [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35), blurRadius: 6),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: coperta
          ? Image.asset(
              dixitCoverAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _dorso(colore),
            )
          : Image.asset(
              dixitCardAsset(carta),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _segnaposto(colore),
            ),
    );
  }

  Widget _dorso(Color colore) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(accent, Colors.black, 0.45) ?? accent,
              const Color(0xFF1B1026),
            ],
          ),
        ),
        child: Center(
          child: Icon(Icons.auto_awesome,
              size: larghezza * 0.34,
              color: Colors.white.withValues(alpha: 0.35)),
        ),
      );

  /// Fallback when the artwork is missing: a coloured card with its number.
  Widget _segnaposto(Color colore) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(colore, Colors.white, 0.18) ?? colore,
              Color.lerp(colore, Colors.black, 0.5) ?? colore,
            ],
          ),
        ),
        child: Center(
          child: Text(
            '$carta',
            style: TextStyle(
              fontSize: larghezza * 0.34,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
      );
}

class _BottoneVoto extends StatelessWidget {
  const _BottoneVoto({
    required this.accent,
    required this.etichetta,
    required this.votata,
    required this.onTap,
    required this.chiave,
  });

  final Color accent;
  final String etichetta;
  final bool votata;
  final VoidCallback onTap;
  final Key chiave;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: chiave,
      color: votata ? accent : accent.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(votata ? Icons.how_to_vote : Icons.touch_app,
                  size: 13, color: Colors.white),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  votata ? 'Votata' : etichetta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
