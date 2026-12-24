import 'package:flutter/material.dart';

import '../net/session.dart';
import 'game_screen.dart';
import 'join_screen.dart';
import 'online_screen.dart';
import 'party_home_screen.dart';
import 'rules_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.casino, size: 84, color: Colors.amber),
                const SizedBox(height: 12),
                Text('PerUgo',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall),
                const SizedBox(height: 8),
                Text(
                  'Dadi, bluff e sfide. Sullo stesso hotspot senza internet, oppure online con un codice stanza.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 28),
                Text('In locale · hotspot',
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () => _createGame(context),
                  icon: const Icon(Icons.wifi_tethering),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Crea una partita (host)'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const JoinScreen()),
                  ),
                  icon: const Icon(Icons.search),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Cerca partite sulla rete'),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Online · internet',
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OnlineScreen()),
                  ),
                  icon: const Icon(Icons.public),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Gioca online'),
                  ),
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RulesScreen()),
                  ),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Regole di PerUgo'),
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PartyHomeScreen()),
                  ),
                  icon: const Icon(Icons.extension),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Sala giochi · altri 10 giochi'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createGame(BuildContext context) async {
    final name = await askName(context, initial: 'Host');
    if (name == null) return;
    final host = HostService(gameName: 'PerUgo di $name');
    await host.start(hostName: name);
    if (!context.mounted) return;
    final session = HostSession(host);
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(session: session)),
    );
    await host.stop();
    session.dispose();
  }
}

/// Last name used on this device: offered again next time.
String _lastName = '';

/// Asks the player for their name.
Future<String?> askName(BuildContext context, {String initial = ''}) async {
  final ctrl =
      TextEditingController(text: _lastName.isNotEmpty ? _lastName : initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Il tuo nome'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: 14,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'Es. Ugo'),
        onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annulla')),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          child: const Text('Conferma'),
        ),
      ],
    ),
  ).then((v) {
    if (v == null) return null;
    final name = v.isEmpty ? 'Giocatore' : v;
    _lastName = name;
    return name;
  });
}
