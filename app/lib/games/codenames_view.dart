import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Colori delle carte (le stesse parole chiave del pacchetto delle regole).
const Color _blu = Color(0xFF1565C0);
const Color _rosso = Color(0xFFC62828);
const Color _neutro = Color(0xFF6D6A63);
const Color _assassino = Color(0xFF0E0E12);

/// Nomi delle squadre come si leggono dopo "squadra": la Rossa, la Blu.
const Map<String, String> _nomiSquadra = {'blu': 'Blu', 'rosso': 'Rossa'};

List<Map<String, dynamic>> _mappe(dynamic v) => ((v as List?) ?? const [])
    .map((e) => (e as Map).cast<String, dynamic>())
    .toList(growable: false);

Map<String, dynamic> _mappa(dynamic v) =>
    ((v as Map?) ?? const {}).cast<String, dynamic>();

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

Color _coloreDi(String? colore) {
  switch (colore) {
    case 'blu':
      return _blu;
    case 'rosso':
      return _rosso;
    case 'neutro':
      return _neutro;
    case 'assassino':
      return _assassino;
  }
  return Colors.white24;
}

String _etichettaSquadra(String? s) => _nomiSquadra[s] ?? 'Squadra';

/// Codenames — la griglia 5×5, le due squadre, l'indizio e i tentativi.
class CodenamesView extends StatelessWidget {
  const CodenamesView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final pub = c.pub;
    final me = c.me;

    final griglia = _mappe(pub['griglia']);
    final chiave = _lista(me['chiave']);
    final capitano = me['ruolo'] == 'capitano';
    final miaSquadra = '${me['squadra'] ?? ''}';
    final attiva = '${pub['squadraAttiva'] ?? 'blu'}';
    final indizio = _mappa(pub['indizio']);
    final capitani = _mappa(pub['capitani']);
    final rimaste = _mappa(pub['rimaste']);
    final totali = _mappa(pub['totali']);
    final tentativiRimasti = _n(pub['tentativiRimasti']);
    final tentativiTotali = _n(pub['tentativiTotali']);

