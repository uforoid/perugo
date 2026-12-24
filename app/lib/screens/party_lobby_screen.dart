import 'dart:math';

import 'package:flutter/material.dart';
import 'package:party_engine/party_engine.dart';
import 'package:party_net/party_net.dart';

import '../games/kit.dart';
import '../net/party_session.dart';
import 'home_screen.dart' show askName;
import 'party_game_screen.dart';

/// Pre-game screen: pick hotspot (LAN) or online, then create or join a room.
class PartyLobbyScreen extends StatefulWidget {
  const PartyLobbyScreen({super.key, required this.info});

  final GameInfo info;

  @override
  State<PartyLobbyScreen> createState() => _PartyLobbyScreenState();
}

class _PartyLobbyScreenState extends State<PartyLobbyScreen> {
  final _codeCtrl = TextEditingController();
  bool _busy = false;
  String? _error;
  final PartyDiscovery _discovery = PartyDiscovery();
  bool _scanning = false;

  GameInfo get info => widget.info;
  Color get accent => PartyStyle.accent(info);

  @override
  void dispose() {
    _codeCtrl.dispose();
    _discovery.stop();
    super.dispose();
  }

  void _set(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF140C1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(info.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: 'Regole',
            onPressed: _showRules,
          ),
        ],
      ),
      body: PartyBackground(
        accent: accent,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _hero(),
              const SizedBox(height: 18),
              if (_error != null) ...[
                GlassCard(
                  accent: Colors.redAccent,
                  child: Row(children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!)),
                  ]),
                ),
                const SizedBox(height: 14),
              ],
              Text('In locale · hotspot',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              GlassCard(
                accent: accent,
                child: Column(
                  children: [
                    const Text(
                      'Un telefono apre l\'hotspot e ospita la partita, gli altri si uniscono dalla stessa rete. Nessun internet.',
                      style: TextStyle(fontSize: 12, color: Colors.white60),
                    ),
                    const SizedBox(height: 12),
                    PartyButton(
                      label: _busy ? 'Attendere…' : 'Crea la partita (host)',
                      icon: Icons.wifi_tethering,
                      accent: accent,
                      onPressed: _busy ? null : _hostLan,
                    ),
                    const SizedBox(height: 10),
                    PartyButton(
                      label: _scanning ? 'Cerco partite…' : 'Cerca partite sulla rete',
                      icon: Icons.search,
                      tone: PartyButtonTone.ghost,
                      accent: accent,
                      onPressed: _busy ? null : _scanLan,
                    ),
                    if (_discovery.rooms.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      for (final r in _discovery.rooms)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: PartyButton(
                            label: '${r.name} · ${r.players}/${r.maxPlayers}',
                            icon: Icons.wifi,
                            tone: PartyButtonTone.ghost,
                            accent: accent,
                            onPressed: r.isFull ? null : () => _joinLan(r),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text('Online · internet',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              GlassCard(
                accent: accent,
                child: Column(
                  children: [
                    const Text(
                      'Chiunque abbia internet può giocare: la stanza vive sul server, il telefono di chi crea può anche essere bloccato.',
                      style: TextStyle(fontSize: 12, color: Colors.white60),
                    ),
                    const SizedBox(height: 12),
                    PartyButton(
                      label: _busy ? 'Attendere…' : 'Crea una stanza online',
                      icon: Icons.public,
                      accent: accent,
                      onPressed: _busy ? null : _createOnline,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codeCtrl,
                            textCapitalization: TextCapitalization.characters,
                            maxLength: kPartyRoomCodeLength,
                            decoration: const InputDecoration(
                              counterText: '',
                              hintText: 'CODICE',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        PartyButton(
                          label: 'Entra',
                          expand: false,
                          accent: accent,
                          onPressed: _busy ? null : _joinOnline,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PartyButton(
                label: 'Regole e tutorial',
                icon: Icons.menu_book_outlined,
                tone: PartyButtonTone.ghost,
                accent: accent,
                onPressed: _showRules,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero() => Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              info.artAsset,
              height: 150,
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, wasSync) {
                if (wasSync) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
              errorBuilder: (_, __, ___) => Icon(Icons.casino,
                  size: 90, color: accent.withValues(alpha: 0.8)),
            ),
          ),
          const SizedBox(height: 10),
          Text(info.tagline,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 6),
          Text('${info.minPlayers}–${info.maxPlayers} giocatori',
              style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
        ],
      );

  // ------------------------------------------------------------------ LAN ---

  Future<void> _hostLan() async {
    final name = await askName(context, initial: 'Host');
    if (name == null || !mounted) return;
    _set(() {
      _busy = true;
      _error = null;
    });
    final host = PartyHost(
      game: info.create(Random.secure()),
      gameName: '${info.title} di $name',
    );
    await host.start(hostName: name);
    if (!mounted) return;
    if (host.lastError != null) {
      _set(() {
        _busy = false;
        _error = host.lastError;
      });
      return;
    }
    _openGame(PartySession.host(info, host));
  }

  Future<void> _scanLan() async {
    _set(() {
      _scanning = true;
      _error = null;
    });
    await _discovery.start(onlyGame: info.id);
    await Future<void>.delayed(const Duration(seconds: 2));
    _discovery.addListener(() => _set(() {}));
    _set(() => _scanning = false);
  }

  Future<void> _joinLan(PartyAnnouncement room) async {
    final name = await askName(context, initial: '');
    if (name == null || !mounted) return;
    _set(() {
      _busy = true;
      _error = null;
    });
    await _discovery.stop();
    final client = PartyClient();
    final err = await client.connectLan(room.host, port: room.port, name: name);
    if (!mounted) return;
    if (err != null) {
      _set(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    _openGame(PartySession.client(info, client));
  }

  // --------------------------------------------------------------- online ---

  Future<void> _createOnline() async {
    final name = await askName(context, initial: '');
    if (name == null || !mounted) return;
    _set(() {
      _busy = true;
      _error = null;
    });
    final client = PartyClient();
    final err = await client.connectOnline(name: name, gameId: info.id);
    if (!mounted) return;
    if (err != null) {
      _set(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    _openGame(PartySession.client(info, client));
  }

  Future<void> _joinOnline() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length < kPartyRoomCodeLength) {
      _set(() => _error = 'Il codice ha $kPartyRoomCodeLength lettere');
      return;
    }
    final name = await askName(context, initial: '');
    if (name == null || !mounted) return;
    _set(() {
      _busy = true;
      _error = null;
    });
    final client = PartyClient();
    final err = await client.connectOnline(name: name, code: code);
    if (!mounted) return;
    if (err != null) {
      _set(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    _openGame(PartySession.client(info, client));
  }

  void _openGame(PartySession session) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => PartyGameScreen(session: session)),
    );
  }

  void _showRules() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RulesSheet(info: info)),
      );
}

/// Full-screen rules + tutorial for a game.
class RulesSheet extends StatelessWidget {
  const RulesSheet({super.key, required this.info});

  final GameInfo info;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(info);
    return Scaffold(
      backgroundColor: const Color(0xFF140C1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('Regole · ${info.title}'),
      ),
      body: PartyBackground(
        accent: accent,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            RulesContent(markdown: info.rules, accent: accent),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
