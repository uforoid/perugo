// Runs the PerUgo online room server.
//
//   dart run perudo_net:perudo_server            (defaults: 127.0.0.1:47830)
//   PERUDO_PORT=47830 PERUDO_BIND=127.0.0.1 dart run perudo_net:perudo_server
//
// It is meant to sit behind nginx, which terminates TLS and forwards
// /perudo/ to this port. See docs/ONLINE.md.
import 'dart:async';
import 'dart:io';

import 'package:perudo_net/perudo_net.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final port = int.tryParse(env['PERUDO_PORT'] ?? '') ?? kOnlinePort;
  final bind = env['PERUDO_BIND'] ?? '127.0.0.1';

  final server = RoomServer(port: port, bindAddress: bind);
  try {
    await server.start();
  } on SocketException catch (e) {
    stderr.writeln('Impossibile aprire $bind:$port — ${e.osError?.message}');
    exit(1);
  }
  stdout.writeln('PerUgo room server in ascolto su http://$bind:$port'
      '$kOnlinePath  (health: $kOnlinePath/health)');
  stdout.flush();

  var stopping = false;
  Future<void> shutdown(ProcessSignal sig) async {
    if (stopping) return;
    stopping = true;
    stdout.writeln('$sig ricevuto: chiusura stanza e uscita');
    await server.stop();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(shutdown);
  ProcessSignal.sigterm.watch().listen(shutdown);
}
