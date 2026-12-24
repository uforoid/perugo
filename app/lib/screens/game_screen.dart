import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:perudo_engine/perudo_engine.dart';

import '../net/session.dart';
import '../widgets/bid_picker.dart';
import '../widgets/die_widget.dart';
import '../games/perudo_entry.dart';
import 'tutorial_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.session});

  final Session session;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  String? _shownError;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final session = widget.session;
        final g = session.game;
        final err = session.error;
        if (err != null && err != _shownError) {
          _shownError = err;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(err)));
            session.clearError();
            _shownError = null;
          });
        }

        if (g == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return PopScope(
          // Leaving a running match needs a confirmation (accidental back taps
          // would otherwise kill the game for this player).
          canPop: g.phase == Phase.lobby || g.phase == Phase.gameOver,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final leave = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Uscire dalla partita?'),
                content: const Text(
                    'Se esci ora perdi i tuoi dadi: la partita continua senza di te.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Resta'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Esci'),
                  ),
                ],
              ),
            );
            if (leave == true && context.mounted) Navigator.of(context).pop();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(switch (g.phase) {
                Phase.lobby => 'Sala d\'attesa',
                Phase.gameOver => 'Partita finita',
                _ =>
                  'Round ${g.roundNumber}${g.palificoRound ? " · Palifico" : ""}',
              }),
              actions: [
                IconButton(
                  tooltip: 'Regole',
                  icon: const Icon(Icons.menu_book_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => TutorialScreen(info: perudoInfo)),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: Column(
                children: [
                  if (session.reconnecting)
                    const _Banner(
                      icon: Icons.wifi_off,
                      text: 'Connessione persa: riconnessione in corso…',
                    ),
                  if (g.palificoRound)
                    _Banner(
                      icon: Icons.local_fire_department,
                      text:
                          'Round PALIFICO: i Paco non sono jolly e si può solo aumentare la quantità.',
                    ),
                  _PlayersStrip(game: g, myId: session.myId),
                  // The turn indicator lives outside the scrollable centre so it
                  // is always visible, whatever the dice/dice-size combination.
                  if (g.phase == Phase.bidding)
                    _TurnBar(
                      isMine: g.currentPlayer?.id == session.myId,
                      name: g.currentPlayer?.name ?? '…',
                    ),
                  Expanded(child: _buildCenter(context, session, g)),
                  _buildActions(context, session, g),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCenter(BuildContext context, Session session, PerudoGame g) {
    if (g.phase == Phase.lobby) return _buildLobby(context, session, g);
    if (g.phase == Phase.gameOver) return _buildWinner(context, g);
    if (g.phase == Phase.reveal) return _buildReveal(context, g);
    return _buildBidding(context, session, g);
  }

  // ------------------------------------------------------------------ lobby --

  Widget _buildLobby(BuildContext context, Session session, PerudoGame g) {
    final scheme = Theme.of(context).colorScheme;
    final host = session is HostSession ? session.host : null;
    final canStart = g.players.length >= PerudoRules.minPlayers;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session.roomCode != null)
            Card(
              color: scheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.tag),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Codice stanza',
                              style: Theme.of(context).textTheme.labelMedium),
                          SelectableText(
                            session.roomCode!,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 4),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copia codice',
                      icon: const Icon(Icons.copy),
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: session.roomCode!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              duration: Duration(seconds: 2),
                              content: Text('Codice copiato')),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          if (session.roomCode != null) const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Chi siamo (${g.players.length}/6)',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  for (final p in g.players)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        child: Text(p.id == session.myId
                            ? 'TU'
                            : (p.name.isEmpty
                                ? '?'
                                : p.name.substring(0, 1).toUpperCase())),
                      ),
                      title: Text(
                          p.id == session.myId ? '${p.name} (tu)' : p.name),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (host != null)
            Card(
              color: scheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Altri telefoni: unisciti così',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      '1. Collega gli altri telefoni allo STESSO hotspot.\n'
                      '2. Apri PerUgo e tocca «Cerca partite».\n'
                      '3. Se non compare nulla, inserisci manualmente l\'indirizzo:',
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      host.localIps.isEmpty
                          ? 'IP non disponibile — controlla il Wi-Fi/hotspot'
                          : '${host.localIps.join("  ·  ")}  →  porta ${host.boundPort}',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (session.canStart)
            FilledButton.icon(
              onPressed: canStart ? () => session.startGame() : null,
              icon: const Icon(Icons.play_arrow),
              label: Text(canStart
                  ? 'Inizia la partita'
                  : 'Servono almeno 2 giocatori'),
            )
          else
            Text(
              'In attesa che l\'host avvii la partita…',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- bidding ---

  Widget _buildBidding(BuildContext context, Session session, PerudoGame g) {
    final scheme = Theme.of(context).colorScheme;
    final me = session.myId;
    final myDice = g.dice[me] ?? const <int>[];
    final bidderName = g.lastBidderId == null
        ? null
        : g.players.firstWhere((p) => p.id == g.lastBidderId).name;

    // Scrollable so the board never overflows on short screens (small phones,
    // landscape, big system font sizes).
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Card(
                color: scheme.surfaceContainerHigh,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    children: [
                      Text('Ultima dichiarazione',
                          style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 6),
                      if (g.lastBid != null) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${g.lastBid!.qty} ×',
                                style:
                                    Theme.of(context).textTheme.displaySmall),
                            const SizedBox(width: 8),
                            DieWidget(value: g.lastBid!.face, size: 44),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(bidderName ?? '',
                            style: Theme.of(context).textTheme.bodyMedium),
                      ] else
                        Text('Nessuna dichiarazione',
                            style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(
                        'Dadi sul tavolo: ${g.totalDice}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text('I tuoi dadi',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: [
                  for (final d in myDice) DieWidget(value: d, size: 56),
                  if (myDice.isEmpty) const Text('Sei fuori dalla partita'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- reveal ---

  Widget _buildReveal(BuildContext context, PerudoGame g) {
    final r = g.reveal!;
    final scheme = Theme.of(context).colorScheme;
    final bidder = g.players.firstWhere((p) => p.id == r.bidderId);
    final caller = r.callerId == null
        ? null
        : g.players.firstWhere((p) => p.id == r.callerId);
    final loser = r.loserId == null
        ? null
        : g.players.firstWhere((p) => p.id == r.loserId);
    final gainer = r.gainerId == null
        ? null
        : g.players.firstWhere((p) => p.id == r.gainerId);

    final String headline;
    if (r.kind == RevealKind.dudo) {
      headline = r.callerWins
          ? '${caller?.name} aveva ragione: ${bidder.name} perde un dado'
          : '${caller?.name} si sbagliava: perde un dado';
    } else {
      headline = r.callerWins
          ? 'CALZA! ${caller?.name} indovina e recupera un dado'
          : 'Calza sbagliata: ${caller?.name} perde un dado';
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: scheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(headline,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Dichiarazione: ${r.bid.qty} × ${r.bid.face == 1 ? "Paco" : r.bid.face} — '
                    'contati ${r.matching} dadi',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  if (loser != null) ...[
                    const SizedBox(height: 8),
                    Text('−1 dado: ${loser.name}',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: Colors.redAccent)),
                  ],
                  if (gainer != null)
                    Text('+1 dado: ${gainer.name}',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: Colors.greenAccent)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final p in g.players)
            if ((g.dice[p.id] ?? const []).isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(p.name,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final d in g.dice[p.id]!)
                            DieWidget(
                              value: d,
                              size: 34,
                              dim: !(d == r.bid.face ||
                                  (d == 1 &&
                                      r.bid.face != 1 &&
                                      !g.palificoRound)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- actions ---

  Widget _buildActions(BuildContext context, Session session, PerudoGame g) {
    final me = session.myId;
    final scheme = Theme.of(context).colorScheme;
    final pad = const EdgeInsets.all(16);

    if (g.phase == Phase.lobby) return const SizedBox.shrink();

    if (g.phase == Phase.gameOver) {
      return Padding(
        padding: pad,
        child: Row(
          children: [
            if (session.canRestart)
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => session.restart(),
                  icon: const Icon(Icons.replay),
                  label: const Text('Nuova partita'),
                ),
              ),
            if (!session.canRestart)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Torna alla home'),
                ),
              ),
          ],
        ),
      );
    }

    if (g.phase == Phase.reveal) {
      // Who still has to confirm: alive players that have not tapped yet.
      final waiting = g.players
          .where((p) => p.dice > 0 && !session.readyIds.contains(p.id))
          .map((p) => p.name)
          .toList();
      return Padding(
        padding: pad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.icon(
              onPressed: () {
                HapticFeedback.selectionClick();
                session.ready();
              },
              icon: const Icon(Icons.skip_next),
              label: const Text('Continua'),
            ),
            const SizedBox(height: 6),
            Text(
              waiting.isEmpty
                  ? 'Pronti per il prossimo round…'
                  : 'In attesa di: ${waiting.join(", ")}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (session.canForceNext)
              TextButton(
                onPressed: () => session.nextRound(),
                child: const Text('Forza round successivo'),
              ),
          ],
        ),
      );
    }

    final isMyTurn = g.currentPlayer?.id == me;
    final canCalza = g.canCallCalza(me ?? '');
    return Padding(
      padding: pad,
      child: Column(
        children: [
          Row(
            children: [
              if (isMyTurn)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: g.lastBid == null
                        ? null
                        : () {
                            HapticFeedback.heavyImpact();
                            session.callDudo();
                          },
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent),
                    icon: const Icon(Icons.pan_tool_alt_outlined),
                    label: const Text('Dubito!'),
                  ),
                ),
              if (!isMyTurn && canCalza)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      session.callCalza();
                    },
                    icon: const Icon(Icons.bolt),
                    label: const Text('Calza!'),
                  ),
                ),
              if (isMyTurn || (!isMyTurn && canCalza))
                const SizedBox(width: 12),
              if (isMyTurn)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openPicker(context, session, g),
                    icon: const Icon(Icons.campaign),
                    label: const Text('Dichiara'),
                  ),
                ),
            ],
          ),
          if (!isMyTurn && !canCalza)
            Text(
              'In attesa di ${g.currentPlayer?.name ?? "…"}…',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  Future<void> _openPicker(
      BuildContext context, Session session, PerudoGame g) async {
    final bid = await showModalBottomSheet<Bid>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BidPickerSheet(
        previous: g.lastBid,
        totalDice: g.totalDice,
        palificoRound: g.palificoRound,
        bidderMayChangeFace: g.bidderMayChangeFaceFor(session.myId),
      ),
    );
    if (bid != null) {
      HapticFeedback.mediumImpact();
      session.placeBid(bid);
    }
  }

  // --------------------------------------------------------------- winner ---

  Widget _buildWinner(BuildContext context, PerudoGame g) {
    RulePlayer? winner;
    for (final p in g.players) {
      if (p.id == g.winnerId) winner = p;
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events, size: 80, color: Colors.amber),
          const SizedBox(height: 16),
          Text('${winner?.name ?? "?"} vince!',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text('Round giocati: ${g.roundNumber}'),
        ],
      ),
    );
  }
}

