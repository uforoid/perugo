import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Coup — le tue carte, le monete e le azioni del turno.
class CoupView extends StatelessWidget {
  const CoupView({super.key, required this.c});

  final GameCtx c;

  static const Map<String, String> _nomi = {
    'duca': 'Duca',
    'killer': 'Killer',
    'capitano': 'Capitano',
    'ambasciatore': 'Ambasciatore',
    'contessa': 'Contessa',
  };

  static const Map<String, String> _desc = {
    'duca': 'Tassa: +3 monete. Blocca l\'Aiuto.',
    'killer': 'Assassinio: 3 monete, −1 influenza.',
    'capitano': 'Ruba: prendi 2 monete. Blocca un furto.',
    'ambasciatore': 'Scambio: peschi 2 carte. Blocca un furto.',
    'contessa': 'Blocca l\'Assassinio.',
  };

  static const Map<String, IconData> _icone = {
    'duca': Icons.account_balance,
    'killer': Icons.local_fire_department,
    'capitano': Icons.sailing,
    'ambasciatore': Icons.swap_horiz,
    'contessa': Icons.shield,
  };

  static const Map<String, List<String>> _bloccanti = {
    'aiuto': ['duca'],
    'assassinio': ['contessa'],
    'ruba': ['capitano', 'ambasciatore'],
  };

  static const Map<String, String> _azioni = {
    'reddito': 'Reddito',
    'aiuto': 'Aiuto',
    'colpo': 'Colpo di Stato',
    'tassa': 'Tassa',
    'assassinio': 'Assassinio',
    'ruba': 'Ruba',
    'scambio': 'Scambio',
  };

  static String _nomeRuolo(String? r) => _nomi[r] ?? '?';
  static String _nomeAzione(String? a) => _azioni[a] ?? '?';

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final pub = c.pub;

