// Wire constants for the party-game collection (LAN + online).
//
// Every game shares these: one discovery port, one WebSocket port range, one
// room server. The game id travels in the discovery packet and in the online
// room request, so a phone knows which game it is being invited to.

/// UDP port used to announce and discover a host on the local network.
const int kPartyDiscoveryPort = 47840;

/// First WebSocket port a LAN host tries (walks up if taken).
const int kPartyGamePort = 47841;

/// Local port of the online room server, behind nginx.
const int kPartyServerPort = 47850;

/// Public base URL of the party room server.
///
/// Override at build time:
///   flutter build apk --dart-define=PARTY_SERVER=http://10.0.2.2:47850/party
const String kPartyServerBaseUrl = String.fromEnvironment(
  'PARTY_SERVER',
  defaultValue: 'https://perugo-uforoid.ddns.net/party',
);

/// Path prefix the server is mounted on.
const String kPartyPath = '/party';

/// Development escape hatch: allow a plain `http://` room server. Off by
/// default, so a release build only talks to the online service over TLS.
/// Enable it on the command line together with PARTY_SERVER:
///   --dart-define=PARTY_SERVER=http://10.0.2.2:47850/party
///   --dart-define=ALLOW_INSECURE_ONLINE=true
const bool kAllowInsecureOnline =
    bool.fromEnvironment('ALLOW_INSECURE_ONLINE');

/// Letters used for room codes: no I, O, 0 or 1.
const String kPartyRoomCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ';

const int kPartyRoomCodeLength = 5;

/// Magic prefix of a LAN announcement packet.
const String kPartyMagic = 'PARTY-LAN/1';

String partyAnnouncePayload({
  required String gameId,
  required String host,
  required int port,
  required String name,
  required int players,
  required int maxPlayers,
}) =>
    '$kPartyMagic|$gameId|$host|$port|$name|$players|$maxPlayers';

/// A room advertised on the local network (or found by a probe).
class PartyAnnouncement {
  const PartyAnnouncement({
    required this.gameId,
    required this.host,
    required this.port,
    required this.name,
    required this.players,
    required this.maxPlayers,
  });

  final String gameId;
  final String host;
  final int port;
  final String name;
  final int players;
  final int maxPlayers;

  bool get isFull => players >= maxPlayers;

  static PartyAnnouncement? parse(String raw) {
    final p = raw.split('|');
    if (p.length < 7 || p[0] != kPartyMagic) return null;
    final port = int.tryParse(p[3]);
    final players = int.tryParse(p[5]);
    final maxPlayers = int.tryParse(p[6]);
    if (port == null || players == null || maxPlayers == null) return null;
    return PartyAnnouncement(
      gameId: p[1],
      host: p[2],
      port: port,
      name: p[4],
      players: players,
      maxPlayers: maxPlayers,
    );
  }
}