    final mioTurno = miaSquadra == attiva && !c.isOver;
    final possoIndizio = mioTurno && capitano && sub == 'turno';
    final possoIndovinare = mioTurno && sub == 'indovinare';
    final capitanoAttivo = '${capitani[attiva] ?? ''}';

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _badges(accent, attiva, rimaste, totali, capitani),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: _banner(
                accent,
                sub,
                attiva,
                mioTurno,
                possoIndizio,
                possoIndovinare,
                capitanoAttivo,
                key: ValueKey('banner-$sub-$attiva-$capitanoAttivo'),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                children: [
                  _rigaIndizio(accent, indizio),
                  const SizedBox(height: 8),
                  _tentativi(accent, possoIndovinare, tentativiRimasti,
                      tentativiTotali, sub),
                  const SizedBox(height: 10),
                  _griglia(accent, griglia, chiave, capitano, possoIndovinare),
                  const SizedBox(height: 12),
                  if (c.isOver) _finale(accent),
                ],
              ),
            ),
          ),
          _comandi(context, accent, sub, possoIndizio, possoIndovinare,
              capitanoAttivo, attiva),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- badges ---

  Widget _badges(Color accent, String attiva, Map<String, dynamic> rimaste,
      Map<String, dynamic> totali, Map<String, dynamic> capitani) {
    Widget uno(String squadra) {
      final colore = _coloreDi(squadra);
      final attivaOra = squadra == attiva && !c.isOver;
      final resta = _n(rimaste[squadra]);
      final tot = _n(totali[squadra]);
      final cap = '${capitani[squadra] ?? ''}';
      return Expanded(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colore.withValues(alpha: attivaOra ? 0.34 : 0.16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: colore.withValues(alpha: attivaOra ? 0.95 : 0.4),
              width: attivaOra ? 1.8 : 1,
            ),
            boxShadow: attivaOra
                ? [BoxShadow(color: colore.withValues(alpha: 0.4), blurRadius: 14)]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.circle, size: 10, color: Colors.white70),
                  const SizedBox(width: 6),
                  Text(
                    'Squadra ${_etichettaSquadra(squadra)}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$resta / $tot parole',
                style: const TextStyle(
                    fontSize: 12, color: Colors.white70, height: 1.2),
              ),
              const SizedBox(height: 2),
              Text(
                cap.isEmpty || cap == 'null'
                    ? 'Capitano: —'
                    : 'Capitano: ${c.isMe(cap) ? 'tu' : c.nameOf(cap)}',
                style: const TextStyle(fontSize: 11, color: Colors.white54),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          uno('blu'),
          const SizedBox(width: 10),
          uno('rosso'),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- banner ---

  Widget _banner(
    Color accent,
    String sub,
    String attiva,
    bool mioTurno,
    bool possoIndizio,
    bool possoIndovinare,
    String capitanoAttivo, {
    Key? key,
  }) {
    String testo;
    var mia = false;
    if (c.isOver) {
      testo = 'Partita finita';
    } else if (sub == 'turno') {
      if (possoIndizio) {
        testo = 'Tocca a te: dai l\'indizio';
        mia = true;
      } else if (mioTurno) {
        testo = 'Il tuo capitano sta pensando a un indizio…';
      } else {
        testo = 'Turno della squadra ${_etichettaSquadra(attiva)} · '
            'indizio di ${capitanoAttivo.isEmpty ? '—' : c.nameOf(capitanoAttivo)}';
      }
    } else if (sub == 'indovinare') {
      if (possoIndovinare) {
        testo = 'Tocca a te: indovina una parola';
        mia = true;
      } else {
        testo = 'Sta indovinando la squadra ${_etichettaSquadra(attiva)}…';
      }
    } else {
      testo = sub;
    }
    return TurnBanner(key: key, text: testo, accent: accent, mine: mia);
  }

  // --------------------------------------------------------------- indizio ---

  Widget _rigaIndizio(Color accent, Map<String, dynamic> indizio) {
    final parola = '${indizio['parola'] ?? ''}';
    if (parola.isEmpty) {
      return GlassCard(
        accent: accent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: const Row(
          children: [
            Icon(Icons.lightbulb_outline, size: 18, color: Colors.white38),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Nessun indizio: il capitano sta scegliendo la parola.',
                style: TextStyle(fontSize: 12, color: Colors.white54),
              ),
            ),
          ],
        ),
      );
    }
    final numero = _n(indizio['numero']);
    return GlassCard(
      accent: accent,
      highlight: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.lightbulb, size: 20, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                'Indizio: «$parola» · $numero',
                key: ValueKey('indizio-$parola-$numero'),
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, height: 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ tentativi ---

  Widget _tentativi(Color accent, bool possoIndovinare, int rimasti,
      int totali, String sub) {
    if (sub != 'indovinare' || totali <= 0) return const SizedBox(height: 2);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          possoIndovinare ? 'Tentativi rimasti' : 'Tentativi in corso',
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(width: 8),
        for (var i = 0; i < totali; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < rimasti
                    ? accent
                    : Colors.white.withValues(alpha: 0.14),
                border: Border.all(
                  color: accent.withValues(alpha: i < rimasti ? 0.9 : 0.3),
                ),
              ),
            ),
          ),
        const SizedBox(width: 8),
        Text(
          '$rimasti',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w800, color: accent),
        ),
      ],
    );
  }

  // --------------------------------------------------------------- griglia ---

  Widget _griglia(
    Color accent,
    List<Map<String, dynamic>> griglia,
    List<String> chiave,
    bool capitano,
    bool possoIndovinare,
  ) {
    if (griglia.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Text('La griglia non è ancora pronta',
            style: TextStyle(color: Colors.white54)),
      );
    }
    final soChiave = capitano && chiave.length == griglia.length;
    return GridView.count(
      crossAxisCount: 5,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      childAspectRatio: 0.98,
      children: [
        for (var i = 0; i < griglia.length; i++)
          _Carta(
            key: ValueKey('carta-$i-${griglia[i]['scoperta'] == true}'),
            parola: '${griglia[i]['parola']}',
            indice: i,
            scoperta: griglia[i]['scoperta'] == true,
            colore: griglia[i]['scoperta'] == true
                ? '${griglia[i]['colore']}'
                : (soChiave ? chiave[i] : null),
            tinta: !(griglia[i]['scoperta'] == true),
            toccabile: possoIndovinare && griglia[i]['scoperta'] != true,
            accent: accent,
            onTap: () => c.onIntent('scegli', {'indice': i}),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- finale ---

  Widget _finale(Color accent) {
    final res = _mappa(c.pub['result']);
    final vincitore = '${res['vincitore'] ?? ''}';
    final motivo = '${res['motivo'] ?? ''}';
    final coloreVincitore = _coloreDi(vincitore);
    return GlassCard(
      accent: coloreVincitore,
      highlight: true,
      child: Column(
        children: [
          WinBurst(color: coloreVincitore, size: 78),
          const SizedBox(height: 6),
          Text(
            vincitore.isEmpty
                ? 'Partita finita'
                : 'Vince la squadra ${_etichettaSquadra(vincitore)}!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          if (motivo.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              motivo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            'La chiave è svelata: tutte le carte mostrano il loro colore.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Colors.white38),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- comandi ---

  Widget _comandi(BuildContext context, Color accent, String sub,
      bool possoIndizio, bool possoIndovinare, String capitanoAttivo,
      String attiva) {
    final children = <Widget>[];

    if (c.isOver) {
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
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
        child: Column(children: children),
      );
    }

    if (possoIndizio) {
      children.add(_ClueComposer(c: c, accent: accent));
    } else if (sub == 'turno') {
      children.add(Text(
        'Aspetto l\'indizio di '
        '${capitanoAttivo.isEmpty ? 'un capitano' : c.nameOf(capitanoAttivo)}'
        ' (squadra ${_etichettaSquadra(attiva)})…',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
    }

    if (possoIndovinare) {
      children.add(const Text(
        'Tocca una parola coperta per indovinare',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Colors.white60),
      ));
      children.add(const SizedBox(height: 8));
      children.add(PartyButton(
        label: 'Basta, passiamo la mano',
        icon: Icons.pan_tool_alt_outlined,
        tone: PartyButtonTone.ghost,
        accent: accent,
        onPressed: () => c.onIntent('ferma'),
      ));
    } else if (sub == 'indovinare') {
      children.add(Text(
        'La squadra ${_etichettaSquadra(attiva)} sta indovinando…',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
    }

    if (children.isEmpty) return const SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(children: children),
    );
  }
}

/// Una carta della griglia: coperta, oppure scoperta con il suo colore.
class _Carta extends StatelessWidget {
  const _Carta({
    super.key,
    required this.parola,
    required this.indice,
    required this.scoperta,
    required this.colore,
    required this.tinta,
    required this.toccabile,
    required this.accent,
    required this.onTap,
  });

  final String parola;
  final int indice;
  final bool scoperta;

  /// Colore della carta: pubblico se scoperta, dalla chiave se sei capitano.
  final String? colore;

  /// True per le carte coperte: il colore, se c'è, è solo una tinta leggera.
  final bool tinta;
  final bool toccabile;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colore == null ? null : _coloreDi(colore);
    final pieno = c != null && !tinta;
    final tintaC = c != null && tinta;

    final sfondo = pieno
        ? c.withValues(alpha: 0.92)
        : (tintaC
            ? c.withValues(alpha: 0.26)
            : Colors.white.withValues(alpha: toccabile ? 0.13 : 0.07));
    final bordo = toccabile
        ? accent
        : (pieno
            ? Colors.white.withValues(alpha: 0.55)
            : (tintaC ? c.withValues(alpha: 0.75) : Colors.white24));

    final Widget contenuto = AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      decoration: BoxDecoration(
        color: sfondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: bordo, width: toccabile ? 2.0 : 1.2),
        boxShadow: toccabile
            ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12)]
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                parola,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: scoperta ? FontWeight.w900 : FontWeight.w700,
                  color: pieno
                      ? Colors.white
                      : Colors.white.withValues(alpha: toccabile ? 1 : 0.86),
                ),
              ),
            ),
          ),
          if (scoperta && colore == 'assassino')
            const Positioned(
              top: 2,
              right: 3,
              child: Icon(Icons.dangerous, size: 14, color: Colors.redAccent),
            ),
          if (scoperta)
            Positioned(
              bottom: 2,
              child: Icon(
                colore == 'assassino'
                    ? Icons.close
                    : (colore == 'neutro'
                        ? Icons.remove_circle_outline
                        : Icons.check_circle),
                size: 11,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
        ],
      ),
    );

    final widget = scoperta
        ? FlipIn(key: ValueKey('flip-$indice'), child: contenuto)
        : contenuto;

    return GestureDetector(
      onTap: toccabile ? onTap : null,
      child: widget,
    );
  }
}

