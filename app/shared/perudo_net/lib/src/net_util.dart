import 'dart:io';

/// Returns every non-loopback IPv4 address of this device, e.g. 192.168.43.1.
Future<List<String>> localIPv4s() async {
  final out = <String>[];
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (!a.isLoopback && !a.address.startsWith('169.254.')) {
          out.add(a.address);
        }
      }
    }
  } catch (_) {}
  return out;
}

/// Candidate limited-broadcast addresses for the local subnets.
/// Dart does not expose the netmask, so a /24 is assumed (true for Android and
/// iOS hotspots) plus the global limited broadcast.
Future<List<String>> broadcastTargets({List<String>? extraIps}) async {
  final targets = <String>{'255.255.255.255'};
  final ips = <String>{...await localIPv4s(), ...?extraIps};
  for (final ip in ips) {
    final p = ip.split('.');
    if (p.length == 4) {
      targets.add('${p[0]}.${p[1]}.${p[2]}.255');
    }
  }
  return targets.toList();
}
