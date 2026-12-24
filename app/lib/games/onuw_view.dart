import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// One Night Ultimate Werewolf — la notte, il giorno, il voto e la rivelazione.
///
/// La vista è una funzione della vista del server: non tiene stato di gioco,
/// solo la scelta in corso (es. i due giocatori da scambiare).
class OnuwView extends StatelessWidget {
  const OnuwView({super.key, required this.c});

  final GameCtx c;

  // ------------------------------------------------------------- costanti ---

  static const Map<String, String> _nomi = {
    'lupo': 'Lupo',
    'veggente': 'Veggente',
    'ladro': 'Ladro',
    'disturbatore': 'Disturbatore',
    'ubriaco': 'Ubriaco',
    'villico': 'Villico',
  };

  static const Map<String, String> _passi = {
    'lupi': 'I lupi si riconoscono',
    'veggente': 'Il veggente guarda una carta',
    'ladro': 'Il ladro può scambiare la sua carta',
    'disturbatore': 'Il disturbatore scambia due carte',
    'ubriaco': 'L\'ubriaco scambia con il centro',
  };

  static const Map<String, IconData> _icone = {
    'lupo': Icons.pets,
    'veggente': Icons.visibility,
    'ladro': Icons.back_hand,
    'disturbatore': Icons.shuffle,
    'ubriaco': Icons.local_bar,
    'villico': Icons.person,
  };

  static const Map<String, Color> _colori = {
    'lupo': Color(0xFFE53935),
    'veggente': Color(0xFF7E57C2),
    'ladro': Color(0xFFFFB300),
    'disturbatore': Color(0xFF26A69A),
    'ubriaco': Color(0xFFEC407A),
    'villico': Color(0xFF90A4AE),
  };