    final waiting = pub['waiting'] as String?;
    final azione = (pub['azione'] as Map?)?.cast<String, dynamic>();
    final blocco = (pub['blocco'] as Map?)?.cast<String, dynamic>();
    final scarti = ((pub['scarti'] as List?) ?? const [])
        .map((e) => '$e')
        .toList(growable: false);
    final players = ((pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final log = ((pub['log'] as List?) ?? const [])
        .map((e) => '$e')
        .toList(growable: false);
    final mie = ((c.me['carte'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final pescate = ((c.me['pescate'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final monete = (c.me['monete'] as num?)?.toInt() ?? 0;
    final mazzo = (pub['mazzo'] as num?)?.toInt() ?? 0;
    final mioTurno = waiting == c.myId;

    return PartyBackground(
      accent: accent,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          children: [
            _topBar(accent, mazzo, players),
            const SizedBox(height: 6),
            _banner(accent, sub, mioTurno, azione, blocco),
            const SizedBox(height: 12),
            _tavolo(players, accent, waiting),
            const SizedBox(height: 12),
            // My cards and the actions come before the log: what you need to
            // play must never be below the fold.
            _mano(context, sub, mie, accent, mioTurno, azione),
            if (sub == 'scambio' && mioTurno && pescate.isNotEmpty) ...[
              const SizedBox(height: 8),
              _ScambioPanel(
                accent: accent,
                mano: mie,
                pescate: pescate,
                onConferma: (ids) => c.onIntent('tieni', {'carte': ids}),
              ),
            ],
            if (azione != null || blocco != null) ...[
              const SizedBox(height: 12),
              _azioneInCorso(accent, azione, blocco),
            ],
            const SizedBox(height: 12),
            _controlli(context, accent, sub, mioTurno, monete, mazzo, azione),
            const SizedBox(height: 12),
            _scarti(scarti, accent),
            if (log.isNotEmpty) ...[
              const SizedBox(height: 12),
              _registro(log, accent),
            ],
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------- barra ---

  Widget _topBar(Color accent, int mazzo, List<Map<String, dynamic>> players) {
    final vivi = players
        .where((p) => p['out'] != true && (p['cards'] as int? ?? 0) > 0)
        .length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          _chip('In gioco: $vivi', accent),
          const SizedBox(width: 8),
          _chip('Mazzo: $mazzo', Colors.white24),
        ],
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

  // ------------------------------------------------------------- banner ---

  Widget _banner(Color accent, String sub, bool mioTurno,
      Map<String, dynamic>? azione, Map<String, dynamic>? blocco) {
    String testo;
    var mio = mioTurno;
    switch (sub) {
      case 'turn':
        testo = mioTurno
            ? 'Tocca a te: dichiara un\'azione'
            : 'Tocca a ${c.nameOf(c.pub['turn'])}';
        break;
      case 'sfida':
        final chi = '${azione?['attore']}';
        testo = mioTurno
            ? 'Sfidi ${c.nameOf(chi)} o passi?'
            : '${c.nameOf(chi)} dichiara ${_nomeRuolo(azione?['ruolo'] as String?)}'
                ' · aspetto gli altri…';
        break;
      case 'blocco':
        final chi = '${azione?['attore']}';
        testo = mioTurno
            ? 'Puoi bloccare ${c.nameOf(chi)}?'
            : '${c.nameOf(chi)}: ${_nomeAzione(azione?['tipo'] as String?)}'
                ' · nessuno blocca…';
        break;
      case 'sfidaBlocco':
        final chi = '${blocco?['chi']}';
        testo = mioTurno
            ? 'Sfidi il blocco di ${c.nameOf(chi)}?'
            : '${c.nameOf(chi)} blocca con ${_nomeRuolo(blocco?['ruolo'] as String?)}';
        break;
      case 'perdi':
        final chi = '${c.pub['perdi']}';
        testo = mioTurno
            ? 'Perdi un\'influenza: scegli la carta'
            : '${c.nameOf(chi)} perde un\'influenza…';
        break;
      case 'scambio':
        final chi = '${azione?['attore']}';
        testo = mioTurno
            ? 'Scambio: tieni ${((c.me['carte'] as List?) ?? const []).length} carte'
            : '${c.nameOf(chi)} sta scambiando…';
        break;
      case 'over':
        testo = 'Partita finita';
        mio = false;
        break;
      default:
        testo = sub;
        mio = false;
    }
    return TurnBanner(text: testo, accent: accent, mine: mio);
  }

  // ------------------------------------------------------------- tavolo ---

  Widget _tavolo(
      List<Map<String, dynamic>> players, Color accent, String? waiting) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in players)
          SeatPill(
            name: '${p['name']}${p['id'] == c.myId ? ' (tu)' : ''}',
            accent: accent,
            highlight: p['id'] == waiting && c.phase == 'playing',
            dim: p['out'] == true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.monetization_on,
                    size: 13, color: Colors.amberAccent),
                const SizedBox(width: 2),
                Text('${p['coins']}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                const Icon(Icons.style, size: 13, color: Colors.white60),
                const SizedBox(width: 2),
                Text('${p['cards']}',
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white60)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _azioneInCorso(Color accent, Map<String, dynamic>? azione,
      Map<String, dynamic>? blocco) {
    final tipo = azione?['tipo'] as String?;
    final attore = '${azione?['attore']}';
    final bersaglio = azione?['bersaglio'] as String?;
    final ruolo = azione?['ruolo'] as String?;
    return GlassCard(
      accent: accent,
      highlight: true,
      child: Row(
        children: [
          Icon(Icons.local_fire_department, color: accent, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${c.nameOf(attore)}: ${_nomeAzione(tipo)}'
                  '${bersaglio != null ? ' su ${c.nameOf(bersaglio)}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (ruolo != null)
                  Text('dichiara ${_nomeRuolo(ruolo)}',
                      style:
                          const TextStyle(color: Colors.white60, fontSize: 12)),
                if (blocco != null)
                  Text(
                    '${c.nameOf('${blocco['chi']}')} blocca con '
                    '${_nomeRuolo(blocco['ruolo'] as String?)}',
                    style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- scarti ---

  Widget _scarti(List<String> scarti, Color accent) {
    if (scarti.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Nessuna carta scoperta',
            style: TextStyle(fontSize: 12, color: Colors.white38)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Carte scoperte (${scarti.length})',
            style: const TextStyle(fontSize: 12, color: Colors.white60)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < scarti.length; i++)
              FlipIn(
                key: ValueKey('scarto-$i-${scarti[i]}'),
                delay: Duration(milliseconds: 50 * i),
                child: _MiniCarta(ruolo: scarti[i], accent: accent),
              ),
          ],
        ),
      ],
    );
  }

  Widget _registro(List<String> log, Color accent) {
    return GlassCard(
      accent: accent,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final riga in log)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(riga,
                  style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- mano ---

  Widget _mano(BuildContext context, String sub, List<Map<String, dynamic>> mie,
      Color accent, bool mioTurno, Map<String, dynamic>? azione) {
    final devoScegliere = sub == 'perdi' && mioTurno;
    final inScambio = sub == 'scambio' && mioTurno;
    String titolo;
    if (devoScegliere) {
      titolo = 'Perdi un\'influenza: tocca la carta da scoprire';
    } else if (inScambio) {
      titolo = 'Le tue carte';
    } else if (mie.isEmpty) {
      titolo = 'Non hai più carte';
    } else {
      titolo = 'Le tue influenze';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titolo,
              style: TextStyle(
                fontSize: 12,
                color: devoScegliere ? accent : Colors.white60,
                fontWeight: devoScegliere ? FontWeight.w800 : FontWeight.w400,
              )),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < mie.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: devoScegliere
                        ? () =>
                            c.onIntent('perdi', {'carta': '${mie[i]['id']}'})
                        : null,
                    child: _CartaCoup(
                      ruolo: '${mie[i]['role']}',
                      accent: accent,
                      tappabile: devoScegliere,
                    ),
                  ),
                ),
              if (mie.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Sei fuori da questa partita',
                      style: TextStyle(color: Colors.white38, fontSize: 12)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- controlli ---

  Widget _controlli(
    BuildContext context,
    Color accent,
    String sub,
    bool mioTurno,
    int monete,
    int mazzo,
    Map<String, dynamic>? azione,
  ) {
    final figli = <Widget>[];

    if (sub == 'turn' && mioTurno) {
      final obbligoColpo = monete >= 10;
      if (obbligoColpo) {
        figli.add(const Text(
          'Hai 10 o più monete: devi fare un Colpo di Stato',
          style: TextStyle(fontSize: 12, color: Colors.amberAccent),
        ));
        figli.add(const SizedBox(height: 8));
      } else {
        figli.add(Text(
          'Monete: $monete · dichiara una azione',
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ));
        figli.add(const SizedBox(height: 8));
      }
      figli.add(Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          if (!obbligoColpo) ...[
            _tastoAzione(context, 'reddito', accent, monete, mazzo),
            _tastoAzione(context, 'aiuto', accent, monete, mazzo),
            _tastoAzione(context, 'tassa', accent, monete, mazzo),
            _tastoAzione(context, 'scambio', accent, monete, mazzo),
          ],
          _tastoAzione(context, 'colpo', accent, monete, mazzo),
          if (!obbligoColpo) ...[
            _tastoAzione(context, 'assassinio', accent, monete, mazzo),
            _tastoAzione(context, 'ruba', accent, monete, mazzo),
          ],
        ],
      ));
    }

    if (sub == 'sfida' && mioTurno) {
      final ruolo = azione?['ruolo'] as String?;
      figli.add(Text(
        '${c.nameOf('${azione?['attore']}')} dichiara ${_nomeRuolo(ruolo)}: '
        'ci credi?',
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      figli.add(const SizedBox(height: 10));
      figli.add(PartyButton(
        label: 'Sfido!',
        icon: Icons.gavel,
        accent: accent,
        onPressed: () => c.onIntent('sfida'),
      ));
      figli.add(const SizedBox(height: 8));
      figli.add(PartyButton(
        label: 'Passo',
        icon: Icons.pan_tool_alt_outlined,
        tone: PartyButtonTone.ghost,
        accent: accent,
        onPressed: () => c.onIntent('passa'),
      ));
    }

    if (sub == 'blocco' && mioTurno) {
      final tipo = '${azione?['tipo']}';
      final ammessi = _bloccanti[tipo] ?? const <String>[];
      figli.add(Text(
        '${c.nameOf('${azione?['attore']}')} fa ${_nomeAzione(tipo)}'
        '${azione?['bersaglio'] != null ? ' su ${c.nameOf('${azione?['bersaglio']}')}' : ''}',
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      figli.add(const SizedBox(height: 10));
      for (final ruolo in ammessi) {
        figli.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PartyButton(
            label: 'Blocco con ${_nomeRuolo(ruolo)}',
            icon: _icone[ruolo] ?? Icons.block,
            accent: accent,
            onPressed: () => c.onIntent('blocca', {'ruolo': ruolo}),
          ),
        ));
      }
      figli.add(PartyButton(
        label: 'Passo',
        icon: Icons.pan_tool_alt_outlined,
        tone: PartyButtonTone.ghost,
        accent: accent,
        onPressed: () => c.onIntent('passa'),
      ));
    }

    if (sub == 'sfidaBlocco' && mioTurno) {
      final blocco = (c.pub['blocco'] as Map?)?.cast<String, dynamic>();
      figli.add(Text(
        '${c.nameOf('${blocco?['chi']}')} blocca con '
        '${_nomeRuolo(blocco?['ruolo'] as String?)}: ci credi?',
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ));
      figli.add(const SizedBox(height: 10));
      figli.add(PartyButton(
        label: 'Sfido il blocco!',
        icon: Icons.gavel,
        accent: accent,
        onPressed: () => c.onIntent('sfida'),
      ));
      figli.add(const SizedBox(height: 8));
      figli.add(PartyButton(
        label: 'Accetto il blocco',
        icon: Icons.pan_tool_alt_outlined,
        tone: PartyButtonTone.ghost,
        accent: accent,
        onPressed: () => c.onIntent('passa'),
      ));
    }

    if (sub == 'perdi' && mioTurno) {
      figli.add(const Text(
        'Scegli sopra quale carta scoprire: le altre restano tue.',
        style: TextStyle(fontSize: 12, color: Colors.white60),
      ));
    }

    if (sub == 'scambio' && mioTurno) {
      figli.add(const Text(
        'Tocca le carte qui sopra e conferma: le altre tornano nel mazzo.',
        style: TextStyle(fontSize: 12, color: Colors.white60),
      ));
    }

    final attesa = [
      'turn',
      'sfida',
      'blocco',
      'sfidaBlocco',
      'perdi',
      'scambio'
    ].contains(sub);
    if (attesa && !mioTurno && figli.isEmpty) {
      figli.add(const Text(
        'Aspetto gli altri giocatori…',
        style: TextStyle(fontSize: 12, color: Colors.white60),
      ));
    }

    if (sub == 'over') {
      final vincitore = c.pub['result'] as String?;
      figli.add(WinBurst(color: accent, size: 84));
      figli.add(Text(
        vincitore == null
            ? 'Partita finita'
            : (vincitore == c.myId
                ? 'Hai vinto!'
                : '${c.nameOf(vincitore)} vince!'),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
      ));
      figli.add(const SizedBox(height: 10));
      if (c.isHostPhone || c.ownerId == null || c.ownerId == c.myId) {
        figli.add(PartyButton(
          label: 'Nuova partita',
          icon: Icons.replay,
          accent: accent,
          onPressed: c.onRestart,
        ));
      } else {
        figli.add(const Text(
          'Aspetta chi ha creato la stanza per ricominciare',
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
      }
    }

    if (figli.isEmpty) return const SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(children: figli),
    );
  }

  Widget _tastoAzione(
      BuildContext context, String tipo, Color accent, int monete, int mazzo) {
    var attivo = true;
    var costo = '';
    if (tipo == 'colpo') {
      attivo = monete >= 7;
      costo = ' · 7 monete';
    } else if (tipo == 'assassinio') {
      attivo = monete >= 3;
      costo = ' · 3 monete';
    } else if (tipo == 'scambio') {
      attivo = mazzo > 0;
    } else if (tipo == 'tassa') {
      costo = ' · Duca';
    } else if (tipo == 'ruba') {
      costo = ' · Capitano';
    } else if (tipo == 'aiuto') {
      costo = ' · blocca Duca';
    }
    final conBersaglio = const ['colpo', 'assassinio', 'ruba'].contains(tipo);
    return Opacity(
      opacity: attivo ? 1 : 0.4,
      child: Material(
        color: attivo ? accent.withValues(alpha: 0.22) : Colors.white10,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: attivo
              ? () => conBersaglio
                  ? _scegliBersaglio(context, tipo, accent)
                  : c.onIntent('azione', {'tipo': tipo})
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Text(
              '${_azioni[tipo]}$costo',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _scegliBersaglio(
      BuildContext context, String tipo, Color accent) async {
    final players = ((c.pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final bersagli = [
      for (final p in players)
        if (p['id'] != c.myId &&
            p['out'] != true &&
            (p['cards'] as int? ?? 0) > 0)
          p,
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1024),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${_azioni[tipo]} — scegli il bersaglio',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: accent,
                        fontSize: 16)),
                const SizedBox(height: 12),
                for (final p in bersagli)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PartyButton(
                      label: '${p['name']} · ${p['coins']} monete · '
                          '${p['cards']} carte',
                      icon: Icons.gps_fixed,
                      accent: accent,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        c.onIntent('azione',
                            {'tipo': tipo, 'bersaglio': '${p['id']}'});
                      },
                    ),
                  ),
                PartyButton(
                  label: 'Annulla',
                  tone: PartyButtonTone.ghost,
                  accent: accent,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Una delle due carte in mano: nome del ruolo e cosa fa.
class _CartaCoup extends StatelessWidget {
  const _CartaCoup({
    required this.ruolo,
    required this.accent,
    this.tappabile = false,
  });

  final String ruolo;
  final Color accent;
  final bool tappabile;

  @override
  Widget build(BuildContext context) {
    final a = accent;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      width: 148,
      height: 112,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(a, const Color(0xFF2A1B3D), 0.55) ?? a,
            const Color(0xFF211433),
          ],
        ),
        border: Border.all(
          color: tappabile ? Colors.amberAccent : a.withValues(alpha: 0.6),
          width: tappabile ? 2.2 : 1.2,
        ),
        boxShadow: tappabile
            ? [
                BoxShadow(
                    color: Colors.amberAccent.withValues(alpha: 0.45),
                    blurRadius: 16)
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CoupView._icone[ruolo] ?? Icons.style,
                size: 18,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  CoupView._nomeRuolo(ruolo),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              CoupView._desc[ruolo] ?? '',
              style: const TextStyle(
                  fontSize: 10.5, height: 1.25, color: Colors.white70),
            ),
          ),
          if (tappabile)
            const Align(
              alignment: Alignment.bottomRight,
              child: Text('perdi questa',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.amberAccent)),
            ),
        ],
      ),
    );
  }
}

/// Carta scoperta, compatta, per il mazzetto degli scarti.
class _MiniCarta extends StatelessWidget {
  const _MiniCarta({required this.ruolo, required this.accent});

  final String ruolo;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 86,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: accent.withValues(alpha: 0.20),
        border: Border.all(color: accent.withValues(alpha: 0.8)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(CoupView._icone[ruolo] ?? Icons.style,
              size: 16, color: Colors.white70),
          const SizedBox(height: 2),
          Text(
            CoupView._nomeRuolo(ruolo),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Scelta delle carte da tenere dopo lo Scambio (4 carte, si tengono tutte
/// quelle che si avevano).
class _ScambioPanel extends StatefulWidget {
  const _ScambioPanel({
    required this.accent,
    required this.mano,
    required this.pescate,
    required this.onConferma,
  });

  final Color accent;
  final List<Map<String, dynamic>> mano;
  final List<Map<String, dynamic>> pescate;
  final void Function(List<String> ids) onConferma;

  @override
  State<_ScambioPanel> createState() => _ScambioPanelState();
}

class _ScambioPanelState extends State<_ScambioPanel> {
  final Set<String> _scelte = {};

  @override
  void initState() {
    super.initState();
    for (final c in widget.mano) {
      _scelte.add('${c['id']}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tutte = <Map<String, dynamic>>[...widget.mano, ...widget.pescate];
    final daTenere = widget.mano.length;
    final pronte = _scelte.length == daTenere;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Carte pescate: tienine $daTenere su ${tutte.length}',
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in tutte)
                GestureDetector(
                  onTap: () {
                    final id = '${c['id']}';
                    setState(() {
                      if (_scelte.contains(id)) {
                        _scelte.remove(id);
                      } else if (_scelte.length < daTenere) {
                        _scelte.add(id);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _scelte.contains('${c['id']}')
                          ? widget.accent.withValues(alpha: 0.45)
                          : Colors.white.withValues(alpha: 0.06),
                      border: Border.all(
                        color: _scelte.contains('${c['id']}')
                            ? widget.accent
                            : Colors.white24,
                        width: _scelte.contains('${c['id']}') ? 1.8 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _scelte.contains('${c['id']}')
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          size: 14,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          CoupView._nomeRuolo('${c['role']}'),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          PartyButton(
            label: 'Conferma lo scambio',
            icon: Icons.swap_horiz,
            accent: widget.accent,
            onPressed: pronte
                ? () => widget.onConferma(_scelte.toList(growable: false))
                : null,
          ),
        ],
      ),
    );
  }
}
