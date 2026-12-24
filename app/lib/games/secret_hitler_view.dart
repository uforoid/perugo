import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Nomi italiani dei ruoli (gli stessi del pacchetto delle regole).
const Map<String, String> _nomiRuolo = {
  'liberale': 'Liberale',
  'fascista': 'Fascista',
  'hitler': 'Hitler',
};

/// Cosa sa un ruolo, in una riga.
const Map<String, String> _descrizioniRuolo = {
  'liberale': 'Non sai nulla di nessuno: la tua arma è il ragionamento.',
  'fascista': 'Vedi gli altri Fascisti e sai chi è Hitler.',
  'hitler':
      'Con 5 o 6 giocatori conosci i Fascisti; da 7 in su non conosci nessuno.',
};

/// Nomi italiani dei poteri presidenziali.
const Map<String, String> _nomiPotere = {
  'indaga': 'Indagine',
  'esecuzione': 'Esecuzione',
  'sbircia': 'Sbirciata',
};

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

List<Map<String, dynamic>> _mappe(dynamic v) => ((v as List?) ?? const [])
    .map((e) => (e as Map).cast<String, dynamic>())
    .toList(growable: false);

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

/// Secret Hitler — la plancia delle politiche, la tua scheda ruolo e le azioni.
class SecretHitlerView extends StatelessWidget {
  const SecretHitlerView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final pub = c.pub;
    final me = c.me;