  static String _nomeRuolo(String? r) => _nomi[r] ?? 'Sconosciuto';
  static IconData _iconaRuolo(String? r) => _icone[r] ?? Icons.help_outline;
  static Color _coloreRuolo(String? r) => _colori[r] ?? const Color(0xFF607D8B);

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, sub),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _banner(accent, sub),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOut,
                child: KeyedSubtree(
                  key: ValueKey<String>('fase-$sub'),
                  child: _body(context, accent, sub),
                ),
              ),
            ),
          ),
          _controls(context, accent, sub),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- top bar ---

  Widget _topBar(Color accent, String sub) {
    final passo = c.pub['passo'] as String?;
    final numero = (c.pub['passoNumero'] as num?)?.toInt() ?? 0;
    final totale = (c.pub['passiTotale'] as num?)?.toInt() ?? 0;
    final mio = c.me['ruolo'] as String?;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip(_titoloFase(sub), accent),
            const SizedBox(width: 8),
            if (sub == 'notte' && passo != null) ...[
              _chip('Passo $numero di $totale', Colors.white24),
              const SizedBox(width: 8),
            ],
            _chip(
              'Sei: ${mio == null ? '?' : _nomeRuolo(mio)}',
              _coloreRuolo(mio),
            ),
          ],
        ),
      ),
    );
  }

  String _titoloFase(String sub) {
    switch (sub) {
      case 'notte':
        return 'Notte';
      case 'giorno':
        return 'Giorno';
      case 'voto':
        return 'Voto';
      case 'over':
        return 'Fine';
      default:
        return sub;
    }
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

  Widget _banner(Color accent, String sub) {
    final passo = c.pub['passo'] as String?;
    final tocca = c.me['tocca'] == true;
    String text;
    var mine = false;
    switch (sub) {
      case 'notte':
        if (tocca) {
          text = 'Tocca a te: ${_nomeRuolo(passo == 'lupi' ? 'lupo' : passo)}';
          mine = true;
        } else {
          text = 'Chiudi gli occhi: sta agendo '
              '${_nomeRuolo(passo == 'lupi' ? 'lupo' : passo)}';
        }
        break;
      case 'giorno':
        text = 'Discutete: chi è un lupo?';
        break;
      case 'voto':
        text = 'Votate chi eliminare';
        break;
      case 'over':
        text = 'Carte scoperte';
        break;
      default:
        text = sub;
    }
    return TurnBanner(text: text, accent: accent, mine: mine);
  }

  // ------------------------------------------------------------------- body ---

  Widget _body(BuildContext context, Color accent, String sub) {
    switch (sub) {
      case 'notte':
        return _notte(context, accent);
      case 'giorno':
        return _giorno(context, accent);
      case 'voto':
        return _voto(context, accent);
      case 'over':
        return _fine(accent);
      default:
        return const SizedBox.shrink();
    }
  }

  // ------------------------------------------------------------------ notte ---

  Widget _notte(BuildContext context, Color accent) {
    final passo = c.pub['passo'] as String?;
    final tocca = c.me['tocca'] == true;
    final agito = c.me['agito'] == true;
    final ruolo = c.me['ruolo'] as String?;
    final partenza = c.me['partenza'] as String?;
    final visto = (c.me['visto'] as Map?)?.cast<String, dynamic>();
    final complice = c.me['complice'] as String?;
    final haComplice = c.me.containsKey('complice');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _passi[passo] ?? 'Notte',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          tocca
              ? (agito ? 'Fatto. Conferma per continuare.' : 'Agisci in silenzio.')
              : 'Aspetta il tuo turno: gli altri non devono vederti.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 12),
        Center(
          child: FlipIn(
            key: ValueKey<String>('mia-${ruolo ?? partenza ?? '?'}'),
            child: _RoleFace(
              ruolo: ruolo ?? partenza,
              accent: accent,
              // L'ubriaco non sa più che carta ha: la carta resta coperta.
              coperta: ruolo == null,
              footer: ruolo == null ? 'Non sai chi sei' : null,
            ),
          ),
        ),
        if (haComplice) ...[
          const SizedBox(height: 12),
          _nota(
            complice == null || complice.isEmpty
                ? 'Sei l\'unico lupo: nessun complice.'
                : 'Il tuo complice è ${c.nameOf(complice)}.',
            Icons.pets,
            _coloreRuolo('lupo'),
          ),
        ],
        if (visto != null) ...[
          const SizedBox(height: 12),
          _vistoCard(visto),
        ],
        const SizedBox(height: 14),
        if (tocca && !agito) _azioneRuolo(context, accent, passo),
        if (tocca && agito)
          const Center(
            child: Text('Azione registrata: tocca Fatto per andare avanti.',
                style: TextStyle(fontSize: 12, color: Colors.white60)),
          ),
      ],
    );
  }

  Widget _azioneRuolo(BuildContext context, Color accent, String? passo) {
    switch (passo) {
      case 'lupi':
        return const Center(
          child: Text('Non devi fare nulla: hai visto chi è il tuo complice.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.white60)),
        );
      case 'veggente':
        return GlassCard(
          accent: accent,
          child: Column(
            children: [
              const Text('Chi vuoi guardare?',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              _seatWrap(
                accent: accent,
                onPick: (id) => c.onIntent('guarda', {'bersaglio': id}),
              ),
              const SizedBox(height: 10),
              PartyButton(
                label: 'Guarda 2 carte al centro',
                icon: Icons.layers,
                tone: PartyButtonTone.ghost,
                accent: accent,
                onPressed: () => c.onIntent('guarda', {'centro': true}),
              ),
            ],
          ),
        );
      case 'ladro':
        return GlassCard(
          accent: accent,
          child: Column(
            children: [
              const Text('Con chi vuoi scambiare la tua carta?',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              _seatWrap(
                accent: accent,
                escludiMe: true,
                onPick: (id) => c.onIntent('scambia', {'bersaglio': id}),
              ),
              const SizedBox(height: 10),
              const Text(
                'Puoi anche non scambiare: premi Fatto.',
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ],
          ),
        );
      case 'disturbatore':
        return _SceltaDue(accent: accent, c: c);
      case 'ubriaco':
        return GlassCard(
          accent: accent,
          child: Column(
            children: [
              const Text('Scambi la tua carta con una carta a caso del centro.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text('Non potrai guardarla.',
                  style: TextStyle(fontSize: 12, color: Colors.white60)),
              const SizedBox(height: 10),
              PartyButton(
                label: 'Scambia con il centro',
                icon: Icons.swap_vert,
                accent: accent,
                onPressed: () => c.onIntent('scambia', {'centro': true}),
              ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _vistoCard(Map<String, dynamic> visto) {
    final centro = (visto['centro'] as List?)?.map((e) => '$e').toList();
    if (centro != null) {
      return _nota(
        'Al centro hai visto: ${centro.map(_nomeRuolo).join(' e ')}.',
        Icons.layers,
        const Color(0xFF26A69A),
      );
    }
    final chi = visto['giocatore'];
    final carta = visto['carta'];
    return _nota(
      '${c.nameOf('$chi')} è ${_nomeRuolo('$carta')}.',
      _iconaRuolo('$carta'),
      _coloreRuolo('$carta'),
    );
  }

  Widget _nota(String testo, IconData icona, Color colore) => GlassCard(
        accent: colore,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icona, color: colore, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(testo,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ],
        ),
      );

  // ----------------------------------------------------------------- giorno ---

  Widget _giorno(BuildContext context, Color accent) {
    final tempo = (c.pub['tempo'] as num?)?.toInt() ?? 0;
    final totale = (c.pub['durataGiorno'] as num?)?.toInt() ?? 300;
    final votaOra =
        ((c.pub['votaOra'] as List?) ?? const []).map((e) => '$e').toSet();
    final richiesti = c.seats.length;
    final ruolo = c.me['ruolo'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _Countdown(secondi: tempo, totale: totale, accent: accent)),
        const SizedBox(height: 14),
        GlassCard(
          accent: accent,
          child: Row(
            children: [
              Icon(Icons.chat_bubble_outline, color: accent, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Una sola notte, un solo voto: convincete gli indecisi e '
                  'concentrate i voti su un lupo.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Pronti al voto',
                style: TextStyle(fontSize: 12, color: Colors.white60)),
            Text('${votaOra.length} su $richiesti',
                style: const TextStyle(fontSize: 12, color: Colors.white60)),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in c.seats)
              SeatPill(
                name: '${s['name']}',
                accent: accent,
                highlight: votaOra.contains('${s['id']}'),
                leading: Icon(
                  votaOra.contains('${s['id']}')
                      ? Icons.how_to_vote
                      : Icons.hourglass_bottom,
                  size: 14,
                  color: Colors.white54,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Center(
          child: _RoleFace(
            ruolo: ruolo ?? c.me['partenza'] as String?,
            accent: accent,
            small: true,
            coperta: ruolo == null,
            footer: ruolo == null ? 'Non sai chi sei' : null,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------- voto ---

  Widget _voto(BuildContext context, Color accent) {
    final mio = c.me['mioVoto'] as String?;
    final hanno =
        ((c.pub['hannoVotato'] as List?) ?? const []).map((e) => '$e').toSet();
    final hoVotato = hanno.contains(c.myId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          accent: accent,
          highlight: mio != null,
          child: Row(
            children: [
              Icon(Icons.how_to_vote, color: accent, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  mio == null
                      ? 'Scegli chi eliminare. Il più votato viene scoperto.'
                      : (mio == 'nessuno'
                          ? 'Ti sei astenuto.'
                          : 'Hai votato ${c.nameOf(mio)}.'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!hoVotato) ...[
          _seatWrap(
            accent: accent,
            onPick: (id) => c.onIntent('voto', {'bersaglio': id}),
            evidenzia: mio,
          ),
          const SizedBox(height: 10),
          PartyButton(
            label: 'Nessuno (mi astengo)',
            icon: Icons.do_not_disturb_on_outlined,
            tone: PartyButtonTone.ghost,
            accent: accent,
            onPressed: () => c.onIntent('voto', {'bersaglio': 'nessuno'}),
          ),
        ] else ...[
          const Text('Aspetto gli altri…',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final s in c.seats)
                SeatPill(
                  name: '${s['name']}',
                  accent: accent,
                  dim: !hanno.contains('${s['id']}'),
                  leading: Icon(
                    hanno.contains('${s['id']}')
                        ? Icons.check_circle
                        : Icons.hourglass_bottom,
                    size: 14,
                    color: Colors.white54,
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 6),
        Text('${hanno.length} voti su ${c.seats.length}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
      ],
    );
  }

  // ------------------------------------------------------------------- fine ---

  Widget _fine(Color accent) {
    final res = (c.pub['result'] as Map?)?.cast<String, dynamic>();
    final rivelo = ((res?['rivelo'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final vincitore = '${res?['vincitore'] ?? ''}';
    final vittima = '${res?['vittima'] ?? 'nessuno'}';
    final ruoloVittima = '${res?['ruolo'] ?? 'nessuno'}';
    final villaggio = vincitore == 'villaggio';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: WinBurst(color: accent, size: 96)),
        Text(
          villaggio ? 'Vince il villaggio!' : 'Vincono i lupi!',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          vittima == 'nessuno'
              ? 'Nessuno è stato eliminato: il voto era in parità o tutti si '
                  'sono astenuti.'
              : '${c.nameOf(vittima)} è stato eliminato: era ${_nomeRuolo(ruoloVittima)}.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.white70),
        ),
        const SizedBox(height: 16),
        const Text('Tutte le carte',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < rivelo.length; i++)
              FlipIn(
                key: ValueKey<String>('rivelo-${rivelo[i]['seat']}'),
                delay: Duration(milliseconds: 70 * i),
                child: Column(
                  children: [
                    _RoleFace(
                      ruolo: '${rivelo[i]['ruolo']}',
                      accent: accent,
                      small: true,
                      evidenzia: '${rivelo[i]['seat']}' == c.myId,
                    ),
                    const SizedBox(height: 4),
                    Text('${rivelo[i]['nome']}',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------- controlli ---

  Widget _controls(BuildContext context, Color accent, String sub) {
    final children = <Widget>[];

    if (sub == 'notte') {
      final tocca = c.me['tocca'] == true;
      if (tocca) {
        children.add(PartyButton(
          label: 'Fatto',
          icon: Icons.check,
          accent: accent,
          onPressed: () => c.onIntent('fatto'),
        ));
      } else {
        children.add(const Text(
          'Chiudi gli occhi e aspetta il tuo turno.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
      }
    }

    if (sub == 'giorno') {
      final votaOra =
          ((c.pub['votaOra'] as List?) ?? const []).map((e) => '$e').toSet();
      if (votaOra.contains(c.myId)) {
        children.add(const Text(
          'Hai chiesto il voto: aspetto gli altri.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
      } else {
        children.add(PartyButton(
          label: 'Andiamo al voto',
          icon: Icons.how_to_vote,
          accent: accent,
          onPressed: () => c.onIntent('vota_ora'),
        ));
      }
    }

    if (sub == 'over') {
      children.add(WinBurst(color: accent, size: 52));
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
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
      }
    }

    if (children.isEmpty) return const SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(children: children),
    );
  }

  // ------------------------------------------------------------------ pezzi ---

  Widget _seatWrap({
    required Color accent,
    required void Function(String id) onPick,
    bool escludiMe = false,
    String? evidenzia,
  }) {
    final lista = escludiMe
        ? c.seats.where((s) => '${s['id']}' != c.myId).toList()
        : c.seats;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final s in lista)
          GestureDetector(
            onTap: () => onPick('${s['id']}'),
            child: SeatPill(
              name: '${s['name']}',
              accent: accent,
              highlight: evidenzia != null && evidenzia == '${s['id']}',
              trailing: Icon(
                evidenzia != null && evidenzia == '${s['id']}'
                    ? Icons.check_circle
                    : Icons.touch_app,
                size: 14,
                color: Colors.white54,
              ),
            ),
          ),
      ],
    );
  }
}

/// Il disturbatore sceglie due giocatori: la scelta vive solo nella UI.
class _SceltaDue extends StatefulWidget {
  const _SceltaDue({required this.accent, required this.c});

  final Color accent;
  final GameCtx c;

  @override
  State<_SceltaDue> createState() => _SceltaDueState();
}

class _SceltaDueState extends State<_SceltaDue> {
  final List<String> _scelti = [];

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final accent = widget.accent;
    final altri =
        c.seats.where((s) => '${s['id']}' != c.myId).toList(growable: false);
    return GlassCard(
      accent: accent,
      child: Column(
        children: [
          const Text('Scegli due carte altrui da scambiare',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Non le guarderai.',
              style: TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final s in altri)
                GestureDetector(
                  onTap: () => setState(() {
                    final id = '${s['id']}';
                    if (_scelti.contains(id)) {
                      _scelti.remove(id);
                    } else if (_scelti.length < 2) {
                      _scelti.add(id);
                    } else {
                      _scelti
                        ..removeAt(0)
                        ..add(id);
                    }
                  }),
                  child: SeatPill(
                    name: '${s['name']}',
                    accent: accent,
                    highlight: _scelti.contains('${s['id']}'),
                    trailing: Icon(
                      _scelti.contains('${s['id']}')
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 14,
                      color: Colors.white54,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PartyButton(
            label: _scelti.length == 2
                ? 'Scambiali'
                : 'Scegli due giocatori (${_scelti.length}/2)',
            icon: Icons.shuffle,
            accent: accent,
            onPressed: _scelti.length == 2
                ? () => c.onIntent('scambia', {'a': _scelti[0], 'b': _scelti[1]})
                : null,
          ),
        ],
      ),
    );
  }
}

/// Conto alla rovescia del giorno, con un battito quando resta poco tempo.
class _Countdown extends StatefulWidget {
  const _Countdown({
    required this.secondi,
    required this.totale,
    required this.accent,
  });

  final int secondi;
  final int totale;
  final Color accent;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.secondi;
    final minuti = (s ~/ 60).toString().padLeft(2, '0');
    final secondi = (s % 60).toString().padLeft(2, '0');
    final poco = s <= 30;
    final colore = poco ? const Color(0xFFFF5252) : widget.accent;
    final frazione = widget.totale <= 0
        ? 0.0
        : (s / widget.totale).clamp(0.0, 1.0).toDouble();

    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_c.value);
        final scala = poco ? 1 + 0.05 * t : 1 + 0.02 * t;
        return Transform.scale(
          scale: scala,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              shape: BoxShape.rectangle,
              borderRadius: BorderRadius.circular(26),
              color: colore.withValues(alpha: 0.16 + 0.12 * t),
              border: Border.all(color: colore.withValues(alpha: 0.55 + 0.3 * t)),
              boxShadow: [
                BoxShadow(
                  color: colore.withValues(alpha: 0.16 + 0.2 * t),
                  blurRadius: 16 + 10 * t,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$minuti:$secondi',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    )),
                const SizedBox(height: 6),
                SizedBox(
                  width: 120,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: frazione,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: AlwaysStoppedAnimation<Color>(colore),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  poco ? 'Tempo quasi finito!' : 'Tempo per discutere',
                  style: const TextStyle(fontSize: 11, color: Colors.white60),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// La faccia di una carta ruolo: coperta, oppure con icona, nome e aiuto.
class _RoleFace extends StatelessWidget {
  const _RoleFace({
    required this.ruolo,
    required this.accent,
    this.small = false,
    this.coperta = false,
    this.evidenzia = false,
    this.footer,
  });

  final String? ruolo;
  final Color accent;
  final bool small;
  final bool coperta;
  final bool evidenzia;
  final String? footer;

  static const Map<String, String> _nomi = {
    'lupo': 'Lupo',
    'veggente': 'Veggente',
    'ladro': 'Ladro',
    'disturbatore': 'Disturbatore',
    'ubriaco': 'Ubriaco',
    'villico': 'Villico',
  };

  static const Map<String, String> _desc = {
    'lupo': 'Di notte riconosci l\'altro lupo.',
    'veggente': 'Guardi una carta di un giocatore o del centro.',
    'ladro': 'Scambi la tua carta e guardi quella nuova.',
    'disturbatore': 'Scambi due carte altrui senza guardarle.',
    'ubriaco': 'Scambi con il centro senza guardare.',
    'villico': 'Nessun potere: discuti e vota.',
  };

  static const Map<String, IconData> _icone = {
    'lupo': Icons.pets,
    'veggente': Icons.visibility,
    'ladro': Icons.back_hand,
    'disturbatore': Icons.shuffle,
    'ubriaco': Icons.local_bar,
    'villico': Icons.person,
  };

  static const Map<String, Color> _colori = {
    'lupo': Color(0xFFE53935),
    'veggente': Color(0xFF7E57C2),
    'ladro': Color(0xFFFFB300),
    'disturbatore': Color(0xFF26A69A),
    'ubriaco': Color(0xFFEC407A),
    'villico': Color(0xFF90A4AE),
  };

  @override
  Widget build(BuildContext context) {
    final r = coperta ? null : ruolo;
    final colore = r == null ? accent : (_colori[r] ?? accent);
    final larghezza = small ? 92.0 : 132.0;
    final altezza = small ? 118.0 : 168.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      width: larghezza,
      height: altezza,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.14),
            colore.withValues(alpha: 0.34),
          ],
        ),
        border: Border.all(
          color: evidenzia ? Colors.white : colore.withValues(alpha: 0.7),
          width: evidenzia ? 2.2 : 1.4,
        ),
        boxShadow: [
          BoxShadow(color: colore.withValues(alpha: 0.35), blurRadius: 16),
        ],
      ),
      child: r == null
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Image.asset(
                    'assets/games/onuw.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(Icons.nights_stay,
                        size: small ? 30 : 42, color: Colors.white54),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    footer ?? '?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: small ? 9 : 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            )
          : Padding(
              padding: EdgeInsets.all(small ? 6 : 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_icone[r] ?? Icons.help_outline,
                      size: small ? 24 : 34, color: Colors.white),
                  SizedBox(height: small ? 4 : 8),
                  Text(
                    _nomi[r] ?? '?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: small ? 12 : 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (!small) ...[
                    const SizedBox(height: 6),
                    Flexible(
                      child: Text(
                        footer ?? _desc[r] ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white70, height: 1.2),
                      ),
                    ),
                  ] else if (footer != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      footer!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 9, color: Colors.white70),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
