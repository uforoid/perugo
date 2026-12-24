import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Nomi italiani dei ruoli (gli stessi del pacchetto delle regole).
const Map<String, String> _nomiRuolo = {
  'merlino': 'Merlino',
  'percival': 'Percival',
  'fedele': 'Fedele di Artù',
  'assassino': 'Assassino',
  'morgana': 'Morgana',
  'mordred': 'Mordred',
  'oberon': 'Oberon',
};

/// Cosa può fare ogni ruolo, in una riga.
const Map<String, String> _poteriRuolo = {
  'merlino': 'Vedi chi sono i Malvagi, ma non Mordred.',
  'percival': 'Vedi Merlino e Morgana, senza sapere chi è chi.',
  'fedele': 'Non vedi nessuno: la tua arma è il ragionamento.',
  'assassino': 'I tuoi complici ti conoscono. Alla fine hai un ultimo colpo.',
  'morgana': 'Appari a Percival come Merlino.',
  'mordred': 'Merlino non ti vede: per lui sei invisibile.',
  'oberon': 'Non conosci nessuno e nessuno conosce te.',
};

const Set<String> _malvagi = {'assassino', 'morgana', 'mordred', 'oberon'};

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

List<Map<String, dynamic>> _mappe(dynamic v) => ((v as List?) ?? const [])
    .map((e) => (e as Map).cast<String, dynamic>())
    .toList(growable: false);

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

/// The Resistance: Avalon — il tavolo, la tua scheda ruolo e le azioni.
class AvalonView extends StatelessWidget {
  const AvalonView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final pub = c.pub;
    final me = c.me;

