import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../games/game_ctx.dart';
import '../games/kit.dart';
import '../games/registry.dart';
import '../net/party_session.dart';
import 'party_lobby_screen.dart' show RulesSheet;

/// Shows the lobby while the room fills up, then the game itself. Handles both
/// LAN and online: the session hides the difference.
class PartyGameScreen extends StatefulWidget {
  const PartyGameScreen({super.key, required this.session});

  final PartySession session;

  @override
  State<PartyGameScreen> createState() => _PartyGameScreenState();
}

class _PartyGameScreenState extends State<PartyGameScreen> {
  String? _shownError;
  int _shake = 0;

  PartySession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.addListener(_onUpdate);
  }

  @override
  void dispose() {
    s.removeListener(_onUpdate);
    s.dispose();
    super.dispose();
  }

  void _onUpdate() {
    if (!mounted) return;
    final err = s.lastError;
    if (err != null && err != _shownError) {
      _shownError = err;
      _shake++;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(err),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final info = s.info;
    final accent = PartyStyle.accent(info);
    final view = s.view;
    final phase = s.phase;

    if (view == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF140C1E),
        body: PartyBackground(
          accent: accent,
          child: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final ctx = GameCtx(
      info: info,
      view: view,
      myId: s.myId ?? '',
      ownerId: s.ownerId,
      onIntent: s.intent,
      onStart: s.start,
      onRestart: s.restart,
      lastError: s.lastError,
      roomCode: s.roomCode,
      isHostPhone: s.isHostPhone,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF140C1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(phase == 'lobby' ? '${info.title} · sala d\'attesa' : info.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: 'Regole',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RulesSheet(info: info)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Esci',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: phase == 'lobby'
          ? _lobby(context, ctx, accent)
          : ShakeWidget(trigger: _shake, child: buildGameView(ctx)),
    );
  }

  // --------------------------------------------------------------- lobby ---

  Widget _lobby(BuildContext context, GameCtx ctx, Color accent) {
    final seats = ctx.seats;
    final canStart = ctx.mayStart;
    return PartyBackground(
      accent: accent,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (s.roomCode != null) _codeCard(accent, s.roomCode!),
            if (s.isHostPhone) _lanCard(accent),
            const SizedBox(height: 14),
            GlassCard(
              accent: accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Giocatori (${seats.length}/${ctx.info.maxPlayers})',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in seats)
                        SeatPill(
                          name: '${p['name']}${p['id'] == s.myId ? ' (tu)' : ''}',
                          accent: accent,
                          highlight: p['id'] == s.ownerId && ctx.ownerId != null,
                          dim: p['connected'] == false,
                        ),
                    ],
                  ),
                  if (seats.length < ctx.info.minPlayers) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Servono almeno ${ctx.info.minPlayers} giocatori: mancano ${ctx.info.minPlayers - seats.length}',
                      style: const TextStyle(fontSize: 12, color: Colors.white60),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (canStart)
              PartyButton(
                label: 'Inizia la partita',
                icon: Icons.play_arrow_rounded,
                accent: accent,
                onPressed: s.start,
              )
            else
              GlassCard(
                accent: accent,
                child: Row(children: [
                  const Icon(Icons.hourglass_bottom, color: Colors.white54),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.isHostPhone || s.ownerId == null || s.ownerId == s.myId
                          ? 'Aspetto gli altri giocatori…'
                          : 'Inizia chi ha creato la stanza',
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ),
                ]),
              ),
            const SizedBox(height: 12),
            PartyButton(
              label: 'Regole e tutorial',
              icon: Icons.menu_book_outlined,
              tone: PartyButtonTone.ghost,
              accent: accent,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RulesSheet(info: s.info)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _codeCard(Color accent, String code) => GlassCard(
        accent: accent,
        highlight: true,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Codice stanza',
                      style: TextStyle(fontSize: 12, color: Colors.white60)),
                  const SizedBox(height: 4),
                  Text(code,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                        color: accent,
                      )),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy),
              tooltip: 'Copia',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Codice copiato')),
                );
              },
            ),
          ],
        ),
      );

  Widget _lanCard(Color accent) => GlassCard(
        accent: accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chi si unisce digita',
                style: TextStyle(fontSize: 12, color: Colors.white60)),
            const SizedBox(height: 4),
            Text(s.lanAddress ?? 'rete non disponibile',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
              'Tutti i telefoni devono stare sullo stesso hotspot o Wi-Fi.',
              style: TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
      );
}
