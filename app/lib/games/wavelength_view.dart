import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Wavelength — la scala, il cuneo segreto dell'indovino e la lancetta.
class WavelengthView extends StatelessWidget {
  const WavelengthView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final round = _int(c.pub['round']) ?? 1;
    final maxRounds = _int(c.pub['maxRounds']) ?? 8;
    final punteggio = _int(c.pub['punteggio']) ?? 0;
    final obiettivo = _int(c.pub['obiettivo']) ?? 20;
    final indovino = c.pub['indovino'] as String?;
    final carta = _map(c.pub['carta']);
    final sinistra = '${carta['sinistra'] ?? 'Sinistra'}';
    final destra = '${carta['destra'] ?? 'Destra'}';
    final indizio = c.pub['indizio'] as String?;
    final lastResult = _map(c.pub['lastResult']);
    final result = _map(c.pub['result']);
    final players = _list(c.pub['players']);

    final sonoIndovino = indovino == c.myId;
    final svelato = sub == 'risultato' || sub == 'over' || c.isOver;
    // Il cuneo arriva dal server solo a chi è di turno come indovino, e solo
    // finché il round non è stato rivelato.
    final bersaglio = svelato
        ? (_int(c.pub['bersaglio']) ?? _int(lastResult['bersaglio']))
        : _int(c.me['bersaglio']);
    final dial = svelato
        ? (_int(c.pub['media']) ?? _int(lastResult['media']))
        : null;

