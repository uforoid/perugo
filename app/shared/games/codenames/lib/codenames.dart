import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// Mazzo di sostantivi comuni italiani da cui si pescano le 25 parole della
/// griglia. Deve restare sopra le 80 voci e senza ripetizioni.
const List<String> codenamesParole = [
  'casa', 'cane', 'luna', 'mare', 'sole', 'gatto', 'tavolo', 'sedia',
  'libro', 'penna', 'matita', 'finestra', 'porta', 'giardino', 'albero',
  'fiore', 'fiume', 'monte', 'neve', 'pioggia', 'vento', 'nuvola', 'stella',
  'cielo', 'terra', 'fuoco', 'acqua', 'pane', 'vino', 'latte', 'formaggio',
  'mela', 'pera', 'limone', 'arancia', 'fragola', 'ciliegia', 'patata',
  'carota', 'cipolla', 'pomodoro', 'pasta', 'riso', 'pesce', 'pollo',
  'mucca', 'cavallo', 'pecora', 'maiale', 'coniglio', 'volpe', 'lupo', 'orso',
  'leone', 'tigre', 'elefante', 'scimmia', 'serpente', 'rana', 'ape',
  'farfalla', 'formica', 'ragno', 'uccello', 'aquila', 'gufo', 'pappagallo',
  'balena', 'squalo', 'delfino', 'barca', 'nave', 'treno', 'aereo', 'auto',
  'bicicletta', 'camion', 'ruota', 'strada', 'ponte', 'torre', 'castello',
  'chiesa', 'scuola', 'ospedale', 'museo', 'teatro', 'cinema', 'ristorante',
  'letto', 'cuscino', 'coperta', 'armadio', 'specchio', 'orologio', 'chiave',
  'forbici', 'martello', 'chiodo', 'scarpa', 'cappello', 'guanto', 'sciarpa',
  'camicia', 'bottiglia', 'bicchiere', 'piatto', 'forchetta', 'cucchiaio',
  'coltello', 'padella', 'forno', 'frigorifero', 'telefono', 'radio',
  'televisione', 'computer', 'lampada', 'candela', 'ombrello', 'valigia',
  'denaro', 'moneta', 'regalo', 'festa', 'musica', 'chitarra', 'tamburo',
  'flauto', 'pallone', 'sci', 'nebbia', 'sabbia', 'deserto', 'isola', 'vulcano',
];

/// Colori della chiave. La squadra di partenza sono i blu.
const String codenamesBlu = 'blu';
const String codenamesRosso = 'rosso';
const String codenamesNeutro = 'neutro';
const String codenamesAssassino = 'assassino';

/// Carte in griglia: 5x5, indice = riga * 5 + colonna.
const int codenamesCarte = 25;

/// Longest clue word the captain may send. It is echoed to every phone, so it
/// needs a hard cap.
const int codenamesParolaMax = 40;

/// Quante parole ha in dotazione ogni squadra.
const int codenamesParoleBlu = 9;
const int codenamesParoleRosso = 8;
const int codenamesNeutroCount = 7;

