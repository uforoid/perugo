import 'package:flutter/material.dart';

import 'game_ctx.dart';
import 'kit.dart';

/// Skull & Roses — the table, your coasters and the bid controls.
class SkullView extends StatelessWidget {
  const SkullView({super.key, required this.c});

  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    final sub = c.phaseName;
    final turn = c.pub['turn'] as String?;
    final bidder = c.pub['bidder'] as String?;
    final bid = (c.pub['bid'] as num?)?.toInt() ?? 0;
    final tableCount = (c.pub['tableCount'] as num?)?.toInt() ?? 0;
    final pile = ((c.pub['pile'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    final myDiscs = ((c.me['discs'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();

    final myTurn = turn == c.myId;
    final iBid = bidder == c.myId;
    final myOnTable = pile.where((d) => d['owner'] == c.myId).length;

    return PartyBackground(
      accent: accent,
      child: Column(
        children: [
          _topBar(context, accent, sub),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _banner(accent, sub, myTurn, iBid, bidder, bid, tableCount),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  _pile(pile, sub, iBid, accent),
                  if (sub == 'discarding' && iBid) ...[
                    const SizedBox(height: 10),
                    Text('Scegli il disco da scartare',
                        style: TextStyle(
                            color: accent, fontWeight: FontWeight.w700)),
                  ],
                  const SizedBox(height: 14),
                  _resultBanner(accent),
                ],
              ),
            ),
          ),
          _hand(context, myDiscs, sub, myTurn, iBid, accent),
          _controls(
              context, accent, sub, myTurn, iBid, bid, tableCount, myOnTable),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ bar ---

  Widget _topBar(BuildContext context, Color accent, String sub) {
    final round = c.pub['round'] ?? 1;
    final toWin = c.pub['pointsToWin'] ?? 2;
    final players = ((c.pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip('Round $round', accent),
            const SizedBox(width: 8),
            _chip('Si vince a $toWin', Colors.white24),
            const SizedBox(width: 8),
            ...players.map((p) {
              final id = '${p['id']}';
              final pts = (p['points'] as num?)?.toInt() ?? 0;
              final lost = (p['lost'] as num?)?.toInt() ?? 0;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: SeatPill(
                  name: '${p['name']}',
                  accent: accent,
                  highlight: c.isTurn(id) && c.phase == 'playing',
                  dim: p['out'] == true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < pts; i++)
                        Icon(Icons.star, size: 12, color: accent),
                      if (lost > 0)
                        Text('−$lost',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.white54)),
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

  // --------------------------------------------------------------- banner ---

  Widget _banner(Color accent, String sub, bool myTurn, bool iBid,
      String? bidder, int bid, int tableCount) {
    String text;
    bool mine = false;
    switch (sub) {
      case 'placing':
        text = myTurn
            ? 'Tocca a te: posa o offri'
            : 'Tocca a ${c.nameOf(c.pub['turn'])}';
        mine = myTurn;
        break;
      case 'bidding':
        text = myTurn
            ? 'Tocca a te: rilancia o passa'
            : 'Offerta $bid di ${c.nameOf(bidder)} · tocca a ${c.nameOf(c.pub['turn'])}';
        mine = myTurn;
        break;
      case 'flipping':
        text = iBid
            ? 'Scopri $bid fiori su $tableCount — il primo è tuo'
            : '${c.nameOf(bidder)} sta scoprendo…';
        mine = iBid;
        break;
      case 'discarding':
        text = iBid
            ? 'Teschio! Scarta un disco'
            : '${c.nameOf(bidder)} ha fallito';
        mine = iBid;
        break;
      case 'roundOver':
        text = 'Round finito';
        break;
      case 'over':
        text = 'Partita finita';
        break;
      default:
        text = sub;
    }
    return TurnBanner(text: text, accent: accent, mine: mine);
  }

  // ----------------------------------------------------------------- pile ---

  Widget _pile(
      List<Map<String, dynamic>> pile, String sub, bool iBid, Color accent) {
    if (pile.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(Icons.layers_clear, size: 46, color: Colors.white24),
            const SizedBox(height: 10),
            const Text('Il tavolo è vuoto: posa il primo disco',
                style: TextStyle(color: Colors.white54)),
          ],
        ),
      );
    }
    final canFlip = sub == 'flipping' && iBid;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 12,
      children: [
        for (var i = 0; i < pile.length; i++)
          FlipIn(
            key: ValueKey('pile-${pile[i]['id']}-${pile[i]['revealed']}'),
            delay: Duration(milliseconds: 40 * i),
            child: GestureDetector(
              onTap: canFlip && pile[i]['revealed'] != true
                  ? () => c.onIntent('flip', {'id': pile[i]['id']})
                  : null,
              child: Coaster(
                face: pile[i]['revealed'] == true ? '${pile[i]['face']}' : null,
                owner: c.nameOf('${pile[i]['owner']}'),
                mine: pile[i]['owner'] == c.myId,
                accent: accent,
                onTable: true,
                tappable: canFlip && pile[i]['revealed'] != true,
              ),
            ),
          ),
      ],
    );
  }

  // --------------------------------------------------------------- result ---

  Widget _resultBanner(Color accent) {
    final res = (c.pub['lastResult'] as Map?)?.cast<String, dynamic>();
    if (res == null || c.phaseName == 'placing' || c.phaseName == 'bidding') {
      return const SizedBox.shrink();
    }
    final failed = res['failed'] == true;
    final winner = res['winner'] as String?;
    final by = res['by'] as String?;
    final bid = res['bid'];
    return GlassCard(
      accent: accent,
      highlight: true,
      child: Row(
        children: [
          Icon(failed ? Icons.dangerous : Icons.emoji_events,
              color: failed ? Colors.redAccent : accent, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  failed
                      ? '${c.nameOf(by)} ha trovato il teschio di ${c.nameOf('${res['skull']}')}'
                      : '${c.nameOf(winner)} ha scoperto $bid fiori: round vinto!',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (failed)
                  Text('Offerta di $bid · perde un disco',
                      style:
                          const TextStyle(color: Colors.white60, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- hand ---

  Widget _hand(BuildContext context, List<Map<String, dynamic>> discs,
      String sub, bool myTurn, bool iBid, Color accent) {
    final inHand = discs.where((d) => d['onTable'] != true).toList();
    final canPlace = sub == 'placing' && myTurn;
    final canDiscard = sub == 'discarding' && iBid;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            canDiscard
                ? 'Il tuo disco da scartare'
                : (inHand.isEmpty
                    ? 'Non hai più dischi in mano'
                    : (canPlace
                        ? 'Tocca un disco per posarlo'
                        : 'I tuoi dischi')),
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final d in inHand)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: canPlace
                        ? () => c.onIntent('place', {'id': d['id']})
                        : null,
                    child: Coaster(
                      face: '${d['face']}',
                      mine: true,
                      accent: accent,
                      tappable: canPlace,
                      small: true,
                    ),
                  ),
                ),
              // coasters already on the table, discardable after a failure
              for (final d in discs.where((d) => d['onTable'] == true))
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: canDiscard
                        ? () => c.onIntent('discard', {'id': d['id']})
                        : null,
                    child: Opacity(
                      opacity: 0.65,
                      child: Coaster(
                        face: '${d['face']}',
                        mine: true,
                        accent: accent,
                        small: true,
                        tappable: canDiscard,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- controls ---

  Widget _controls(BuildContext context, Color accent, String sub, bool myTurn,
      bool iBid, int bid, int tableCount, int myOnTable) {
    final children = <Widget>[];

    if (sub == 'placing' || sub == 'bidding') {
      final min = bid + 1;
      final canBid = myTurn && myOnTable > 0 && min <= tableCount;
      if (canBid) {
        children.add(Text(
          myOnTable == 0
              ? 'Prima posa un disco'
              : 'Offri quanti fiori scopriresti di fila',
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ));
        children.add(const SizedBox(height: 8));
        children.add(Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var n = min; n <= tableCount; n++)
              _bidButton(n, accent, sub == 'bidding' && n == min),
          ],
        ));
      } else if (myTurn && myOnTable == 0) {
        children.add(const Text('Prima posa un disco, poi potrai offrire',
            style: TextStyle(fontSize: 12, color: Colors.white60)));
      }
      if (sub == 'bidding' && myTurn) {
        children.add(const SizedBox(height: 10));
        children.add(PartyButton(
          label: 'Passo',
          icon: Icons.pan_tool_alt_outlined,
          tone: PartyButtonTone.ghost,
          accent: accent,
          onPressed: () => c.onIntent('pass'),
        ));
      }
    }

    if (sub == 'roundOver') {
      children.add(PartyButton(
        label: 'Prossimo round',
        icon: Icons.skip_next,
        accent: accent,
        onPressed: () => c.onIntent('next'),
      ));
    }

    if (sub == 'over') {
      final players = ((c.pub['players'] as List?) ?? const [])
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      final best = players.isEmpty
          ? null
          : players.reduce((a, b) =>
              ((a['points'] as num?) ?? 0) >= ((b['points'] as num?) ?? 0)
                  ? a
                  : b);
      children.add(WinBurst(color: accent, size: 84));
      children.add(Text(
        best == null ? 'Partita finita' : '${best['name']} vince!',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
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
            style: TextStyle(fontSize: 12, color: Colors.white60)));
      }
    }

    if (children.isEmpty) return const SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(children: children),
    );
  }

  Widget _bidButton(int n, Color accent, bool raise) => Material(
        color: raise ? accent : Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => c.onIntent('bid', {'qty': n}),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(
              raise ? 'Rilancia a $n' : 'Offri $n',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      );
}

/// One coaster: face down (back) or face up (flower / skull).
class Coaster extends StatelessWidget {
  const Coaster({
    super.key,
    this.face,
    this.owner,
    this.mine = false,
    required this.accent,
    this.onTable = false,
    this.tappable = false,
    this.small = false,
  });

  /// null = face down.
  final String? face;
  final String? owner;
  final bool mine;
  final Color accent;
  final bool onTable;
  final bool tappable;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final size = small ? 62.0 : 76.0;
    final hidden = face == null;
    final isSkull = face == 'skull';
    final asset = hidden
        ? null
        : (isSkull
            ? 'assets/games/skull_skull.png'
            : 'assets/games/skull_flower.png');
    final border = hidden
        ? Colors.white.withValues(alpha: tappable ? 0.85 : 0.28)
        : (isSkull ? Colors.redAccent : accent);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(small ? 14 : 18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: hidden
              ? [const Color(0xFF3A2A4D), const Color(0xFF241733)]
              : (isSkull
                  ? [const Color(0xFF4A1220), const Color(0xFF22060D)]
                  : [const Color(0xFF2E4D3A), const Color(0xFF15291D)]),
        ),
        border: Border.all(color: border, width: tappable ? 2.2 : 1.4),
        boxShadow: tappable
            ? [BoxShadow(color: border.withValues(alpha: 0.5), blurRadius: 16)]
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (asset != null)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Image.asset(
                asset,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Text(
                  isSkull ? '💀' : '🌸',
                  style: TextStyle(fontSize: small ? 26 : 32),
                ),
              ),
            )
          else
            Icon(Icons.circle, size: small ? 18 : 22, color: Colors.white12),
          if (owner != null && onTable)
            Positioned(
              bottom: 3,
              child: Text(
                mine ? 'tuo' : owner!,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
