import 'dart:io';

import 'package:party_catalog/party_catalog.dart';
import 'package:party_net/party_net.dart';

/// Online room server for the whole party-game collection.
///
///   PARTY_PORT (default 47850), PARTY_BIND (default 127.0.0.1).
/// Mounted behind nginx at /party, TLS terminated there.
Future<void> main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PARTY_PORT'] ?? '') ??
      kPartyServerPort;
  final bind = Platform.environment['PARTY_BIND'] ?? '127.0.0.1';

  final server = PartyRoomServer(
    games: partyCatalog,
    port: port,
    bindAddress: bind,
  );
  await server.start();
  stdout.writeln('party server on http://$bind:${server.boundPort}'
      '${kPartyPath} — games: ${partyCatalog.keys.join(", ")}');

  Future<void> leave(ProcessSignal sig) async {
    stdout.writeln('$sig: closing ${server.roomCount} rooms');
    await server.stop();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(leave);
  ProcessSignal.sigterm.watch().listen(leave);
}
