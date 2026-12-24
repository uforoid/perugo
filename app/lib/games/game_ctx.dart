import 'package:flutter/material.dart';
import 'package:party_engine/party_engine.dart';

/// Everything a game view needs to draw itself and to act.
///
/// Views are pure functions of [view]: the host (LAN phone or room server) is
/// the only authority, so the UI never keeps game state of its own.
class GameCtx {
  GameCtx({
    required this.info,
    required this.view,
    required this.myId,
    required this.ownerId,
    required this.onIntent,
    required this.onStart,
    required this.onRestart,
    this.lastError,
    this.roomCode,
    this.isHostPhone = false,
  });

  final GameInfo info;

  /// Full server view for this phone:
  /// {gameId, phase, phaseName, you, seats, public, me, minPlayers, maxPlayers,
  ///  canStart, canJoin}
  final Map<String, dynamic> view;

  final String myId;
  final String? ownerId;

  final void Function(String name, [Map<String, dynamic>? args]) onIntent;
  final VoidCallback onStart;
  final VoidCallback onRestart;

  final String? lastError;
  final String? roomCode;
  final bool isHostPhone;

  Map<String, dynamic> get pub =>
      (view['public'] as Map?)?.cast<String, dynamic>() ?? const {};
  Map<String, dynamic> get me =>
      (view['me'] as Map?)?.cast<String, dynamic>() ?? const {};

  List<Map<String, dynamic>> get seats => ((view['seats'] as List?) ?? const [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList(growable: false);

  String get phase => '${view['phase'] ?? 'lobby'}';
  String get phaseName => '${view['phaseName'] ?? phase}';
  bool get isOver => phase == 'over';
  bool get canStart => view['canStart'] == true;

  /// In an online room only the phone that opened it may start; the LAN host
  /// phone always may.
  bool get mayStart =>
      canStart && (isHostPhone || ownerId == null || ownerId == myId);

  bool isMe(String? id) => id != null && id == myId;

  bool isTurn(String? id) => id != null && pub['turn'] == id;

  Map<String, dynamic>? seatOf(String? id) {
    for (final s in seats) {
      if (s['id'] == id) return s;
    }
    return null;
  }

  String nameOf(String? id) => '${seatOf(id)?['name'] ?? 'Giocatore'}';

  /// Seats in turn order starting from the player after [after].
  List<Map<String, dynamic>> seatsAfter(String? after) {
    final list = seats.toList();
    if (list.isEmpty) return list;
    var i = list.indexWhere((s) => s['id'] == after);
    if (i < 0) return list;
    return [...list.sublist(i + 1), ...list.sublist(0, i + 1)];
  }
}
