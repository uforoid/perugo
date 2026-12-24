import 'package:flutter/material.dart';
import 'package:party_catalog/party_catalog.dart';
import 'package:party_engine/party_engine.dart';

import '../games/kit.dart';
import 'party_lobby_screen.dart';

/// The wall of games: one card per game in the catalogue.
class PartyHomeScreen extends StatelessWidget {
  const PartyHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final games = partyGames;
    return Scaffold(
      backgroundColor: const Color(0xFF140C1E),
      appBar: AppBar(
        title: const Text('Sala giochi'),
        backgroundColor: Colors.transparent,
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.82,
        ),
        itemCount: games.length,
        itemBuilder: (context, i) => _GameCard(info: games[i]),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.info});

  final GameInfo info;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(info);
    return Hero(
      tag: 'game-${info.id}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PartyLobbyScreen(info: info)),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.55)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: 0.35),
                  const Color(0xFF1B1024),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(19)),
                    child: Image.asset(
                      info.artAsset,
                      fit: BoxFit.cover,
                      frameBuilder: (_, child, frame, wasSync) {
                        if (wasSync) return child;
                        // Illustrations decode after the first frame: fade them
                        // in instead of popping.
                        return AnimatedOpacity(
                          opacity: frame == null ? 0 : 1,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOut,
                          child: child,
                        );
                      },

                      errorBuilder: (_, __, ___) => Center(
                        child: Icon(Icons.casino,
                            size: 54, color: accent.withValues(alpha: 0.8)),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        info.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        info.tagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white60, height: 1.25),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${info.minPlayers}–${info.maxPlayers} giocatori',
                          style: const TextStyle(
                              fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
