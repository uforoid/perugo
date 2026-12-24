import 'package:flutter/material.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

import '../net/session.dart';
import 'game_screen.dart';
import 'home_screen.dart';

/// Finds Perudo hosts on the local network (UDP broadcast) or connects to a
/// manually typed IP address.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final _discovery = DiscoveryService();
  List<FoundHost> _hosts = [];
  bool _connecting = false;
  String? _manual;
  final _ipCtrl = TextEditingController();

  void _onHosts() {
    if (mounted) setState(() => _hosts = _discovery.hosts);
  }

  @override
  void initState() {
    super.initState();
    _discovery.addListener(_onHosts);
    _discovery.start();
  }

  @override
  void dispose() {
    _discovery.removeListener(_onHosts);
    _discovery.dispose();
    _ipCtrl.dispose();
    super.dispose();
  }

  Future<void> _join(String host, int port) async {
    if (_connecting) return;
    final name = await askName(context);
    if (name == null || !mounted) return;
    setState(() {
      _connecting = true;
      _manual = 'Connessione a $host:$port…';
    });
    final client = ClientService();
    final err = await client.connect(host, port: port, name: name);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _connecting = false;
        _manual = err;
      });
      await client.disconnect();
      return;
    }
    setState(() => _connecting = false);
    final session = ClientSession(client);
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(session: session)),
    );
    await client.disconnect();
    session.dispose();
  }

  void _joinManual() {
    final raw = _ipCtrl.text.trim();
    if (raw.isEmpty) return;
    var host = raw;
    var port = kGamePort;
    if (raw.contains(':')) {
      final p = raw.split(':');
      host = p[0];
      port = int.tryParse(p[1]) ?? kGamePort;
    }
    _join(host, port);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cerca partite')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tutti i telefoni devono essere collegati allo stesso hotspot o Wi-Fi.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ipCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'Indirizzo IP dell\'host',
                            hintText: 'es. 192.168.43.1',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _joinManual(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _connecting ? null : _joinManual,
                        child: const Text('Entra'),
                      ),
                    ],
                  ),
                  if (_manual != null && _manual!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (_connecting)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_manual!)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _hosts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(height: 16),
                          Text('Cerco partite sulla rete locale…',
                              style: Theme.of(context).textTheme.bodyMedium),
                          const SizedBox(height: 6),
                          Text(
                            'L\'host deve avere la partita aperta.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _hosts.length,
                      itemBuilder: (_, i) {
                        final h = _hosts[i];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.wifi_tethering),
                            title: Text(h.gameName),
                            subtitle: Text(
                                '${h.host}:${h.port} · ${h.players} giocatori in sala'),
                            trailing: FilledButton(
                              onPressed: _connecting
                                  ? null
                                  : () => _join(h.host, h.port),
                              child: const Text('Entra'),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