/// Codenames — due squadre, una griglia di 25 parole e una chiave segreta.
///
/// I giocatori si dividono in due squadre per ordine di seduta: la prima metà
/// è **blu**, la seconda **rosso**. Il primo seat di ogni squadra è il
/// **capitano** (spymaster) e vede tutta la chiave; gli altri sono **agenti**.
/// Il capitano di turno dà un indizio (una parola, un numero) e i suoi agenti
/// provano a indovinare: si scoprono fino a `numero + 1` carte. Chi scopre
/// tutte le proprie parole vince; chi scopre l'assassino perde all'istante.
class CodenamesGame extends PartyGame {
  CodenamesGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'codenames', seats: seats, rng: rng);

  /// Sotto-fase: 'turno', 'indovinare', 'over'.
  String sub = 'turno';

  /// Le 25 parole in griglia (indice = riga * 5 + colonna).
  final List<String> parole = [];

  /// La chiave: 25 colori, nello stesso ordine delle parole.
  final List<String> chiave = [];

  /// Carte già scoperte.
  final List<bool> scoperte = List<bool>.filled(codenamesCarte, false);

  /// Squadra di ogni seat: 'blu' o 'rosso'.
  final Map<String, String> squadra = {};

  /// Ruolo di ogni seat: 'capitano' o 'agente'.
  final Map<String, String> ruolo = {};

  /// Il seat id del capitano di ogni squadra.
  final Map<String, String> capitani = {};

  /// La squadra di turno.
  String squadraAttiva = codenamesBlu;

  /// L'indizio in corso (pubblico: lo vedono tutti).
  String? indizioParola;
  int indizioNumero = 0;

  /// Tentativi di parola ancora a disposizione in questo turno.
  int tentativiRimasti = 0;

  /// Tentativi totali concessi dall'ultimo indizio (`numero + 1`).
  int tentativiTotali = 0;

  /// Esito della partita, quando è finita.
  Map<String, dynamic>? risultato;

  @override
  String get title => 'Codenames';

  @override
  int get minPlayers => 4;

  @override
  int get maxPlayers => 8;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  /// Il capitano della squadra di turno.
  String? get capitanoDiTurno => capitani[squadraAttiva];

  String get squadraAvversaria =>
      squadraAttiva == codenamesBlu ? codenamesRosso : codenamesBlu;

  /// Seat id che compongono una squadra.
  List<String> membriDi(String squadraId) => seats
      .where((s) => squadra[s.id] == squadraId)
      .map((s) => s.id)
      .toList(growable: false);

  /// Quante parole di quel colore restano da scoprire.
  int rimasteDi(String colore) {
    var n = 0;
    for (var i = 0; i < chiave.length; i++) {
      if (chiave[i] == colore && !scoperte[i]) n++;
    }
    return n;
  }

  /// Quante parole in dotazione ha una squadra (9 blu, 8 rosso).
  int totaliDi(String colore) {
    if (colore == codenamesBlu) return codenamesParoleBlu;
    if (colore == codenamesRosso) return codenamesParoleRosso;
    return 0;
  }

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    parole.clear();
    chiave.clear();
    for (var i = 0; i < codenamesCarte; i++) {
      scoperte[i] = false;
    }
    squadra.clear();
    ruolo.clear();
    capitani.clear();
    indizioParola = null;
    indizioNumero = 0;
    tentativiRimasti = 0;
    tentativiTotali = 0;
    risultato = null;
    squadraAttiva = codenamesBlu;
    sub = 'turno';
    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }
    // Servono almeno due giocatori, altrimenti non esistono due squadre e
    // quindi due capitani: la partita non parte.
    if (seats.length < 2) {
      phase = PartyPhase.lobby;
      return;
    }
    phase = PartyPhase.playing;

    // Squadre per ordine di seduta: la prima metà è blu, la seconda rossa.
    // Con un numero dispari di giocatori i blu restano in inferiorità.
    final meta = seats.length ~/ 2;
    final blu = seats.take(meta).toList(growable: false);
    final rosso = seats.skip(meta).toList(growable: false);
    for (final s in blu) {
      squadra[s.id] = codenamesBlu;
    }
    for (final s in rosso) {
      squadra[s.id] = codenamesRosso;
    }
    // Il primo seat di ogni squadra fa il capitano.
    if (blu.isNotEmpty) {
      ruolo[blu.first.id] = 'capitano';
      capitani[codenamesBlu] = blu.first.id;
      for (final s in blu.skip(1)) {
        ruolo[s.id] = 'agente';
      }
    }
    if (rosso.isNotEmpty) {
      ruolo[rosso.first.id] = 'capitano';
      capitani[codenamesRosso] = rosso.first.id;
      for (final s in rosso.skip(1)) {
        ruolo[s.id] = 'agente';
      }
    }

    // 25 parole diverse, pescate a caso.
    final mazzo = codenamesParole.toList()..shuffle(rng);
    parole.addAll(mazzo.take(codenamesCarte));

    // La chiave: 9 blu, 8 rossi, 7 neutri, 1 assassino, mescolata.
    final k = <String>[
      for (var i = 0; i < codenamesParoleBlu; i++) codenamesBlu,
      for (var i = 0; i < codenamesParoleRosso; i++) codenamesRosso,
      for (var i = 0; i < codenamesNeutroCount; i++) codenamesNeutro,
      codenamesAssassino,
    ]..shuffle(rng);
    chiave.addAll(k);
  }

  // --------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    final s = seat(playerId);
    if (s != null && s.out) return 'Sei fuori dalla partita';
    switch (name) {
      case 'indizio':
        return _indizio(playerId, args);
      case 'scegli':
        return _scegli(playerId, args['indice']);
      case 'ferma':
        return _ferma(playerId);
      default:
        return 'Azione sconosciuta';
    }
  }

  String? _indizio(String playerId, Map<String, dynamic> args) {
    if (sub == 'indovinare') return 'L\'indizio è già stato dato';
    if (sub != 'turno') return 'Non è il momento di dare un indizio';
    // If the captain of the team on turn is gone, a live team-mate takes over
    // instead of leaving the whole table waiting for a phone that never comes
    // back.
    _assicuraCapitano(squadraAttiva);
    if (squadra[playerId] == null) return 'Giocatore non valido';
    if (playerId != capitani[squadraAttiva]) {
      return 'Solo il capitano può dare l\'indizio';
    }
    final parola = '${args['parola'] ?? ''}'.trim();
    if (parola.isEmpty) return 'Scrivi una parola per l\'indizio';
    if (parola.length > codenamesParolaMax) {
      return 'La parola dell\'indizio è troppo lunga '
          '(massimo $codenamesParolaMax caratteri)';
    }
    final numero = _numero(args['numero']);
    if (numero == null) return 'Numero non valido';
    if (numero < 1) return 'Il numero deve essere almeno 1';
    final restanti = rimasteDi(squadraAttiva);
    if (numero > restanti) {
      return 'Il numero non può superare le carte che restano alla tua squadra '
          '(massimo $restanti)';
    }
    indizioParola = parola;
    indizioNumero = numero;
    tentativiTotali = numero + 1;
    tentativiRimasti = numero + 1;
    sub = 'indovinare';
    return null;
  }

  String? _scegli(String playerId, dynamic rawIndice) {
    if (sub == 'turno') return 'Prima il capitano deve dare l\'indizio';
    if (sub != 'indovinare') return 'Non è il momento di indovinare';
    final mia = squadra[playerId];
    if (mia == null) return 'Giocatore non valido';
    if (mia != squadraAttiva) return 'Non è il turno della tua squadra';
    final i = _numero(rawIndice);
    if (i == null || i < 0 || i >= codenamesCarte) return 'Carta non valida';
    if (scoperte[i]) return 'Carta già scoperta';

    scoperte[i] = true;
    if (tentativiRimasti > 0) tentativiRimasti--;
    final colore = chiave[i];
    final avversaria = squadraAvversaria;

    if (colore == codenamesAssassino) {
      _fine(avversaria,
          'La squadra ${_nomeSquadra(squadraAttiva)} ha scoperto l\'assassino');
      return null;
    }
    if (colore == squadraAttiva) {
      if (rimasteDi(squadraAttiva) == 0) {
        _fine(
            squadraAttiva,
            'La squadra ${_nomeSquadra(squadraAttiva)} ha trovato tutte le sue '
                'parole');
        return null;
      }
      // La carta era giusta: si continua finché restano tentativi.
      if (tentativiRimasti <= 0) _cambiaTurno();
      return null;
    }
    if (colore == avversaria) {
      // Carta dell'altra squadra: la guadagna l'avversario e il turno passa.
      if (rimasteDi(avversaria) == 0) {
        _fine(
            avversaria,
            'La squadra ${_nomeSquadra(avversaria)} ha trovato tutte le sue '
                'parole');
        return null;
      }
      _cambiaTurno();
      return null;
    }
    // Neutra: si scopre e il turno finisce.
    _cambiaTurno();
    return null;
  }

  String? _ferma(String playerId) {
    if (sub == 'turno') return 'Non c\'è un turno da fermare';
    if (sub != 'indovinare') return 'Non è il momento di fermarsi';
    final mia = squadra[playerId];
    if (mia == null) return 'Giocatore non valido';
    if (mia != squadraAttiva) return 'Solo la squadra di turno può fermarsi';
    _cambiaTurno();
    return null;
  }

  // ------------------------------------------------------------- internals ---

  /// Live seats of a team.
  List<PartySeat> _viviDi(String squadraId) => seats
      .where((s) => squadra[s.id] == squadraId && !s.out)
      .toList(growable: false);

  /// Keeps a team's captain on a live seat: if the captain dropped out, the
  /// first live team-mate is promoted, so the team can always give a clue and
  /// the view still shows a captain.
  void _assicuraCapitano(String squadraId) {
    final attuale = capitani[squadraId];
    final cap = attuale == null ? null : seat(attuale);
    if (cap != null && !cap.out) return;
    final vivi = _viviDi(squadraId);
    if (vivi.isEmpty) return;
    final nuovo = vivi.first;
    for (final s in seats.where((s) => squadra[s.id] == squadraId)) {
      ruolo[s.id] = s.id == nuovo.id ? 'capitano' : 'agente';
    }
    capitani[squadraId] = nuovo.id;
  }

  /// A seat dropped out: re-elect the captains and, if the team on turn has no
  /// live player left, hand the turn to the other team.
  @override
  void eliminate(String playerId) {
    if (seat(playerId) == null) return;
    super.eliminate(playerId);
    if (phase != PartyPhase.playing) return;
    _assicuraCapitano(codenamesBlu);
    _assicuraCapitano(codenamesRosso);
    if (_viviDi(squadraAttiva).isEmpty && _viviDi(squadraAvversaria).isNotEmpty) {
      _cambiaTurno();
    }
  }

  void _cambiaTurno() {
    squadraAttiva = squadraAvversaria;
    sub = 'turno';
    indizioParola = null;
    indizioNumero = 0;
    tentativiRimasti = 0;
    tentativiTotali = 0;
    _assicuraCapitano(squadraAttiva);
  }

  void _fine(String vincitore, String motivo) {
    risultato = {'vincitore': vincitore, 'motivo': motivo};
    sub = 'over';
    phase = PartyPhase.over;
    indizioParola = null;
    indizioNumero = 0;
    tentativiRimasti = 0;
    tentativiTotali = 0;
  }

  int? _numero(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) {
      if (!raw.isFinite) return null;
      return raw == raw.truncateToDouble() ? raw.toInt() : null;
    }
    final s = '$raw'.trim();
    final i = int.tryParse(s);
    if (i != null) return i;
    final d = double.tryParse(s);
    if (d == null || !d.isFinite || d != d.truncateToDouble()) return null;
    return d.toInt();
  }

  String _nomeSquadra(String colore) =>
      colore == codenamesBlu ? 'Blu' : 'Rosso';

  // ----------------------------------------------------------------- viste ---

  @override
  Map<String, dynamic> publicView() {
    final finita = phase == PartyPhase.over;
    final players = seats.map((s) {
      return {
        'id': s.id,
        'name': s.name,
        'connected': s.connected,
        'out': s.out,
        'squadra': squadra[s.id],
        'ruolo': ruolo[s.id],
      };
    }).toList(growable: false);

    return {
      'sub': sub,
      'squadraAttiva': squadraAttiva,
      'squadre': {
        codenamesBlu: membriDi(codenamesBlu),
        codenamesRosso: membriDi(codenamesRosso),
      },
      'capitani': {
        codenamesBlu: capitani[codenamesBlu],
        codenamesRosso: capitani[codenamesRosso],
      },
      'indizio': indizioParola == null
          ? null
          : {'parola': indizioParola, 'numero': indizioNumero},
      'tentativiRimasti': tentativiRimasti,
      'tentativiTotali': tentativiTotali,
      'rimaste': {
        codenamesBlu: rimasteDi(codenamesBlu),
        codenamesRosso: rimasteDi(codenamesRosso),
      },
      'totali': {
        codenamesBlu: codenamesParoleBlu,
        codenamesRosso: codenamesParoleRosso,
      },
      // La griglia: il colore compare solo per le carte già scoperte (o a
      // partita finita, quando la chiave si rivela tutta).
      'griglia': [
        for (var i = 0; i < parole.length; i++)
          {
            'parola': parole[i],
            'scoperta': scoperte[i],
            if (scoperte[i] || finita) 'colore': chiave[i],
          },
      ],
      if (finita) 'chiave': chiave.toList(growable: false),
      'players': players,
      'result': finita ? risultato : null,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final mia = squadra[playerId];
    final mio = ruolo[playerId];
    final view = <String, dynamic>{
      'squadra': mia,
      'ruolo': mio,
      'capitano': mio == 'capitano',
    };
    // Solo i due capitani vedono la chiave per intera.
    if (mio == 'capitano') {
      view['chiave'] = chiave.toList(growable: false);
    }
    return view;
  }
}