    final possoStimare = c.me['possoStimare'] == true;
    final possoIndiziare = c.me['possoIndiziare'] == true;
    final miaStima = _int(c.me['miaStima']);
    final maxClue = _int(c.me['maxClueLength']) ?? 60;

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(accent, round, maxRounds, punteggio, obiettivo),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: _banner(
                key: ValueKey('banner-$sub'),
                accent: accent,
                sub: sub,
                sonoIndovino: sonoIndovino,
                indovino: indovino,
                poggiata: miaStima != null,
                punti: _int(lastResult['punti']) ?? 0,
                vittoria: result['vittoria'] == true,
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SpectrumBar(
                    accent: accent,
                    sinistra: sinistra,
                    destra: destra,
                    bersaglio: bersaglio,
                    dial: dial,
                  ),
                  const SizedBox(height: 10),
                  if (bersaglio != null && svelato)
                    Text(
                      'Lancetta $dial · Bersaglio $bersaglio',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, color: Colors.white60),
                    ),
                  const SizedBox(height: 14),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    child: Column(
                      key: ValueKey('clue-$round-$indizio'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _clueCard(accent, indizio, sonoIndovino, sub),
                        if (lastResult.isNotEmpty && svelato) ...[
                          const SizedBox(height: 10),
                          _resultCard(accent, lastResult),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _playersRow(accent, players, indovino),
                ],
              ),
            ),
          ),
          _controls(
            context,
            accent,
            sub,
            sinistra,
            destra,
            possoIndiziare,
            possoStimare,
            sonoIndovino,
            miaStima,
            maxClue,
            round,
            punteggio,
            obiettivo,
            result,
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- helpers ---

  static int? _int(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse('${raw ?? ''}');
  }

  static Map<String, dynamic> _map(dynamic raw) =>
      raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};

  static List<Map<String, dynamic>> _list(dynamic raw) => raw is List
      ? raw.map((e) => _map(e)).toList(growable: false)
      : const <Map<String, dynamic>>[];

  // ------------------------------------------------------------------ bar ---

  Widget _topBar(Color accent, int round, int maxRounds, int punteggio,
      int obiettivo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _chip('Round $round/$maxRounds', Colors.white24),
              const SizedBox(width: 8),
              _chip('Punti $punteggio/$obiettivo', accent),
              const Spacer(),
              const Text('Squadra',
                  style: TextStyle(fontSize: 11, color: Colors.white38)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: obiettivo <= 0 ? 0 : (punteggio / obiettivo).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.white12,
              color: accent,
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
        child: Text(text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      );

  // --------------------------------------------------------------- banner ---

  Widget _banner({
    Key? key,
    required Color accent,
    required String sub,
    required bool sonoIndovino,
    required String? indovino,
    required bool poggiata,
    required int punti,
    required bool vittoria,
  }) {
    String text;
    var mine = false;
    switch (sub) {
      case 'indizio':
        text = sonoIndovino
            ? 'Tocca a te: dai l\'indizio'
            : '${c.nameOf(indovino)} sta pensando all\'indizio…';
        mine = sonoIndovino;
        break;
      case 'stima':
        if (sonoIndovino) {
          text = 'Aspetto le stime degli altri giocatori…';
        } else if (poggiata) {
          text = 'Stima inviata: aspettiamo gli altri…';
        } else {
          text = 'Tocca a te: stima la posizione';
          mine = true;
        }
        break;
      case 'risultato':
        text = punti > 0 ? 'Round chiuso: +$punti punti' : 'Round chiuso: 0 punti';
        break;
      case 'over':
        text = vittoria ? 'Obiettivo raggiunto!' : 'Round finiti';
        break;
      default:
        text = sub;
    }
    return TurnBanner(key: key, text: text, accent: accent, mine: mine);
  }

  // ------------------------------------------------------------ clue card ---

  Widget _clueCard(Color accent, String? indizio, bool sonoIndovino,
      String sub) {
    final pronto = indizio != null && indizio.isNotEmpty;
    return GlassCard(
      accent: accent,
      highlight: pronto && sub != 'indizio',
      child: Row(
        children: [
          Icon(
            pronto ? Icons.record_voice_over : Icons.hearing,
            color: pronto ? accent : Colors.white38,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pronto ? 'L\'indizio dell\'indovino' : 'In attesa dell\'indizio…',
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
                const SizedBox(height: 4),
                Text(
                  pronto ? indizio : 'L\'indovino sta scegliendo le parole',
                  style: TextStyle(
                    fontSize: pronto ? 17 : 13,
                    fontWeight: pronto ? FontWeight.w800 : FontWeight.w400,
                    color: pronto ? Colors.white : Colors.white38,
                  ),
                ),
              ],
            ),
          ),
          if (sonoIndovino && sub == 'indizio')
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Text('sei tu',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white70)),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- result card ---

  Widget _resultCard(Color accent, Map<String, dynamic> res) {
    final punti = _int(res['punti']) ?? 0;
    final distanza = _int(res['distanza']);
    final media = _int(res['media']);
    final bersaglio = _int(res['bersaglio']);
    final colore = punti >= 3
        ? accent
        : (punti >= 1 ? Colors.amberAccent : Colors.redAccent);
    return GlassCard(
      accent: accent,
      highlight: punti > 0,
      child: Row(
        children: [
          Icon(punti > 0 ? Icons.adjust : Icons.close,
              color: colore, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  punti > 0
                      ? 'Distanza ${distanza ?? '—'} → +$punti ${punti == 1 ? 'punto' : 'punti'}'
                      : 'Distanza ${distanza ?? '—'}: nessun punto',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  'Lancetta $media · Bersaglio $bersaglio',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- players ---

  Widget _playersRow(
      Color accent, List<Map<String, dynamic>> players, String? indovino) {
    if (players.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final p in players)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SeatPill(
                name: '${p['name']}',
                accent: accent,
                highlight: p['id'] == indovino,
                dim: p['out'] == true,
                leading: p['id'] == indovino
                    ? Icon(Icons.visibility, size: 13, color: accent)
                    : null,
                trailing: p['id'] == indovino
                    ? const Text('indovino',
                        style: TextStyle(
                            fontSize: 10, color: Colors.white70))
                    : (p['stimato'] == true
                        ? const Icon(Icons.check, size: 13, color: Colors.white38)
                        : null),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- controls ---

  Widget _controls(
    BuildContext context,
    Color accent,
    String sub,
    String sinistra,
    String destra,
    bool possoIndiziare,
    bool possoStimare,
    bool sonoIndovino,
    int? miaStima,
    int maxClue,
    int round,
    int punteggio,
    int obiettivo,
    Map<String, dynamic> result,
  ) {
    final children = <Widget>[];

    if (sub == 'indizio') {
      if (possoIndiziare) {
        children.add(const Text(
          'Il cuneo chiaro è il bersaglio: fai capire dove sta con una frase',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
        children.add(const SizedBox(height: 8));
        children.add(_ClueField(
          key: ValueKey('clue-field-$round'),
          accent: accent,
          maxLength: maxClue,
          onSubmit: (testo) => c.onIntent('indizio', {'testo': testo}),
        ));
      } else {
        children.add(const Text(
          'Aspetta l\'indizio dell\'indovino…',
          style: TextStyle(fontSize: 13, color: Colors.white60),
        ));
      }
    }

    if (sub == 'stima') {
      if (possoStimare) {
        children.add(_EstimateSlider(
          key: ValueKey('slider-$round'),
          accent: accent,
          sinistra: sinistra,
          destra: destra,
          onSubmit: (valore) => c.onIntent('stima', {'valore': valore}),
        ));
      } else if (sonoIndovino) {
        children.add(const Text(
          'Sei l\'indovino: la lancetta la posano gli altri',
          style: TextStyle(fontSize: 13, color: Colors.white60),
        ));
      } else if (miaStima != null) {
        children.add(Text(
          'Hai stimato $miaStima: aspettiamo gli altri…',
          style: const TextStyle(fontSize: 13, color: Colors.white60),
        ));
      }
    }

    if (sub == 'risultato') {
      children.add(PartyButton(
        label: 'Prossimo round',
        icon: Icons.skip_next,
        accent: accent,
        onPressed: () => c.onIntent('prossimo'),
      ));
    }

    if (sub == 'over' || c.isOver) {
      final vittoria = result['vittoria'] == true;
      final punti = _int(result['punteggio']) ?? punteggio;
      final goal = _int(result['obiettivo']) ?? obiettivo;
      final giri = _int(result['round']);
      children.add(WinBurst(color: accent, size: 84));
      children.add(Text(
        vittoria ? 'Vittoria! $punti/$goal punti' : 'Round finiti: $punti/$goal',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
      ));
      children.add(const SizedBox(height: 4));
      children.add(Text(
        vittoria
            ? 'La squadra ha trovato la lunghezza d\'onda in $giri round'
            : 'Non è arrivata la ventata giusta: riproviamo?',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Colors.white60),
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
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ));
      }
    }

    if (children.isEmpty) return const SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: Column(
          key: ValueKey('controls-$sub'),
          children: children,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- the bar ---

/// The 0..100 spectrum: labels at the ends, the hidden wedge (only for the
/// psychic, and only before the reveal) and the team's dial once it exists.
class _SpectrumBar extends StatelessWidget {
  const _SpectrumBar({
    required this.accent,
    required this.sinistra,
    required this.destra,
    this.bersaglio,
    this.dial,
  });

  final Color accent;
  final String sinistra;
  final String destra;
  final int? bersaglio;
  final int? dial;

  @override
  Widget build(BuildContext context) {
    final t = bersaglio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                sinistra,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                destra,
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, cons) {
            final w = cons.maxWidth;
            double x(int v) => (v.clamp(0, 100) / 100) * w;
            return SizedBox(
              height: 76,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 14,
                    height: 48,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    PartyStyle.dark(accent),
                                    accent,
                                    PartyStyle.light(accent),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (t != null)
                            Positioned.fill(
                              child: CustomPaint(painter: _WedgePainter(t)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (t != null)
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 340),
                      curve: Curves.easeOut,
                      left: (x(t) - 1.5).clamp(-1.5, w - 1.5),
                      top: 10,
                      child: Container(
                        width: 3,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.6),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (dial != null)
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutBack,
                      left: (x(dial!) - 5).clamp(-5, w - 5),
                      top: 8,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 10,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: accent, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.85),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 2),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0', style: TextStyle(fontSize: 10, color: Colors.white38)),
            Text('25', style: TextStyle(fontSize: 10, color: Colors.white38)),
            Text('50', style: TextStyle(fontSize: 10, color: Colors.white38)),
            Text('75', style: TextStyle(fontSize: 10, color: Colors.white38)),
            Text('100', style: TextStyle(fontSize: 10, color: Colors.white38)),
          ],
        ),
      ],
    );
  }
}

/// The scoring bands around the hidden target: white light that gets stronger
/// closer to the wedge.
class _WedgePainter extends CustomPainter {
  _WedgePainter(this.target);

  final int target;

  static const List<int> _bands = [20, 15, 10, 5];
  static const List<double> _alphas = [0.09, 0.15, 0.23, 0.36];

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < _bands.length; i++) {
      final r = _bands[i];
      final lo = ((target - r).clamp(0, 100)) / 100 * size.width;
      final hi = ((target + r).clamp(0, 100)) / 100 * size.width;
      p.color = Colors.white.withValues(alpha: _alphas[i]);
      canvas.drawRect(Rect.fromLTRB(lo, 0, hi, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _WedgePainter old) => old.target != target;
}

// ------------------------------------------------------------ clue field ---

/// Text field for the psychic's clue: at most [maxLength] characters.
class _ClueField extends StatefulWidget {
  const _ClueField({
    super.key,
    required this.accent,
    required this.maxLength,
    required this.onSubmit,
  });

  final Color accent;
  final int maxLength;
  final void Function(String testo) onSubmit;

  @override
  State<_ClueField> createState() => _ClueFieldState();
}

class _ClueFieldState extends State<_ClueField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final testo = _controller.text.trim();
    final ok = testo.isNotEmpty && testo.length <= widget.maxLength;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          maxLength: widget.maxLength,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          onSubmitted: ok ? (_) => widget.onSubmit(testo) : null,
          style: const TextStyle(fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            hintText: 'Scrivi un indizio…',
            counterStyle: const TextStyle(fontSize: 11, color: Colors.white38),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.08),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: widget.accent.withValues(alpha: 0.5)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: widget.accent.withValues(alpha: 0.5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: widget.accent, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 4),
        PartyButton(
          label: 'Manda l\'indizio',
          icon: Icons.send,
          accent: widget.accent,
          onPressed: ok ? () => widget.onSubmit(testo) : null,
        ),
      ],
    );
  }
}

// -------------------------------------------------------- estimate slider ---

/// Big slider for your estimate, with a confirm button: the estimate counts as
/// soon as you confirm, so it is not sent while you are still dragging.
class _EstimateSlider extends StatefulWidget {
  const _EstimateSlider({
    super.key,
    required this.accent,
    required this.sinistra,
    required this.destra,
    required this.onSubmit,
  });

  final Color accent;
  final String sinistra;
  final String destra;
  final void Function(int valore) onSubmit;

  @override
  State<_EstimateSlider> createState() => _EstimateSliderState();
}

class _EstimateSliderState extends State<_EstimateSlider> {
  double _value = 50;

  @override
  Widget build(BuildContext context) {
    final v = _value.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Dove sta il bersaglio? Trascina e conferma',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white60),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                widget.sinistra,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '$v',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: widget.accent,
                ),
              ),
            ),
            Flexible(
              child: Text(
                widget.destra,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 8,
            activeTrackColor: widget.accent,
            inactiveTrackColor: Colors.white24,
            thumbColor: Colors.white,
            overlayColor: widget.accent.withValues(alpha: 0.28),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
          ),
          child: Slider(
            value: _value,
            min: 0,
            max: 100,
            divisions: 100,
            label: '$v',
            onChanged: (x) => setState(() => _value = x),
          ),
        ),
        const SizedBox(height: 4),
        PartyButton(
          label: 'Conferma stima ($v)',
          icon: Icons.check_circle_outline,
          accent: widget.accent,
          onPressed: () => widget.onSubmit(v),
        ),
      ],
    );
  }
}