/// Slim bar that always shows whose turn it is (never scrolls away).
class _TurnBar extends StatelessWidget {
  const _TurnBar({required this.isMine, required this.name});

  final bool isMine;
  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isMine
            ? scheme.primary.withValues(alpha: 0.16)
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isMine ? scheme.primary : Colors.transparent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isMine ? Icons.touch_app : Icons.hourglass_bottom,
            size: 16,
            color: isMine ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            isMine ? 'Tocca a te!' : 'Turno di $name',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isMine ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: isMine ? FontWeight.bold : FontWeight.normal,
                ),
          ),
        ],
      ),
    );
  }
}

class _PlayersStrip extends StatelessWidget {
  const _PlayersStrip({required this.game, required this.myId});

  final PerudoGame game;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 74,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final p in game.players)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: p.dice == 0
                      ? scheme.surfaceContainerLow
                      : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: game.currentPlayer?.id == p.id
                        ? scheme.primary
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.id == myId ? '${p.name} (tu)' : p.name,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: p.dice == 0 ? Colors.white38 : null,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!p.connected && p.dice > 0)
                          const Padding(
                            padding: EdgeInsets.only(right: 4),
                            child: Icon(Icons.wifi_off,
                                size: 12, color: Colors.orangeAccent),
                          ),
                        for (var i = 0; i < p.dice; i++)
                          const Padding(
                            padding: EdgeInsets.only(right: 3),
                            child: Icon(Icons.circle,
                                size: 9, color: Colors.white70),
                          ),
                        if (p.dice == 0)
                          Text('fuori',
                              style: Theme.of(context).textTheme.labelSmall),
                        if (p.dice == 1)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Text('ultimo dado',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: Colors.orangeAccent)),
                          ),
                        if (p.palifico)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(Icons.local_fire_department,
                                size: 14, color: Colors.orangeAccent),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.deepOrange.withValues(alpha: 0.18),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.orangeAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
