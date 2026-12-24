// Shared protocol constants + JSON helpers for the Perudo LAN game.

/// UDP port used to announce and discover a host on the local network.
const int kDiscoveryPort = 47820;

/// WebSocket port the host listens on.
const int kGamePort = 47821;

/// Local port of the online room server (behind nginx).
const int kOnlinePort = 47830;

/// Public base URL of the online room server (LAN-independent play).
///
/// Override at build time for a different server or a local test build:
///   flutter build apk --dart-define=PERUDO_SERVER=http://10.0.2.2:47830/perudo
const String kOnlineBaseUrl = String.fromEnvironment(
  'PERUDO_SERVER',
  defaultValue: 'https://perugo-uforoid.ddns.net/perudo',
);

/// Path prefix the room server is mounted on.
const String kOnlinePath = '/perudo';

/// Letters used for room codes: no I, O, 0 or 1, so a code read aloud or
/// copied by hand stays unambiguous.
const String kRoomCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ';

/// Length of a room code.
const int kRoomCodeLength = 4;

/// Magic string that identifies a Perudo announcement packet.
const String kMagic = 'PERUDO-LAN/1';

/// Builds the UDP announcement payload.
String announcePayload(
        {required String host,
        required int port,
        required String gameName,
        required int players}) =>
    '$kMagic|$host|$port|$gameName|$players';

/// Parsed announcement.
class Announcement {
  final String host;
  final int port;
  final String gameName;
  final int players;

  const Announcement({
    required this.host,
    required this.port,
    required this.gameName,
    required this.players,
  });

  static Announcement? parse(String raw) {
    final parts = raw.split('|');
    if (parts.length < 5 || parts[0] != kMagic) return null;
    final port = int.tryParse(parts[2]);
    final players = int.tryParse(parts[4]);
    if (port == null || players == null) return null;
    return Announcement(
      host: parts[1],
      port: port,
      gameName: parts[3],
      players: players,
    );
  }
}
