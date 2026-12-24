import 'package:flutter/material.dart';
import 'package:party_catalog/party_catalog.dart';
import 'package:party_engine/party_engine.dart';

import '../games/kit.dart';
import '../games/perudo_entry.dart';
import 'home_screen.dart';
import 'party_lobby_screen.dart';
import 'tutorial_screen.dart';

/// The main page: pick a game. PerUdo first, then the whole collection.
class PartyHomeScreen extends StatelessWidget {
  const PartyHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final entries = <GameInfo>[perudoInfo, ...partyGames];
    return Scaffold(
      backgroundColor: const Color(0xFF140C1E),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.casino, size: 32, color: Colors.amber),
                        const SizedBox(width: 10),
                        Text(
                          'Scegli un gioco',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Dodici giochi da tavolo, con gli amici sullo stesso hotspot oppure online con un codice.',
                      style: TextStyle(
                          color: Colors.white60, fontSize: 13, height: 1.3),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.78,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _GameCard(info: entries[i], first: i == 0),
                  childCount: entries.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.info, this.first = false});

  final GameInfo info;
  final bool first;

  bool get _isPerudo => info.id == 'perudo';

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(info);
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _isPerudo
                      ? const HomeScreen()
                      : PartyLobbyScreen(info: info),
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: accent.withValues(alpha: first ? 0.9 : 0.55),
                    width: first ? 1.6 : 1,
                  ),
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
                                fontSize: 11,
                                color: Colors.white60,
                                height: 1.25),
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
                              '${info.minPlayers}–${info.maxPlayers} 👥',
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
          // Tutorial shortcut: reachable without entering a match.
          if (info.tutorial != null)
            Positioned(
              top: 6,
              right: 6,
              child: Material(
                color: Colors.black.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => TutorialScreen(info: info)),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child:
                        Icon(Icons.help_outline, size: 20, color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
