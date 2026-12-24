import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// Nomi italiani dei ruoli, per il testo mostrato a schermo.
const Map<String, String> avalonNomi = {
  'merlino': 'Merlino',
  'percival': 'Percival',
  'fedele': 'Fedele di Artù',
  'assassino': 'Assassino',
  'morgana': 'Morgana',
  'mordred': 'Mordred',
  'oberon': 'Oberon',
};

/// Ruoli che fanno parte del campo del Male.
const Set<String> avalonMalvagi = {
  'assassino',
  'morgana',
  'mordred',
  'oberon',
};

/// The Resistance: Avalon — missioni, voti e ruoli nascosti.
///
/// I Buoni devono far riuscire 3 missioni su 5; i Malvagi ne devono far
/// fallire 3, oppure far rifiutare 5 proposte di fila. Se i Buoni arrivano a 3
/// missioni riuscite, all'Assassino resta un ultimo colpo: se indovina Merlino
/// vincono comunque i Malvagi.
class AvalonGame extends PartyGame {
  AvalonGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'avalon', seats: seats, rng: rng);

  // -------------------------------------------------------------- costanti ---

  /// Missioni riuscite che fanno vincere i Buoni (e fallite che fanno vincere
  /// i Malvagi).
  static const int missioniPerVincere = 3;

  /// Proposte rifiutate di fila che fanno vincere subito i Malvagi.
  static const int rifiutiPerPerdere = 5;

  /// Quante missioni si giocano in tutto.
  static const int missioniTotali = 5;

  /// Ruoli in gioco, per numero di giocatori.
  static List<String> ruoliPer(int giocatori) {
    const cinque = ['merlino', 'assassino', 'percival', 'fedele', 'fedele'];
    const sei = [...cinque, 'morgana'];
    const sette = [...sei, 'mordred'];
    const otto = [...sette, 'oberon'];
    switch (giocatori) {
      case 5:
        return cinque;
      case 6:
        return sei;
      case 7:
        return sette;
      case 8:
        return otto;
      default:
        if (giocatori < 5) return cinque;
        // 9 e 10 giocatori: il set di 8 più Fedeli.
        return [...otto, for (var i = 0; i < giocatori - otto.length; i++) 'fedele'];
    }
  }

  /// Dimensione della squadra per ognuna delle 5 missioni.
  static List<int> tagliePer(int giocatori) {
    switch (giocatori) {
      case 5:
        return const [2, 3, 2, 3, 3];
      case 6:
        return const [2, 3, 4, 3, 4];
      case 7:
        return const [2, 3, 3, 4, 4];
      case 8:
        return const [3, 4, 4, 5, 5];
      case 9:
        return const [3, 4, 4, 5, 5];
      case 10:
        return const [3, 4, 5, 5, 5];
      default:
        if (giocatori < 5) return const [2, 3, 2, 3, 3];
        return const [3, 4, 5, 5, 5];
    }
  }

  // ----------------------------------------------------------------- stato ---

  /// Sotto-fase: 'proposta', 'voto', 'missione', 'assassino', 'over'.
  String sub = 'proposta';

  /// Ruolo di ogni giocatore (per seat id).
  final Map<String, String> ruoli = {};

  /// Taglia della squadra per ciascuna delle 5 missioni.
  List<int> taglie = const [];

  /// Esiti delle missioni già giocate, in ordine.
  final List<Map<String, dynamic>> missioni = [];

  /// Chi ha il comando adesso (il capo che propone la squadra).
  String? capo;

  /// Quante missioni sono già state decise (indice della missione in corso).
  int missione = 0;

  /// Proposte rifiutate di fila in questa missione.
  int rifiuti = 0;

  /// La squadra proposta dal capo (pubblica durante voto e missione).
  List<String>? squadra;

  /// Voti sulla proposta: pubblici, come nel gioco vero.
  final Map<String, bool> voti = {};

  /// Chi ha già mandato la scelta della missione (segreta).
  final Map<String, bool> votiMissione = {};

  /// Chi ha colpito l'Assassino, quando la partita è decisa.
  String? bersaglio;

  String? vincitore;
  String? motivo;

  /// Ultimi avvenimenti, in italiano, per il registro a schermo.
  final List<String> log = [];

  @override
  String get title => 'The Resistance: Avalon';

  @override
  int get minPlayers => 5;

  @override
  int get maxPlayers => 10;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  /// Taglia della squadra della missione in corso.
  int get dimensione {
    if (taglie.isEmpty) return 0;
    final i = missione < taglie.length ? missione : taglie.length - 1;
    return taglie[i];
  }

  int get _riuscite =>
      missioni.where((m) => m['esito'] == 'riuscita').length;

  int get _fallite => missioni.where((m) => m['esito'] == 'fallita').length;

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'proposta';
    ruoli.clear();
    missioni.clear();
    log.clear();
    voti.clear();
    votiMissione.clear();
    squadra = null;
    bersaglio = null;
    vincitore = null;
    motivo = null;
    rifiuti = 0;
    missione = 0;
    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }
    taglie = tagliePer(seats.length);
    final mazzo = ruoliPer(seats.length).toList()..shuffle(rng);
    for (var i = 0; i < seats.length; i++) {
      ruoli[seats[i].id] = i < mazzo.length ? mazzo[i] : 'fedele';
    }
    capo = seats.isEmpty ? null : seats.first.id;
    _nota('Missione 1: il comando va a ${_nome(capo)}.');
  }

  // --------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    switch (name) {
      case 'proposta':
        return _proposta(playerId, args['squadra']);
      case 'voto':
        return _voto(playerId, args['si']);
      case 'missione':
        return _missione(playerId, args['fallisci']);
      case 'assassina':
        return _assassina(playerId, args['bersaglio']);
      default:
        return 'Azione sconosciuta';
    }
  }

  String? _proposta(String playerId, dynamic raw) {
    if (sub != 'proposta') return 'Non è il momento di proporre la squadra';
    if (playerId != capo) return 'Solo il capo può proporre la squadra';
    if (raw is! List) return 'Scegli i giocatori della squadra';
    final ids = raw.map((e) => '$e').toList(growable: false);
    final attesa = dimensione;
    if (ids.length != attesa) {
      return 'La squadra deve avere esattamente $attesa giocatori';
    }
    final visti = <String>{};
    for (final id in ids) {
      final s = seat(id);
      if (s == null) return 'Giocatore non valido';
      if (s.out) return '${s.name} non è più in gioco';
      if (!visti.add(id)) return 'Giocatore ripetuto nella squadra';
    }
    squadra = ids;
    voti.clear();
    sub = 'voto';
    _nota('${_nome(playerId)} propone: ${ids.map(_nome).join(', ')}.');
    return null;
  }

  String? _voto(String playerId, dynamic raw) {
    if (sub != 'voto') return 'Non c\'è una proposta da votare';
    final s = seat(playerId);
    if (s == null) return 'Giocatore non valido';
    if (s.out) return 'Non sei più in gioco';
    if (raw is! bool) return 'Voto non valido';
    if (voti.containsKey(playerId)) return 'Hai già votato';
    voti[playerId] = raw;
    _forseChiudiVoto();
    return null;
  }

  String? _missione(String playerId, dynamic raw) {
    if (sub != 'missione') return 'Non è il momento della missione';
    final team = squadra ?? const <String>[];
    if (!team.contains(playerId)) return 'Non fai parte di questa squadra';
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (raw is! bool) return 'Scelta non valida';
    if (votiMissione.containsKey(playerId)) return 'Hai già scelto';
    if (raw && !avalonMalvagi.contains(ruoli[playerId])) {
      return 'I giocatori buoni non possono far fallire la missione';
    }
    votiMissione[playerId] = raw;
    _forseChiudiMissione();
    return null;
  }

  String? _assassina(String playerId, dynamic raw) {
    if (sub != 'assassino') return 'Non è il momento dell\'Assassino';
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (playerId != _tiratore) {
      return 'Solo l\'Assassino può colpire';
    }
    final tgt = raw == null ? null : '$raw';
    if (tgt == null || tgt.isEmpty) return 'Scegli un bersaglio';
    final s = seat(tgt);
    if (s == null) return 'Bersaglio non valido';
    if (s.out) return '${s.name} non è più in gioco';
    bersaglio = tgt;
    if (ruoli[tgt] == 'merlino') {
      _fine('malvagi', 'L\'Assassino ha trovato Merlino');
    } else {
      _fine('buoni', 'L\'Assassino ha sbagliato bersaglio');
    }
    return null;
  }

  // ---------------------------------------------------------- seat lifecycle ---

  /// Un telefono è sparito per sempre: nessuna fase deve restare in attesa di
  /// un seat che non c'è più.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null || s.out) return;
    super.eliminate(playerId);
    if (phase != PartyPhase.playing) return;
    _nota('${s.name} lascia il tavolo.');
    switch (sub) {
      case 'proposta':
        // Il comando non può restare a un seat vuoto.
        if (playerId == capo) {
          capo = _prossimo(capo);
          _nota('Il comando passa a ${_nome(capo)}.');
        }
        break;
      case 'voto':
        _forseChiudiVoto();
        break;
      case 'missione':
        _forseChiudiMissione();
        break;
      case 'assassino':
        _controllaAssassino();
        break;
      default:
        break;
    }
  }

  /// Chi ha in mano l'ultimo colpo: l'Assassino, se è ancora al tavolo.
  ///
  /// Le regole (lib/rules.dart) dicono che ai Malvagi resta «un ultimo colpo»:
  /// se l'Assassino ha lasciato il tavolo il colpo passa a un altro
  /// Malvagio ancora in gioco, invece di far vincere i Buoni per un tavolo vuoto.
  /// Restituisce null quando non c'è più nessun malvagio vivo: in quel caso il
  /// colpo non si può sparare e i Buoni vincono.
  String? get _tiratore {
    final assassino = ruoli.entries
        .where((e) => e.value == 'assassino')
        .map((e) => e.key)
        .toList(growable: false);
    for (final id in assassino) {
      if (!(seat(id)?.out ?? true)) return id;
    }
    for (final s in seats) {
      if (s.out) continue;
      if (avalonMalvagi.contains(ruoli[s.id])) return s.id;
    }
    return null;
  }

  /// Nessun malvagio vivo: l'ultimo colpo non si può sparare, vincono i Buoni.
  void _controllaAssassino() {
    if (sub != 'assassino') return;
    if (_tiratore != null) return;
    _fine('buoni', 'Nessun Malvagio è rimasto per il colpo finale');
  }

  // ------------------------------------------------------------- internals ---

  /// Chiude il voto appena tutti i seat ancora in gioco hanno votato.
  void _forseChiudiVoto() {
    if (sub != 'voto') return;
    if (active.every((e) => voti.containsKey(e.id))) _chiudiVoto();
  }

  /// Chiude la missione appena tutti i membri ancora in gioco hanno scelto:
  /// i membri usciti dal tavolo non contano più.
  void _forseChiudiMissione() {
    if (sub != 'missione') return;
    final attesi = (squadra ?? const <String>[])
        .where((id) => !(seat(id)?.out ?? true));
    if (attesi.every(votiMissione.containsKey)) _chiudiMissione();
  }

  void _chiudiVoto() {
    final si = voti.values.where((v) => v).length;
    final no = voti.length - si;
    // Maggioranza stretta: un pareggio è un rifiuto.
    if (si > no) {
      _nota('Proposta approvata $si a $no.');
      votiMissione.clear();
      sub = 'missione';
      return;
    }
    rifiuti++;
    _nota('Proposta respinta $si a $no.');
    if (rifiuti >= rifiutiPerPerdere) {
      _fine('malvagi', '$rifiutiPerPerdere proposte rifiutate di fila');
      return;
    }
    squadra = null;
    capo = _prossimo(capo);
    sub = 'proposta';
    _nota('Il comando passa a ${_nome(capo)}.');
  }

  void _chiudiMissione() {
    // Regola ufficiale: con 7 o più giocatori la quarta missione (indice 3,
    // l'unica con la taglia piena) richiede due carte fallimento.
    final fallimenti = votiMissione.values.where((v) => v).length;
    final serveDue = missione == 3 && seats.length >= 7;
    final fallita = serveDue ? fallimenti >= 2 : fallimenti >= 1;
    missioni.add({
      'missione': missione + 1,
      'esito': fallita ? 'fallita' : 'riuscita',
      'squadra': (squadra ?? const <String>[]).toList(growable: false),
    });
    _nota('Missione ${missione + 1} ${fallita ? 'fallita' : 'riuscita'}.');
    missione++;
    rifiuti = 0;
    votiMissione.clear();
    squadra = null;
    voti.clear();

    if (_fallite >= missioniPerVincere) {
      _fine('malvagi', 'Tre missioni fallite');
      return;
    }
    if (_riuscite >= missioniPerVincere) {
      if (_tiratore != null) {
        sub = 'assassino';
        _nota('Tre missioni riuscite: all\'Assassino resta un ultimo colpo.');
      } else {
        // Nessun malvagio può sparare: il colpo finale non esiste più.
        _fine('buoni', 'Tre missioni riuscite');
      }
      return;
    }
    capo = _prossimo(capo);
    sub = 'proposta';
    _nota('Missione ${missione + 1}: il comando va a ${_nome(capo)}.');
  }

  void _fine(String vinc, String perche) {
    vincitore = vinc;
    motivo = perche;
    sub = 'over';
    phase = PartyPhase.over;
    _nota(vinc == 'buoni'
        ? 'Vincono i Buoni: $perche.'
        : 'Vincono i Malvagi: $perche.');
  }

  /// Il prossimo seat attivo dopo [da], girando intorno al tavolo.
  String? _prossimo(String? da) {
    final vivi = active;
    if (vivi.isEmpty) return da;
    if (seats.isEmpty) return da;
    final i = seats.indexWhere((s) => s.id == da);
    final start = i < 0 ? 0 : i;
    for (var k = 1; k <= seats.length; k++) {
      final s = seats[(start + k) % seats.length];
      if (!s.out) return s.id;
    }
    return da;
  }

  void _nota(String testo) {
    log.add(testo);
    while (log.length > 12) {
      log.removeAt(0);
    }
  }

  String _nome(String? id) => seat(id ?? '')?.name ?? 'Giocatore';

  /// I seat malvagi che [playerId] può riconoscere.
  List<String> _malvagiPer(String playerId) {
    final mio = ruoli[playerId];
    final out = <String>[];
    if (mio == 'merlino') {
      // Merlino vede tutti i malvagi tranne Mordred.
      for (final s in seats) {
        final r = ruoli[s.id];
        if (r == null || !avalonMalvagi.contains(r)) continue;
        if (r == 'mordred') continue;
        out.add(s.id);
      }
      return out;
    }
    if (mio == null || !avalonMalvagi.contains(mio)) return out;
    // I malvagi si riconoscono fra loro, ma Oberon non è visto da nessuno.
    if (mio == 'oberon') return out;
    for (final s in seats) {
      if (s.id == playerId) continue;
      final r = ruoli[s.id];
      if (r == null || !avalonMalvagi.contains(r)) continue;
      if (r == 'oberon') continue;
      out.add(s.id);
    }
    return out;
  }

  // ----------------------------------------------------------------- viste ---

  @override
  Map<String, dynamic> publicView() {
    final players = seats.map((s) {
      return {
        'id': s.id,
        'name': s.name,
        'connected': s.connected,
        'out': s.out,
      };
    }).toList(growable: false);

    return {
      'sub': sub,
      'missione': missione + 1,
      'missioniTotali': missioniTotali,
      'missioniPerVincere': missioniPerVincere,
      'rifiutiPerPerdere': rifiutiPerPerdere,
      'taglie': taglie.toList(growable: false),
      'dimensione': dimensione,
      'capo': capo,
      'rifiuti': rifiuti,
      'squadra': squadra?.toList(growable: false),
      'voti': {for (final e in voti.entries) e.key: e.value},
      'risultati': missioni
          .map((m) => {
                'missione': m['missione'],
                'esito': m['esito'],
                'squadra': m['squadra'],
              })
          .toList(growable: false),
      'bersaglio': bersaglio,
      'players': players,
      'log': log.length <= 4
          ? log.toList(growable: false)
          : log.sublist(log.length - 4),
      'result': phase == PartyPhase.over ? _risultato() : null,
    };
  }

  Map<String, dynamic> _risultato() => {
        'vincitore': vincitore,
        'motivo': motivo,
        'ruoli': [
          for (final s in seats)
            {'seat': s.id, 'nome': s.name, 'ruolo': ruoli[s.id]},
        ],
      };

  @override
  Map<String, dynamic> privateView(String playerId) {
    final mio = ruoli[playerId];
    final view = <String, dynamic>{
      'ruolo': mio,
      'nome': avalonNomi[mio] ?? '',
    };
    if (mio == 'merlino') {
      view['vedi'] = _malvagiPer(playerId);
    } else if (mio == 'percival') {
      // Percival vede Merlino e Morgana, senza sapere chi è chi.
      final candidati = <String>[];
      for (final s in seats) {
        final r = ruoli[s.id];
        if (r == 'merlino' || r == 'morgana') candidati.add(s.id);
      }
      view['candidati'] = candidati;
    } else if (mio != null && avalonMalvagi.contains(mio)) {
      view['complici'] = _malvagiPer(playerId);
    }
    return view;
  }
}
