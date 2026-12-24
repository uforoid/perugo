import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Spyfall — la tua carta (luogo o "sei la spia"), il conto alla rovescia
/// pubblico, i giocatori al tavolo, l'accusa, il voto e l'ipotesi della spia.
class SpyfallView extends StatelessWidget {
  const SpyfallView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final timeLeft = (c.pub['timeLeft'] as num?)?.toInt() ?? 0;
    final durata = (c.pub['durata'] as num?)?.toInt() ?? 360;
    final me = c.me;
    final sonoSpia = me['ruolo'] == 'spia';
    final luogo = me['luogo'] == null ? null : '${me['luogo']}';
    final luoghi = ((me['luoghi'] as List?) ?? const [])
        .map((e) => '$e')
        .toList(growable: false);

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _testata(accent, sub, timeLeft, durata),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: _banner(accent, sub, sonoSpia),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    child: sonoSpia
                        ? _cartaSpia(accent)
                        : _cartaLuogo(accent, luogo ?? '—'),
                  ),
                  const SizedBox(height: 12),
                  _tavolo(accent, sub),
                  const SizedBox(height: 12),
                  _esito(accent, sonoSpia),
                ],
              ),
            ),
          ),
          _azioni(accent, sub, sonoSpia, luoghi),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- testata ---

  Widget _testata(Color accent, String sub, int timeLeft, int durata) {
    final players = ((c.pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final round = (c.pub['round'] as num?)?.toInt() ?? 1;
    final frazione = durata <= 0 ? 0.0 : (timeLeft / durata).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _chip('Round $round', accent),
              const SizedBox(width: 8),
              _chip(
                '${(c.pub['hannoVotato'] as num?)?.toInt() ?? 0}'
                '/${(c.pub['devonoVotare'] as num?)?.toInt() ?? 0} hanno votato',
                Colors.white24,
              ),
              const Spacer(),
              _Cronometro(
                timeLeft: timeLeft,
                accent: accent,
                urgente: timeLeft <= 60 && sub == 'turno',
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: frazione,
              minHeight: 6,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation<Color>(
                timeLeft <= 60 ? const Color(0xFFE53935) : accent,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in players)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SeatPill(
                      name: '${p['name']}',
                      accent: accent,
                      dim: p['out'] == true,
                      highlight: c.isMe('${p['id']}'),
                      leading: p['haVotato'] == true
                          ? const Icon(Icons.how_to_vote,
                              size: 13, color: Colors.white70)
                          : null,
                    ),
                  ),
              ],
            ),
          ),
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
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      );

  // ---------------------------------------------------------------- banner ---

  Widget _banner(Color accent, String sub, bool sonoSpia) {
    String testo;
    switch (sub) {
      case 'turno':
        testo = sonoSpia
            ? 'Sei la spia: ascolta, non farti scoprire'
            : 'Fate domande sul luogo, senza nominarlo';
        break;
      case 'voto':
        testo = 'Votazione aperta: chi è la spia?';
        break;
      case 'indovina':
        testo = 'La spia sta provando a indovinare';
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
        key: ValueKey('banner-$sub-$sonoSpia'),
        text: testo,
        accent: accent,
        mine: sub == 'voto',
      ),
    );
  }

  // ----------------------------------------------------------------- carta ---

  Widget _cartaLuogo(Color accent, String luogo) {
    return GlassCard(
      key: ValueKey('carta-luogo-$luogo'),
      accent: accent,
      highlight: true,
      padding: const EdgeInsets.all(18),
      child: FlipIn(
        child: Row(
          children: [
            _miniatura(accent, Icons.place),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Il tuo luogo',
                    style: TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    luogo,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Non dirlo e non indicarlo: gli altri ti ascoltano.',
                    style: TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cartaSpia(Color accent) {
    const allarme = Color(0xFFE53935);
    return GlassCard(
      key: const ValueKey('carta-spia'),
      accent: allarme,
      highlight: true,
      padding: const EdgeInsets.all(18),
      child: FlipIn(
        child: Row(
          children: [
            _miniatura(allarme, Icons.visibility_off),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SEI LA SPIA',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: Color(0xFFFF8A80),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Non sai dove sei. Ascolta le domande e, quando ci sei '
                    'quasi, indovina il luogo qui sotto.',
                    style: TextStyle(fontSize: 12.5, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniatura(Color accent, IconData fallback) {
    return Container(
      width: 62,
      height: 62,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(accent, Colors.white, 0.15) ?? accent,
            Color.lerp(accent, Colors.black, 0.55) ?? accent,
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.8)),
      ),
      child: Image.asset(
        'assets/games/spyfall.png',
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Icon(fallback, color: Colors.white, size: 28),
      ),
    );
  }

  // ---------------------------------------------------------------- tavolo ---

  /// In voto mostra il chi-ha-votato: la scheda resta segreta.
  Widget _tavolo(Color accent, String sub) {
    final players = ((c.pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final accusatore = c.pub['accusatore'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          sub == 'voto'
              ? 'Scheda segreta: vedi solo chi ha già votato'
              : 'Al tavolo',
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in players)
              SeatPill(
                name: '${p['name']}',
                accent: accent,
                highlight: p['id'] == accusatore,
                dim: p['out'] == true,
                leading: p['haVotato'] == true
                    ? const Icon(Icons.check_circle, size: 14, color: Colors.white70)
                    : const Icon(Icons.circle_outlined,
                        size: 14, color: Colors.white24),
              ),
          ],
        ),
      ],
    );
  }

  // ----------------------------------------------------------------- esito ---

  Widget _esito(Color accent, bool sonoSpia) {
    if (!c.isOver) return const SizedBox.shrink();
    final res = (c.pub['result'] as Map?)?.cast<String, dynamic>();
    if (res == null) return const SizedBox.shrink();
    final vincitore = '${res['vincitore']}';
    final spia = res['spia'] == null ? null : '${res['spia']}';
    final spiaSonoIo = c.isMe(spia);
    final vincolo = vincitore == 'spia';
    final String titolo;
    if (vincolo) {
      titolo = sonoSpia
          ? 'Hai vinto tu! La spia la fa franca.'
          : 'Vince la spia: era ${c.nameOf(spia)}.';
    } else {
      titolo = spiaSonoIo
          ? 'Ti hanno scoperto: vincono i giocatori.'
          : 'Avete scoperto la spia!';
    }
    final luogo = res['luogo'] == null ? '—' : '${res['luogo']}';
    final motivo = '${res['motivo'] ?? ''}';

    return GlassCard(
      accent: accent,
      highlight: true,
      child: Column(
        children: [
          WinBurst(color: accent, size: 96),
          Text(
            titolo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            'Il luogo era $luogo · la spia era ${c.nameOf(spia)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Colors.white70),
          ),
          if (motivo.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                motivo,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.white54),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- azioni ---

  Widget _azioni(
    Color accent,
    String sub,
    bool sonoSpia,
    List<String> luoghi,
  ) {
    Widget child;
    if (sub == 'over') {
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
    } else if (sub == 'voto') {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.me['puoVotare'] == true)
            _SchedaVoto(c: c, accent: accent)
          else
            Text(
              'Hai votato: ${_nomeVoto('${c.me['votato']}')}. '
              'Aspetto gli altri…',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.white60),
            ),
          if (sonoSpia && luoghi.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Ipotesi(c: c, accent: accent, luoghi: luoghi, mostraAccusa: false),
          ],
        ],
      );
    } else if (sub == 'turno') {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sonoSpia && luoghi.isNotEmpty)
            _Ipotesi(c: c, accent: accent, luoghi: luoghi, mostraAccusa: true)
          else
            PartyButton(
              label: 'Accusa',
              icon: Icons.gavel,
              accent: accent,
              onPressed: () => c.onIntent('accusa'),
            ),
        ],
      );
    } else {
      child = const SizedBox(height: 18);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: KeyedSubtree(
          key: ValueKey('azioni-$sub'),
          // The vote row plus the spy's guess list can get tall: the block
          // scrolls instead of pushing the table off a small phone.
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 330),
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    );
  }

  String _nomeVoto(String? id) {
    if (id == null || id.isEmpty || id == 'null') return 'nessuno';
    return id == 'nessuno' ? 'nessuno' : c.nameOf(id);
  }
}

// ---------------------------------------------------------------------------
// Il conto alla rovescia: pulsa quando manca meno di un minuto.
// ---------------------------------------------------------------------------

class _Cronometro extends StatefulWidget {
  const _Cronometro({
    required this.timeLeft,
    required this.accent,
    required this.urgente,
  });

  final int timeLeft;
  final Color accent;
  final bool urgente;

  @override
  State<_Cronometro> createState() => _CronometroState();
}

class _CronometroState extends State<_Cronometro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _p = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.urgente) _p.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _Cronometro old) {
    super.didUpdateWidget(old);
    if (widget.urgente && !_p.isAnimating) {
      _p.repeat(reverse: true);
    } else if (!widget.urgente && _p.isAnimating) {
      _p.stop();
      _p.value = 0;
    }
  }

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  String _mmss(int secs) {
    final s = secs < 0 ? 0 : secs;
    final m = s ~/ 60;
    final r = s % 60;
    return '$m:${r.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colore = widget.urgente ? const Color(0xFFFF5252) : widget.accent;
    return AnimatedBuilder(
      animation: _p,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_p.value);
        return Transform.scale(scale: 1 + 0.06 * t, child: child);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: colore.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colore.withValues(alpha: 0.75)),
          boxShadow: [
            BoxShadow(
              color: colore.withValues(alpha: widget.urgente ? 0.5 : 0.2),
              blurRadius: widget.urgente ? 18 : 8,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined, size: 16, color: colore),
            const SizedBox(width: 6),
            Text(
              _mmss(widget.timeLeft),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: widget.urgente ? const Color(0xFFFF8A80) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// La scheda del voto: un pulsante per giocatore più "Nessuno".
// ---------------------------------------------------------------------------

class _SchedaVoto extends StatelessWidget {
  const _SchedaVoto({required this.c, required this.accent});

  final GameCtx c;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final players = ((c.pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Chi è la spia? Tocca un nome',
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 200),
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in players)
                  if (p['out'] != true)
                    _ChipVoto(
                      testo: c.isMe('${p['id']}')
                          ? '${p['name']} (tu)'
                          : '${p['name']}',
                      colore: accent,
                      onTap: () => c.onIntent('voto', {'bersaglio': '${p['id']}'}),
                    ),
                _ChipVoto(
                  testo: 'Nessuno',
                  colore: Colors.white24,
                  onTap: () => c.onIntent('voto', {'bersaglio': 'nessuno'}),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChipVoto extends StatelessWidget {
  const _ChipVoto({
    required this.testo,
    required this.colore,
    required this.onTap,
  });

  final String testo;
  final Color colore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colore.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            testo,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// L'ipotesi della spia: sceglie il luogo e poi conferma (un tocco solo
// sarebbe troppo facile da sbagliare).
// ---------------------------------------------------------------------------

class _Ipotesi extends StatefulWidget {
  const _Ipotesi({
    required this.c,
    required this.accent,
    required this.luoghi,
    required this.mostraAccusa,
  });

  final GameCtx c;
  final Color accent;
  final List<String> luoghi;

  /// The Accusa button only belongs to the 'turno' phase.
  final bool mostraAccusa;

  @override
  State<_Ipotesi> createState() => _IpotesiState();
}

class _IpotesiState extends State<_Ipotesi> {
  String? _scelto;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final scelto = _scelto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Indovina il luogo',
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 190),
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final l in widget.luoghi)
                  _ChipVoto(
                    testo: l,
                    colore: l == scelto ? accent : Colors.white24,
                    onTap: () => setState(() => _scelto = l),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: scelto == null
              ? (widget.mostraAccusa
                  ? PartyButton(
                      key: const ValueKey('accusa'),
                      label: 'Accusa',
                      icon: Icons.gavel,
                      accent: accent,
                      onPressed: () => widget.c.onIntent('accusa'),
                    )
                  : const SizedBox(key: ValueKey('nessuna-accusa')))
              : Column(
                  key: ValueKey('conferma-$scelto'),
                  children: [
                    PartyButton(
                      label: 'Sì, è $scelto',
                      icon: Icons.help_center,
                      accent: accent,
                      onPressed: () =>
                          widget.c.onIntent('indovina', {'luogo': scelto}),
                    ),
                    const SizedBox(height: 6),
                    PartyButton(
                      label: 'Cambia idea',
                      tone: PartyButtonTone.ghost,
                      accent: accent,
                      onPressed: () => setState(() => _scelto = null),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Se sbagli vincono gli altri: puoi anche aspettare e far scadere il '
          'tempo.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Colors.white38),
        ),
      ],
    );
  }
}
