import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

import '../net/session.dart';
import 'game_screen.dart';
import 'home_screen.dart';

/// Online play: create a room on the room server (get a 4-letter code) or join
/// one with a code someone sent you. Works from anywhere — no shared hotspot.
class OnlineScreen extends StatefulWidget {
  const OnlineScreen({super.key, this.serverUrl = kOnlineBaseUrl});

  final String serverUrl;

  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  final _codeCtrl = TextEditingController();
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect({String? code}) async {
    if (_busy) return;
    final name = await askName(context);
    if (name == null || !mounted) return;
    setState(() {
      _busy = true;
      _status = code == null
          ? 'Creazione della stanza…'
          : 'Connessione alla stanza $code…';
    });

    final client = ClientService();
    final err = await client.connectOnline(
      baseUrl: widget.serverUrl,
      name: name,
      code: code,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _status = err;
      });
      await client.disconnect();
      return;
    }
    setState(() => _busy = false);
    final session = ClientSession(client);
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(session: session)),
    );
    await client.disconnect();
    session.dispose();
  }

  void _join() {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != kRoomCodeLength) {
      setState(() => _status = 'Il codice è di $kRoomCodeLength lettere');
      return;
    }
    _connect(code: code);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final host = Uri.parse(widget.serverUrl).host;
    return Scaffold(
      appBar: AppBar(title: const Text('Gioca online')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.public, size: 56, color: scheme.primary),
              const SizedBox(height: 8),
              Text(
                'Ogni telefono può essere in un posto diverso: la partita sta su $host.',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: _busy ? null : () => _connect(),
                icon: const Icon(Icons.add_circle_outline),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Crea una stanza online'),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('oppure',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _codeCtrl,
                enabled: !_busy,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                maxLength: kRoomCodeLength,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(letterSpacing: 8),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      RegExp('[${kRoomCodeAlphabet}a-z]')),
                  LengthLimitingTextInputFormatter(kRoomCodeLength),
                ],
                decoration: const InputDecoration(
                  labelText: 'Codice stanza',
                  hintText: 'KQZF',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _join(),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy || _codeCtrl.text.trim().length != kRoomCodeLength
                    ? null
                    : _join,
                icon: const Icon(Icons.login),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Entra nella stanza'),
                ),
              ),
              if (_status != null) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (_busy)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_status!)),
                  ],
                ),
              ],
              const SizedBox(height: 28),
              Text(
                'Serve solo una connessione a internet. Senza internet resta il '
                'gioco in locale sull\'hotspot.',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