/// Il riquadro con cui il capitano scrive parola e numero dell'indizio.
class _ClueComposer extends StatefulWidget {
  const _ClueComposer({required this.c, required this.accent});

  final GameCtx c;
  final Color accent;

  @override
  State<_ClueComposer> createState() => _ClueComposerState();
}

class _ClueComposerState extends State<_ClueComposer> {
  final TextEditingController _controller = TextEditingController();
  int _numero = 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _invia() {
    final parola = _controller.text.trim();
    if (parola.isEmpty) return;
    widget.c.onIntent('indizio', {'parola': parola, 'numero': _numero});
    _controller.clear();
    setState(() => _numero = 1);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    return GlassCard(
      accent: accent,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Il tuo indizio: una parola e quante carte vale',
            style: TextStyle(fontSize: 12, color: Colors.white60),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            textCapitalization: TextCapitalization.none,
            maxLength: 24,
            style: const TextStyle(fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Una sola parola…',
              isDense: true,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: accent.withValues(alpha: 0.5)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: accent.withValues(alpha: 0.35)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: accent, width: 1.6),
              ),
            ),
            onSubmitted: (_) => _invia(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (var n = 1; n <= 5; n++)
                _numeroChip(n, accent),
            ],
          ),
          const SizedBox(height: 10),
          PartyButton(
            label: 'Dai l\'indizio',
            icon: Icons.campaign,
            accent: accent,
            onPressed: _invia,
          ),
        ],
      ),
    );
  }

  Widget _numeroChip(int n, Color accent) {
    final scelto = _numero == n;
    return Material(
      color: scelto ? accent : Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _numero = n),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            '$n',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
        ),
      ),
    );
  }
}