    final ruolo = '${me['ruolo'] ?? ''}';
    final capo = pub['capo'] as String?;
    final dimensione = _n(pub['dimensione']);
    final missione = _n(pub['missione']);
    final rifiuti = _n(pub['rifiuti']);
    final squadra = _lista(pub['squadra']);
    final voti = ((pub['voti'] as Map?) ?? const {}).cast<String, dynamic>();
    final risultati = _mappe(pub['risultati']);
    final taglie = ((pub['taglie'] as List?) ?? const [])
        .map(_n)
        .toList(growable: false);
    final vedi = _lista(me['vedi']).toSet();
    final candidati = _lista(me['candidati']).toSet();
    final complici = _lista(me['complici']).toSet();
    final hoVotato = voti.containsKey(c.myId);
    final inSquadra = squadra.contains(c.myId);

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, missione, rifiuti, ruolo),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: _banner(
                accent,
                sub,
                capo,
                dimensione,
                hoVotato,
                inSquadra,
                key: ValueKey('banner-$sub-${capo ?? 'x'}'),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  _schedaRuolo(accent, ruolo, vedi, candidati, complici),
                  const SizedBox(height: 12),
                  _markers(accent, taglie, risultati, missione, sub),
                  const SizedBox(height: 12),
                  _tavolo(accent, sub, capo, squadra, voti, vedi, candidati),
                  const SizedBox(height: 12),
                  if (c.isOver) _rivelazione(accent),
                  if (!c.isOver) _registro(accent),
                ],
              ),
            ),
          ),
          _azioni(context, accent, sub, ruolo, capo, dimensione, squadra,
              voti, hoVotato, inSquadra, missione),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ bar ---

  Widget _topBar(Color accent, int missione, int rifiuti, String ruolo) {
    final toWin = _n(c.pub['missioniPerVincere']);
    final maxRifiuti = _n(c.pub['rifiutiPerPerdere']);
    final totale = _n(c.pub['missioniTotali']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('Missione $missione di $totale', accent),
            const SizedBox(width: 8),
            _chip('Si vince a $toWin', Colors.white24),
            const SizedBox(width: 8),
            _chip('Rifiuti $rifiuti/$maxRifiuti',
                rifiuti >= maxRifiuti - 1 ? Colors.orangeAccent : Colors.white24),
            const SizedBox(width: 8),
            _chip(
              'Ruolo: ${_nomiRuolo[ruolo] ?? ruolo}',
              _malvagi.contains(ruolo) ? Colors.redAccent : accent,
            ),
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
    Color accent,
    String sub,
    String? capo,
    int dimensione,
    bool hoVotato,
    bool inSquadra, {
    Key? key,
  }) {
    String text;
    var mine = false;
    final capoIsMe = capo == c.myId;
    switch (sub) {
      case 'proposta':
        text = capoIsMe
            ? 'Tocca a te: scegli $dimensione giocatori'
            : '${c.nameOf(capo)} sceglie la squadra ($dimensione)';
        mine = capoIsMe;
        break;
      case 'voto':
        text = hoVotato
            ? 'Aspetto gli altri voti…'
            : 'Tocca a te: approvi la squadra?';
        mine = !hoVotato;
        break;
      case 'missione':
        text = inSquadra
            ? 'Sei in missione: riuscita o fallita?'
            : 'La squadra è al lavoro…';
        mine = inSquadra;
        break;
      case 'assassino':
        final sonoAssassino = '${c.me['ruolo']}' == 'assassino';
        text = sonoAssassino
            ? 'Tocca a te: chi è Merlino?'
            : 'I Buoni hanno vinto le missioni: l\'Assassino sta scegliendo…';
        mine = sonoAssassino;
        break;
      case 'over':
        text = 'Partita finita';
        break;
      default:
        text = sub;
    }
    return TurnBanner(key: key, text: text, accent: accent, mine: mine);
  }

  // --------------------------------------------------------------- ruolo ---

  Widget _schedaRuolo(Color accent, String ruolo, Set<String> vedi,
      Set<String> candidati, Set<String> complici) {
    final buono = !_malvagi.contains(ruolo);
    final colore = buono ? accent : Colors.redAccent;
    final nome = _nomiRuolo[ruolo] ?? (ruolo.isEmpty ? '—' : ruolo);

    String? conoscenza;
    if (ruolo == 'merlino') {
      conoscenza = vedi.isEmpty
          ? 'Non vedi nessun Malvagio in giro.'
          : 'Vedi come Malvagi: ${vedi.map(c.nameOf).join(', ')}';
    } else if (ruolo == 'percival') {
      conoscenza = candidati.isEmpty
          ? 'Non vedi nessuno dei due candidati.'
          : 'Uno di loro due è Merlino: '
              '${candidati.map(c.nameOf).join(' e ')}';
    } else if (ruolo == 'oberon') {
      conoscenza = 'Non conosci nessuno: giochi da solo.';
    } else if (_malvagi.contains(ruolo)) {
      conoscenza = complici.isEmpty
          ? 'Non vedi i tuoi complici.'
          : 'I tuoi complici: ${complici.map(c.nameOf).join(', ')}';
    } else {
      conoscenza = 'Non sai nulla di nessuno.';
    }

    return FlipIn(
      key: ValueKey('ruolo-$ruolo'),
      child: GlassCard(
        accent: colore,
        highlight: true,
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colore.withValues(alpha: 0.22),
                border: Border.all(color: colore.withValues(alpha: 0.8)),
              ),
              child: Icon(buono ? Icons.shield_moon : Icons.bolt,
                  color: colore, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$nome · ${buono ? 'Buono' : 'Malvagio'}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(_poteriRuolo[ruolo] ?? '',
                      style: const TextStyle(
                          fontSize: 12, color: Colors.white70, height: 1.25)),
                  const SizedBox(height: 6),
                  Text(conoscenza,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colore == accent
                              ? Colors.white
                              : Colors.redAccent.shade100)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ missioni ---

  Widget _markers(
      Color accent,
      List<int> taglie,
      List<Map<String, dynamic>> risultati,
      int missione,
      String sub) {
    final totale = taglie.isEmpty ? 5 : taglie.length;
    return Row(
      children: [
        for (var i = 0; i < totale; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == totale - 1 ? 0 : 6),
              child: _marker(accent, i, taglie.isEmpty ? 0 : taglie[i],
                  risultati, missione, sub),
            ),
          ),
      ],
    );
  }

  Widget _marker(Color accent, int i, int taglia,
      List<Map<String, dynamic>> risultati, int missione, String sub) {
    final esito = i < risultati.length ? '${risultati[i]['esito']}' : null;
    final inCorso = esito == null && i == missione - 1 && sub != 'over';
    final fallita = esito == 'fallita';
    final riuscita = esito == 'riuscita';
    final colore = fallita
        ? Colors.redAccent
        : (riuscita ? accent : (inCorso ? Colors.orangeAccent : Colors.white24));

    final Widget icona = Icon(
      fallita
          ? Icons.close_rounded
          : (riuscita ? Icons.check_rounded : Icons.remove),
      size: 16,
      color: fallita || riuscita ? colore : Colors.white38,
    );

    return FlipIn(
      key: ValueKey('marker-$i-${esito ?? 'attesa'}'),
      delay: Duration(milliseconds: 50 * i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: colore.withValues(alpha: inCorso ? 0.22 : 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: colore.withValues(alpha: inCorso ? 0.95 : 0.5),
            width: inCorso ? 2 : 1.2,
          ),
          boxShadow: inCorso
              ? [BoxShadow(color: colore.withValues(alpha: 0.35), blurRadius: 12)]
              : null,
        ),
        child: Column(
          children: [
            Text('M${i + 1}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 12)),
            const SizedBox(height: 2),
            icona,
            Text('$taglia',
                style: const TextStyle(fontSize: 10, color: Colors.white60)),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- tavolo ---

  Widget _tavolo(Color accent, String sub, String? capo, List<String> squadra,
      Map<String, dynamic> voti, Set<String> vedi, Set<String> candidati) {
    final tuttiHannoVotato = voti.length >= c.seats.length && voti.isNotEmpty;
    return GlassCard(
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Il tavolo',
              style: TextStyle(
                  fontSize: 12,
                  color: Colors.white60,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in c.seats)
                _posto(
                  accent,
                  s,
                  sub: sub,
                  capo: capo,
                  inSquadra: squadra.contains('${s['id']}'),
                  voto: voti['${s['id']}'],
                  mostrato: tuttiHannoVotato || sub == 'proposta',
                  vedi: vedi.contains('${s['id']}'),
                  candidato: candidati.contains('${s['id']}'),
                ),
            ],
          ),
          if (sub == 'voto') ...[
            const SizedBox(height: 10),
            Text(
              'Voti pubblici: ${voti.length}/${c.seats.length}',
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
          ],
        ],
      ),
    );
  }

  Widget _posto(
    Color accent,
    Map<String, dynamic> s, {
    required String sub,
    required String? capo,
    required bool inSquadra,
    required dynamic voto,
    required bool mostrato,
    required bool vedi,
    required bool candidato,
  }) {
    final id = '${s['id']}';
    final io = c.isMe(id);
    final leader = id == capo && sub != 'over';
    return SeatPill(
      name: c.nameOf(id),
      accent: accent,
      highlight: leader || (inSquadra && sub == 'missione'),
      dim: s['out'] == true,
      leading: leader
          ? const Icon(Icons.flag_rounded, size: 14, color: Colors.white)
          : (vedi
              ? const Icon(Icons.bolt, size: 14, color: Colors.redAccent)
              : (candidato
                  ? const Icon(Icons.help_outline,
                      size: 14, color: Colors.orangeAccent)
                  : null)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (io)
            const Text('tu',
                style: TextStyle(fontSize: 10, color: Colors.white70)),
          if (inSquadra && sub != 'proposta') ...[
            const SizedBox(width: 4),
            Icon(Icons.shield, size: 12, color: accent),
          ],
          if (voto != null && mostrato && sub == 'voto') ...[
            const SizedBox(width: 4),
            Icon(
              voto == true ? Icons.thumb_up : Icons.thumb_down,
              size: 12,
              color: voto == true ? accent : Colors.redAccent,
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------- registro ---

  Widget _registro(Color accent) {
    final log = _lista(c.pub['log']);
    if (log.isEmpty) return const SizedBox.shrink();
    return GlassCard(
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < log.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                log[i],
                style: TextStyle(
                  fontSize: 12,
                  height: 1.25,
                  color: Colors.white
                      .withValues(alpha: i == log.length - 1 ? 0.9 : 0.55),
                  fontWeight: i == log.length - 1
                      ? FontWeight.w700
                      : FontWeight.w400,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- rivelazione ---

  Widget _rivelazione(Color accent) {
    final res = (c.pub['result'] as Map?)?.cast<String, dynamic>();
    if (res == null) return const SizedBox.shrink();
    final ruoli = _mappe(res['ruoli']);
    final buoni = '${res['vincitore']}' == 'buoni';
    final colore = buoni ? accent : Colors.redAccent;
    return Column(
      children: [
        GlassCard(
          accent: colore,
          highlight: true,
          child: Column(
            children: [
              Icon(buoni ? Icons.verified : Icons.local_fire_department,
                  size: 34, color: colore),
              const SizedBox(height: 6),
              Text(buoni ? 'Vincono i Buoni!' : 'Vincono i Malvagi!',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${res['motivo'] ?? ''}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          accent: accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tutti i ruoli',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.white60,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (var i = 0; i < ruoli.length; i++)
                FlipIn(
                  key: ValueKey('rivela-${ruoli[i]['seat']}'),
                  delay: Duration(milliseconds: 60 * i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(
                          _malvagi.contains('${ruoli[i]['ruolo']}')
                              ? Icons.bolt
                              : Icons.shield_moon,
                          size: 14,
                          color: _malvagi.contains('${ruoli[i]['ruolo']}')
                              ? Colors.redAccent
                              : accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${ruoli[i]['nome']}',
                              style: TextStyle(
                                fontWeight: c.isMe('${ruoli[i]['seat']}')
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                              )),
                        ),
                        Text(
                          _nomiRuolo['${ruoli[i]['ruolo']}'] ??
                              '${ruoli[i]['ruolo']}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _malvagi.contains('${ruoli[i]['ruolo']}')
                                ? Colors.redAccent
                                : accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------- azioni ---

  Widget _azioni(
    BuildContext context,
    Color accent,
    String sub,
    String ruolo,
    String? capo,
    int dimensione,
    List<String> squadra,
    Map<String, dynamic> voti,
    bool hoVotato,
    bool inSquadra,
    int missione,
  ) {
    final children = <Widget>[];

    if (sub == 'proposta' && capo == c.myId) {
      children.add(Text(
        'Scegli $dimensione giocatori per la missione $missione',
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      children.add(const SizedBox(height: 8));
      children.add(_Picker(
        key: ValueKey('pick-$missione-$dimensione'),
        seats: c.seats,
        max: dimensione,
        accent: accent,
        confirmLabel: 'Proponi la squadra',
        nameOf: c.nameOf,
        isMe: c.isMe,
        onConfirm: (ids) => c.onIntent('proposta', {'squadra': ids}),
      ));
    }

    if (sub == 'voto' && !hoVotato) {
      children.add(Row(
        children: [
          Expanded(
            child: PartyButton(
              label: 'Sì',
              icon: Icons.thumb_up,
              accent: accent,
              onPressed: () => c.onIntent('voto', {'si': true}),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PartyButton(
              label: 'No',
              icon: Icons.thumb_down,
              tone: PartyButtonTone.ghost,
              accent: accent,
              onPressed: () => c.onIntent('voto', {'si': false}),
            ),
          ),
        ],
      ));
    }

    if (sub == 'missione' && inSquadra) {
      children.add(_MissioneBottoni(
        key: ValueKey('missione-$missione-${squadra.join()}-$ruolo'),
        accent: accent,
        malvagio: _malvagi.contains(ruolo),
        onScegli: (fallisci) =>
            c.onIntent('missione', {'fallisci': fallisci}),
      ));
    }

    if (sub == 'assassino' && ruolo == 'assassino') {
      children.add(const Text(
        'Indica chi è Merlino: se lo trovi vincono i Malvagi',
        style: TextStyle(fontSize: 12, color: Colors.white60),
      ));
      children.add(const SizedBox(height: 8));
      children.add(_Picker(
        key: const ValueKey('pick-assassino'),
        seats: c.seats,
        max: 1,
        accent: Colors.redAccent,
        confirmLabel: 'Colpisci',
        nameOf: c.nameOf,
        isMe: c.isMe,
        onConfirm: (ids) =>
            c.onIntent('assassina', {'bersaglio': ids.first}),
      ));
    }

    if (sub == 'over') {
      final res = (c.pub['result'] as Map?)?.cast<String, dynamic>();
      final buoni = '${res?['vincitore']}' == 'buoni';
      children.add(WinBurst(
          color: buoni ? accent : Colors.redAccent, size: 78));
      children.add(const SizedBox(height: 4));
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
    }

    if (children.isEmpty) {
      final attesa = switch (sub) {
        'proposta' => 'Aspetto la squadra di ${c.nameOf(c.pub['capo'])}…',
        'voto' => 'Aspetto gli altri voti…',
        'missione' => 'La squadra sta scegliendo…',
        'assassino' => 'L\'Assassino sta scegliendo…',
        _ => 'Aspetto gli altri giocatori…',
      };
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Text(attesa,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.white54)),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(children: children),
    );
  }
}

/// Scelta di [max] giocatori fra i seat: si tocca per selezionare.
class _Picker extends StatefulWidget {
  const _Picker({
    super.key,
    required this.seats,
    required this.max,
    required this.accent,
    required this.confirmLabel,
    required this.onConfirm,
    required this.nameOf,
    required this.isMe,
  });

  final List<Map<String, dynamic>> seats;
  final int max;
  final Color accent;
  final String confirmLabel;
  final void Function(List<String> ids) onConfirm;
  final String Function(String? id) nameOf;
  final bool Function(String? id) isMe;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final List<String> sel = [];

  void _tap(String id) {
    setState(() {
      if (sel.contains(id)) {
        sel.remove(id);
        return;
      }
      if (sel.length >= widget.max) sel.removeAt(0);
      sel.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pieno = sel.length == widget.max;
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in widget.seats)
              _chip(('${s['id']}'), s['out'] == true),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          pieno
              ? 'Squadra pronta: ${sel.map(widget.nameOf).join(', ')}'
              : 'Selezionati ${sel.length}/${widget.max}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: pieno ? widget.accent : Colors.white60,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        PartyButton(
          label: widget.confirmLabel,
          icon: Icons.check_circle_outline,
          accent: widget.accent,
          onPressed: pieno ? () => widget.onConfirm(sel.toList()) : null,
        ),
      ],
    );
  }

  Widget _chip(String id, bool out) {
    final scelto = sel.contains(id);
    final a = widget.accent;
    return GestureDetector(
      onTap: out ? null : () => _tap(id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: scelto
              ? a.withValues(alpha: 0.32)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: scelto ? a : Colors.white.withValues(alpha: 0.14),
            width: scelto ? 1.8 : 1,
          ),
          boxShadow: scelto
              ? [BoxShadow(color: a.withValues(alpha: 0.4), blurRadius: 12)]
              : null,
        ),
        child: Opacity(
          opacity: out ? 0.4 : 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (scelto) ...[
                const Icon(Icons.check, size: 13, color: Colors.white),
                const SizedBox(width: 4),
              ],
              Text(
                widget.isMe(id) ? '${widget.nameOf(id)} (tu)' : widget.nameOf(id),
                style: TextStyle(
                  fontWeight: scelto ? FontWeight.w800 : FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// I due pulsanti della missione: un buono può solo farla riuscire.
class _MissioneBottoni extends StatefulWidget {
  const _MissioneBottoni({
    super.key,
    required this.accent,
    required this.malvagio,
    required this.onScegli,
  });

  final Color accent;
  final bool malvagio;
  final void Function(bool fallisci) onScegli;

  @override
  State<_MissioneBottoni> createState() => _MissioneBottoniState();
}

class _MissioneBottoniState extends State<_MissioneBottoni> {
  bool inviato = false;

  void _invia(bool fallisci) {
    if (inviato) return;
    setState(() => inviato = true);
    widget.onScegli(fallisci);
  }

  @override
  Widget build(BuildContext context) {
    if (inviato) {
      return const Text('Scelta inviata: aspetto gli altri…',
          style: TextStyle(fontSize: 12, color: Colors.white60));
    }
    return Column(
      children: [
        const Text('La tua scelta è segreta',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 8),
        PartyButton(
          label: 'Missione riuscita',
          icon: Icons.verified_outlined,
          accent: widget.accent,
          onPressed: () => _invia(false),
        ),
        if (widget.malvagio) ...[
          const SizedBox(height: 8),
          PartyButton(
            label: 'Falla fallire',
            icon: Icons.dangerous_outlined,
            tone: PartyButtonTone.ghost,
            accent: Colors.redAccent,
            onPressed: () => _invia(true),
          ),
        ],
      ],
    );
  }
}