    final ruolo = '${me['ruolo'] ?? ''}';
    final conosci = _lista(me['conosci']).toSet();
    final indagini =
        ((me['indagini'] as Map?) ?? const {}).cast<String, dynamic>();
    final mano = _lista(me['mano']);
    final presidente = pub['presidente'] as String?;
    final cancelliere = pub['cancelliere'] as String?;
    final liberali = _n(pub['liberali']);
    final fascisti = _n(pub['fascisti']);
    final liberaliPer = _n(pub['liberaliPerVincere']);
    final fascistiPer = _n(pub['fascistiPerVincere']);
    final mazzo = _n(pub['mazzo']);
    final scarti = _n(pub['scarti']);
    final fallite = _n(pub['elezioniFallite']);
    final perCaos = _n(pub['elezioniPerCaos']);
    final voti = ((pub['voti'] as Map?) ?? const {}).cast<String, dynamic>();
    final candidati = _lista(pub['candidati']);
    final potere = '${pub['potere'] ?? ''}';
    final indagato = pub['indagato'] as String?;

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, liberali, liberaliPer, fascisti, fascistiPer, mazzo,
              scarti, ruolo),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: _banner(
                accent,
                sub,
                presidente,
                cancelliere,
                fallite,
                perCaos,
                voti,
                candidati.length,
                potere,
                key: ValueKey('banner-$sub-${presidente ?? 'x'}-$potere'),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  _schedaRuolo(accent, ruolo, conosci, indagini),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    child: Column(
                      key: ValueKey('plancia-$liberali-$fascisti'),
                      children: [
                        _traccia(
                          accent: accent,
                          titolo: 'Politiche liberali',
                          colore: PartyStyle.light(accent),
                          piene: liberali,
                          totale: liberaliPer,
                          icona: Icons.shield_moon,
                        ),
                        const SizedBox(height: 10),
                        _traccia(
                          accent: accent,
                          titolo: 'Politiche fasciste',
                          colore: Colors.redAccent,
                          piene: fascisti,
                          totale: fascistiPer,
                          icona: Icons.bolt,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _tavolo(accent, sub, presidente, cancelliere, voti, conosci,
                      indagato),
                  const SizedBox(height: 12),
                  if (c.isOver) _rivelazione(accent) else _registro(accent),
                ],
              ),
            ),
          ),
          _azioni(context, accent, sub, presidente, cancelliere, mano,
              candidati, potere, voti),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ bar ---

  Widget _topBar(Color accent, int liberali, int liberaliPer, int fascisti,
      int fascistiPer, int mazzo, int scarti, String ruolo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('Liberali $liberali/$liberaliPer', PartyStyle.light(accent)),
            const SizedBox(width: 8),
            _chip('Fascisti $fascisti/$fascistiPer', Colors.redAccent),
            const SizedBox(width: 8),
            _chip('Mazzo $mazzo', Colors.white24),
            const SizedBox(width: 8),
            _chip('Scarti $scarti', Colors.white24),
            const SizedBox(width: 8),
            _chip(
              'Ruolo: ${_nomiRuolo[ruolo] ?? ruolo}',
              ruolo == 'liberale'
                  ? PartyStyle.light(accent)
                  : Colors.redAccent,
            ),
            const SizedBox(width: 8),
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
    String? presidente,
    String? cancelliere,
    int fallite,
    int perCaos,
    Map<String, dynamic> voti,
    int quantiCandidati,
    String potere, {
    Key? key,
  }) {
    final presIsMe = presidente == c.myId;
    final cancIsMe = cancelliere == c.myId;
    final hoVotato = voti.containsKey(c.myId);

    final String text = switch (sub) {
      'elezione' => presIsMe
          ? 'Tocca a te: scegli il Cancelliere'
          : '${c.nameOf(presidente)} sceglie il Cancelliere',
      'voto' => hoVotato
          ? 'Aspetto gli altri voti…'
          : 'Tocca a te: approvi ${c.nameOf(cancelliere)}?',
      'legislativa' => presIsMe
          ? 'Tocca a te: scarta una politica'
          : '${c.nameOf(presidente)} guarda tre politiche…',
      'legislativa2' => cancIsMe
          ? 'Tocca a te: promulga una politica'
          : '${c.nameOf(cancelliere)} sceglie la politica…',
      'potere' => presIsMe
          ? 'Tocca a te: ${_nomiPotere[potere] ?? potere}'
          : '${c.nameOf(presidente)} usa il potere: '
              '${_nomiPotere[potere] ?? potere}',
      'over' => 'Partita finita',
      _ => sub,
    };

    final mine = (sub == 'elezione' && presIsMe) ||
        (sub == 'voto' && !hoVotato) ||
        (sub == 'legislativa' && presIsMe) ||
        (sub == 'legislativa2' && cancIsMe) ||
        (sub == 'potere' && presIsMe);

    return Column(
      children: [
        TurnBanner(key: key, text: text, accent: accent, mine: mine),
        if (sub == 'elezione' || sub == 'voto') ...[
          const SizedBox(height: 6),
          Text(
            sub == 'voto'
                ? 'Voti pubblici: ${voti.length}/${c.seats.length} · '
                    'elezioni fallite $fallite/$perCaos'
                : 'Candidati possibili: $quantiCandidati · '
                    'elezioni fallite $fallite/$perCaos',
            style: const TextStyle(fontSize: 11, color: Colors.white54),
          ),
        ],
      ],
    );
  }

  // --------------------------------------------------------------- ruolo ---

  Widget _schedaRuolo(Color accent, String ruolo, Set<String> conosci,
      Map<String, dynamic> indagini) {
    final liberale = ruolo == 'liberale';
    final colore = liberale ? PartyStyle.light(accent) : Colors.redAccent;
    final nome = _nomiRuolo[ruolo] ?? (ruolo.isEmpty ? '—' : ruolo);
    final squadra = liberale
        ? 'Liberale'
        : (ruolo == 'hitler' ? 'Fascista · Hitler' : 'Fascista');

    String conoscenza;
    if (liberale) {
      conoscenza = 'Non conosci nessuno: ascolta, conta le politiche, vota.';
    } else if (conosci.isEmpty) {
      conoscenza = ruolo == 'hitler'
          ? 'Non conosci i Fascisti: lascia che siano loro a trovarti.'
          : 'Non hai altri Fascisti al tavolo con te.';
    } else {
      conoscenza = ruolo == 'hitler'
          ? 'I Fascisti sono: ${conosci.map(c.nameOf).join(', ')}'
          : 'Fascisti con te: ${conosci.map(c.nameOf).join(', ')}';
    }

    return FlipIn(
      key: ValueKey('ruolo-$ruolo'),
      child: GlassCard(
        accent: colore,
        highlight: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colore.withValues(alpha: 0.22),
                    border: Border.all(color: colore.withValues(alpha: 0.8)),
                  ),
                  child: Icon(liberale ? Icons.shield_moon : Icons.bolt,
                      color: colore, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$nome · $squadra',
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(_descrizioniRuolo[ruolo] ?? '',
                          style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                              height: 1.25)),
                      const SizedBox(height: 6),
                      Text(conoscenza,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: liberale
                                  ? Colors.white
                                  : Colors.redAccent.shade100)),
                    ],
                  ),
                ),
              ],
            ),
            if (indagini.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Le tue indagini',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.white60,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              for (final e in indagini.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Icon(
                        e.value == 'fascista'
                            ? Icons.bolt
                            : Icons.shield_moon,
                        size: 14,
                        color: e.value == 'fascista'
                            ? Colors.redAccent
                            : PartyStyle.light(accent),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(c.nameOf(e.key),
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                      Text(
                        e.value == 'fascista' ? 'Fascista' : 'Liberale',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: e.value == 'fascista'
                              ? Colors.redAccent
                              : PartyStyle.light(accent),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 2),
              const Text('Hitler, se lo hai indagato, risulta un Fascista.',
                  style: TextStyle(fontSize: 11, color: Colors.white54)),
            ],
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------- plancia ---

  Widget _traccia({
    required Color accent,
    required String titolo,
    required Color colore,
    required int piene,
    required int totale,
    required IconData icona,
  }) {
    final slot = totale <= 0 ? 6 : totale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$titolo $piene/$slot',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colore.withValues(alpha: 0.9))),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < slot; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == slot - 1 ? 0 : 5),
                  child: _slotPolitica(colore, i < piene, icona,
                      '$titolo-$i-${i < piene}'),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _slotPolitica(Color colore, bool piena, IconData icona, String chiave) {
    return FlipIn(
      key: ValueKey('slot-$chiave'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        height: 46,
        decoration: BoxDecoration(
          color: piena
              ? colore.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: piena
                ? colore.withValues(alpha: 0.95)
                : Colors.white.withValues(alpha: 0.14),
            width: piena ? 1.8 : 1,
          ),
          boxShadow: piena
              ? [BoxShadow(color: colore.withValues(alpha: 0.35), blurRadius: 10)]
              : null,
        ),
        child: Icon(piena ? icona : Icons.remove,
            size: 16, color: piena ? colore : Colors.white24),
      ),
    );
  }

  // --------------------------------------------------------------- tavolo ---

  Widget _tavolo(Color accent, String sub, String? presidente,
      String? cancelliere, Map<String, dynamic> voti, Set<String> conosci,
      String? indagato) {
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
                  presidente: presidente,
                  cancelliere: cancelliere,
                  voto: voti['${s['id']}'],
                  conosciuto: conosci.contains('${s['id']}'),
                  indagato: indagato == s['id'],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _posto(
    Color accent,
    Map<String, dynamic> s, {
    required String sub,
    required String? presidente,
    required String? cancelliere,
    required dynamic voto,
    required bool conosciuto,
    required bool indagato,
  }) {
    final id = '${s['id']}';
    final io = c.isMe(id);
    final pres = id == presidente && sub != 'over';
    final canc = id == cancelliere && sub != 'over';
    final fuori = s['out'] == true;

    return SeatPill(
      name: c.nameOf(id),
      accent: accent,
      highlight: pres || canc,
      dim: fuori,
      leading: pres
          ? const Icon(Icons.account_balance, size: 14, color: Colors.white)
          : (canc
              ? const Icon(Icons.gavel, size: 14, color: Colors.white)
              : (conosciuto
                  ? const Icon(Icons.bolt, size: 14, color: Colors.redAccent)
                  : null)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (io)
            const Text('tu',
                style: TextStyle(fontSize: 10, color: Colors.white70)),
          if (indagato) ...[
            const SizedBox(width: 4),
            const Icon(Icons.search, size: 12, color: Colors.orangeAccent),
          ],
          if (voto != null) ...[
            const SizedBox(width: 4),
            Icon(
              voto == true ? Icons.thumb_up : Icons.thumb_down,
              size: 12,
              color: voto == true ? accent : Colors.redAccent,
            ),
          ],
          if (fuori) ...[
            const SizedBox(width: 4),
            const Icon(Icons.close, size: 12, color: Colors.white38),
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
    final liberali = '${res['vincitore']}' == 'liberali';
    final colore = liberali ? PartyStyle.light(accent) : Colors.redAccent;
    return Column(
      children: [
        GlassCard(
          accent: colore,
          highlight: true,
          child: Column(
            children: [
              Icon(liberali ? Icons.verified : Icons.local_fire_department,
                  size: 34, color: colore),
              const SizedBox(height: 6),
              Text(liberali ? 'Vincono i Liberali!' : 'Vincono i Fascisti!',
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
                          '${ruoli[i]['ruolo']}' == 'liberale'
                              ? Icons.shield_moon
                              : Icons.bolt,
                          size: 14,
                          color: '${ruoli[i]['ruolo']}' == 'liberale'
                              ? PartyStyle.light(accent)
                              : Colors.redAccent,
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
                            color: '${ruoli[i]['ruolo']}' == 'liberale'
                                ? PartyStyle.light(accent)
                                : Colors.redAccent,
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
    String? presidente,
    String? cancelliere,
    List<String> mano,
    List<String> candidati,
    String potere,
    Map<String, dynamic> voti,
  ) {
    final children = <Widget>[];
    final presIsMe = presidente == c.myId;
    final cancIsMe = cancelliere == c.myId;
    final hoVotato = voti.containsKey(c.myId);

    if (sub == 'elezione' && presIsMe) {
      children.add(const Text('Scegli chi affiancarti come Cancelliere',
          style: TextStyle(fontSize: 12, color: Colors.white60)));
      children.add(const SizedBox(height: 8));
      children.add(_Bersagli(
        key: ValueKey('candidati-$candidati-'),
        ids: candidati,
        accent: accent,
        nameOf: c.nameOf,
        isMe: c.isMe,
        onPick: (id) => c.onIntent('candidato', {'bersaglio': id}),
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

    if (sub == 'legislativa' && presIsMe && mano.isNotEmpty) {
      children.add(const Text('Le tue tre politiche: scartane una coperta',
          style: TextStyle(fontSize: 12, color: Colors.white60)));
      children.add(const SizedBox(height: 8));
      children.add(_manoPolitiche(
        accent,
        mano,
        'Scarta',
        (p) => c.onIntent('scarta', {'politica': p}),
      ));
    }

    if (sub == 'legislativa2' && cancIsMe && mano.isNotEmpty) {
      children.add(const Text('Le due politiche ricevute: promulgane una',
          style: TextStyle(fontSize: 12, color: Colors.white60)));
      children.add(const SizedBox(height: 8));
      children.add(_manoPolitiche(
        accent,
        mano,
        'Promulga',
        (p) => c.onIntent('promulga', {'politica': p}),
      ));
    }

    if (sub == 'potere' && presIsMe && potere == 'sbircia') {
      // Spying the top three policies of the deck: no target to pick, just
      // look at them (only the President sees them) and confirm.
      final carte = _lista(c.me['sbirciate']);
      final fasciste = carte.where((e) => e == 'fascista').length;
      final liberali = carte.where((e) => e == 'liberale').length;
      children.add(Text(
        'Sbirci le prossime tre leggi: $fasciste fasciste, $liberali liberali',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      children.add(const SizedBox(height: 8));
      children.add(Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final e in carte)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Container(
                width: 58,
                height: 78,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: e == 'fascista'
                      ? Colors.redAccent.withValues(alpha: 0.85)
                      : const Color(0xFFE8E2D0),
                  border: Border.all(color: Colors.white24),
                ),
                child: Icon(
                  e == 'fascista' ? Icons.gavel : Icons.balance,
                  color: e == 'fascista' ? Colors.white : Colors.black87,
                  size: 26,
                ),
              ),
            ),
        ],
      ));
      children.add(const SizedBox(height: 10));
      children.add(PartyButton(
        label: 'Ho visto, copri la pila',
        icon: Icons.visibility_off,
        accent: accent,
        onPressed: () => c.onIntent('sbircia'),
      ));
    }

    if (sub == 'potere' && presIsMe && potere != 'sbircia') {
      final vivi = c.seats
          .where((s) => s['out'] != true && s['id'] != c.myId)
          .map((s) => '${s['id']}')
          .toList(growable: false);
      children.add(Text(
        potere == 'indaga'
            ? 'Indaga un giocatore: saprai se è Fascista o Liberale'
            : 'Ordina un\'esecuzione: quel giocatore è fuori dalla partita',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      children.add(const SizedBox(height: 8));
      children.add(_Bersagli(
        key: ValueKey('potere-$potere-'),
        ids: vivi,
        accent: potere == 'indaga' ? accent : Colors.redAccent,
        nameOf: c.nameOf,
        isMe: c.isMe,
        onPick: (id) => c.onIntent(potere, {'bersaglio': id}),
      ));
    }

    if (sub == 'over') {
      final res = (c.pub['result'] as Map?)?.cast<String, dynamic>();
      final liberali = '${res?['vincitore']}' == 'liberali';
      children.add(WinBurst(
          color: liberali ? PartyStyle.light(accent) : Colors.redAccent,
          size: 78));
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
        'elezione' => 'Aspetto la scelta di ${c.nameOf(c.pub['presidente'])}…',
        'voto' => 'Aspetto gli altri voti…',
        'legislativa' => 'Il Presidente sta scegliendo…',
        'legislativa2' => 'Il Cancelliere sta scegliendo…',
        'potere' => 'Il Presidente sta usando il potere…',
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

  /// Le politiche in mano: si tocca quella da giocare.
  Widget _manoPolitiche(
    Color accent,
    List<String> mano,
    String verbo,
    void Function(String politica) onPick,
  ) {
    final visti = <String, int>{};
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final p in mano)
          Builder(builder: (_) {
            final n = (visti[p] ?? 0) + 1;
            visti[p] = n;
            return _CartaPolitica(
              key: ValueKey('carta-$p-$n-${mano.length}'),
              politica: p,
              accent: accent,
              verbo: verbo,
              onTap: () => onPick(p),
            );
          }),
      ],
    );
  }
}

/// Una politica in mano: si tocca per giocarla.
class _CartaPolitica extends StatelessWidget {
  const _CartaPolitica({
    super.key,
    required this.politica,
    required this.accent,
    required this.verbo,
    required this.onTap,
  });

  final String politica;
  final Color accent;
  final String verbo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fascista = politica == 'fascista';
    final colore = fascista ? Colors.redAccent : PartyStyle.light(accent);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 104,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: fascista
                ? [const Color(0xFF4A1220), const Color(0xFF22060D)]
                : [
                    Color.lerp(accent, const Color(0xFF1B3A4B), 0.5) ??
                        accent,
                    const Color(0xFF14202B),
                  ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colore, width: 1.6),
          boxShadow: [
            BoxShadow(color: colore.withValues(alpha: 0.35), blurRadius: 14)
          ],
        ),
        child: Column(
          children: [
            Icon(fascista ? Icons.bolt : Icons.shield_moon,
                color: colore, size: 26),
            const SizedBox(height: 6),
            Text(fascista ? 'Fascista' : 'Liberale',
                style: TextStyle(
                    fontWeight: FontWeight.w900, color: colore, fontSize: 13)),
            const SizedBox(height: 4),
            Text(verbo,
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

/// Elenco di giocatori da toccare per scegliere un bersaglio.
class _Bersagli extends StatelessWidget {
  const _Bersagli({
    super.key,
    required this.ids,
    required this.accent,
    required this.nameOf,
    required this.isMe,
    required this.onPick,
  });

  final List<String> ids;
  final Color accent;
  final String Function(String? id) nameOf;
  final bool Function(String? id) isMe;
  final void Function(String id) onPick;

  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) {
      return const Text('Nessun giocatore disponibile',
          style: TextStyle(fontSize: 12, color: Colors.white54));
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final id in ids)
          GestureDetector(
            onTap: () => onPick(id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: accent.withValues(alpha: 0.8)),
                boxShadow: [
                  BoxShadow(color: accent.withValues(alpha: 0.3), blurRadius: 10)
                ],
              ),
              child: Text(
                isMe(id) ? '${nameOf(id)} (tu)' : nameOf(id),
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}
