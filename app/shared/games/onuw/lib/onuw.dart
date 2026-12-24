import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// Nomi italiani dei ruoli, per il testo a schermo.
const Map<String, String> onuwNomi = {
  'lupo': 'Lupo',
  'veggente': 'Veggente',
  'ladro': 'Ladro',
  'disturbatore': 'Disturbatore',
  'ubriaco': 'Ubriaco',
  'villico': 'Villico',
};

/// Una riga di aiuto per ogni ruolo, mostrata sulla carta.
const Map<String, String> onuwDescrizioni = {
  'lupo': 'Di notte riconosci l\'altro lupo. '
      'Se nessun lupo viene eliminato, vincete voi.',
  'veggente': 'Di notte guardi la carta di un giocatore '
      'oppure due carte al centro.',
  'ladro': 'Di notte puoi scambiare la tua carta con quella di un altro '
      'e guardare la nuova.',
  'disturbatore': 'Di notte scambi due carte altrui senza guardarle.',
  'ubriaco': 'Di notte scambi la tua carta con una del centro, '
      'senza guardarla.',
  'villico': 'Nessun potere: discuti, ascolta e vota.',
};

/// Titolo italiano di ogni passo della notte.
const Map<String, String> onuwPassi = {
  'lupi': 'I lupi si riconoscono',
  'veggente': 'Il veggente guarda una carta',
  'ladro': 'Il ladro può scambiare la sua carta',
  'disturbatore': 'Il disturbatore scambia due carte',
  'ubriaco': 'L\'ubriaco scambia con il centro',
};

/// One Night Ultimate Werewolf — una sola notte, una sola votazione.
///
/// A ogni giocatore va una carta ruolo; tre carte restano coperte al centro.
/// Di notte i ruoli agiscono in ordine fisso (lupi, veggente, ladro,
/// disturbatore, ubriaco) scambiandosi le carte; di giorno si discute per
/// cinque minuti e poi si vota. Se il più votato è un lupo vince il villaggio,
/// altrimenti (compreso il pareggio) vincono i lupi.
class OnuwGame extends PartyGame {
  OnuwGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'onuw', seats: seats, rng: rng);

  // -------------------------------------------------------------- costanti ---

  /// I ruoli speciali che entrano in gioco, nell'ordine in cui si aggiungono.
  static const List<String> ruoliSpeciali = [
    'veggente',
    'ladro',
    'disturbatore',
    'ubriaco',
  ];

  /// Ordine fisso della notte.
  static const List<String> ordineNotte = [
    'lupi',
    'veggente',
    'ladro',
    'disturbatore',
    'ubriaco',
  ];

  /// Ruolo che agisce in ogni passo della notte.
  static const Map<String, String> ruoloDelPasso = {
    'lupi': 'lupo',
    'veggente': 'veggente',
    'ladro': 'ladro',
    'disturbatore': 'disturbatore',
    'ubriaco': 'ubriaco',
  };

  /// Carte coperte al centro, che nessun giocatore riceve.
  static const int carteCentro = 3;

  /// Secondi di discussione del giorno.
  static const int durataGiorno = 300;

  /// Secondi concessi a ogni passo della notte prima che il tavolo lo salti:
  /// un attore che non conferma mai non deve congelare la notte.
  static const int durataPasso = 60;

  /// Valore convenzionale per "nessuno".
  static const String nessuno = 'nessuno';

  // ----------------------------------------------------------------- stato ---

  /// Sotto-fase: 'notte', 'giorno', 'voto', 'over'.
  String sub = 'notte';

  /// La verità: ruolo effettivo di ogni giocatore (cambia con gli scambi).
  final Map<String, String> carte = {};

  /// Cosa ogni giocatore sa della propria carta. null = non lo sa
  /// (l'ubriaco dopo lo scambio, che non guarda).
  final Map<String, String?> conoscenza = {};

  /// La carta ricevuta a inizio partita.
  final Map<String, String> partenza = {};

  /// Chi è lupo e chi è il suo complice, fissato al momento della muta.
  final Map<String, String?> complici = {};

  /// Le tre carte coperte al centro.
  final List<String> centro = [];

  /// I passi della notte che questa partita gioca davvero, in ordine.
  final List<String> passi = [];

  /// Passo corrente (indice in [passi]).
  int passoIdx = 0;

  /// Chi ha già detto 'fatto' nel passo corrente.
  final Set<String> fatti = {};

  /// Chi agisce nel passo corrente, fissato all'inizio del passo.
  final List<String> attoriCorrenti = [];

  /// Chi ha già compiuto la propria azione di notte (una sola per partita).
  final Set<String> agiti = {};

  /// Informazioni private raccolte di notte: 'visto' per giocatore.
  final Map<String, Map<String, dynamic>> visto = {};

  /// Chi ha chiesto di andare subito al voto.
  final Set<String> votanti = {};

  /// I voti espressi: giocatore -> id del bersaglio (o 'nessuno').
  final Map<String, String> voti = {};

  /// Tempo rimasto per la discussione.
  Duration timeLeft = Duration(seconds: durataGiorno);

  /// Tempo rimasto al passo della notte in corso.
  Duration notteLeft = const Duration(seconds: durataPasso);

  /// Esito finale, esposto in [publicView] solo a partita conclusa.
  Map<String, dynamic>? result;

  @override
  String get title => 'One Night Ultimate Werewolf';

  @override
  int get minPlayers => 3;

  @override
  int get maxPlayers => 10;

  @override
  bool get usesClock => true;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  // ------------------------------------------------------------------ deal ---

  /// Il mazzo completo (N + 3 carte) nell'ordine di composizione: prima i due
  /// lupi, poi i ruoli speciali che stanno nei posti, il resto villici.
  static List<String> mazzoPer(int n) {
    final out = <String>['lupo', 'lupo'];
    for (final r in ruoliSpeciali) {
      if (out.length < n) out.add(r);
    }
    while (out.length < n + carteCentro) {
      out.add('villico');
    }
    return out;
  }

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'notte';
    carte.clear();
    conoscenza.clear();
    partenza.clear();
    complici.clear();
    centro.clear();
    passi.clear();
    fatti.clear();
    attoriCorrenti.clear();
    agiti.clear();
    visto.clear();
    votanti.clear();
    voti.clear();
    result = null;
    passoIdx = 0;
    timeLeft = const Duration(seconds: durataGiorno);
    notteLeft = const Duration(seconds: durataPasso);

    // Il mazzo si mescola una volta sola e poi si taglia: così anche il centro
    // può contenere ruoli speciali e la sbirciata del veggente (o lo scambio
    // dell'ubriaco) vale davvero qualcosa.
    final mazzo = mazzoPer(seats.length)..shuffle(rng);
    final perSedili = mazzo.sublist(0, seats.length);
    final perCentro = mazzo.sublist(seats.length);

    for (var i = 0; i < seats.length; i++) {
      final s = seats[i];
      s.out = false;
      s.score = 0;
      carte[s.id] = perSedili[i];
      conoscenza[s.id] = perSedili[i];
      partenza[s.id] = perSedili[i];
    }
    centro.addAll(perCentro);

    // I lupi si riconoscono: ognuno sa chi è l'altro (se c'è).
    for (final s in seats) {
      if (carte[s.id] != 'lupo') continue;
      final altri = seats
          .where((o) => o.id != s.id && carte[o.id] == 'lupo')
          .toList(growable: false);
      complici[s.id] = altri.isEmpty ? null : altri.first.id;
    }

    // Un passo si gioca solo se qualcuno ha quel ruolo fra i giocatori: chi ha
    // il ruolo in una carta del centro non può agire.
    for (final p in ordineNotte) {
      final ruolo = ruoloDelPasso[p]!;
      if (seats.any((s) => carte[s.id] == ruolo)) passi.add(p);
    }
    _avviaPasso();
    if (passi.isEmpty) {
      _iniziaGiorno();
    }
  }

  void _avviaPasso() {
    attoriCorrenti.clear();
    notteLeft = const Duration(seconds: durataPasso);
    if (passoIdx >= passi.length) return;
    final ruolo = ruoloDelPasso[passi[passoIdx]]!;
    for (final s in seats) {
      if (!s.out && carte[s.id] == ruolo) attoriCorrenti.add(s.id);
    }
  }

  // --------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    switch (name) {
      case 'guarda':
        return _guarda(playerId, args);
      case 'scambia':
        return _scambia(playerId, args);
      case 'fatto':
        return _fatto(playerId);
      case 'vota_ora':
        return _votaOra(playerId);
      case 'voto':
        return _voto(playerId, args);
      default:
        return 'Azione sconosciuta';
    }
  }

  // ------------------------------------------------------------ passo notte ---

  /// Chi deve agire nel passo corrente.
  ///
  /// L'insieme è fissato all'inizio del passo: chi scambia la propria carta
  /// (ladro, ubriaco) resta l'attore del passo anche dopo lo scambio, e chi
  /// riceve la carta scambiata non si sveglia al posto suo.
  List<String> attori() {
    if (sub != 'notte' || passoIdx >= passi.length) return const <String>[];
    return attoriCorrenti
        .where((id) => !(seat(id)?.out ?? true))
        .toList(growable: false);
  }

  /// Il passo che si sta giocando (null fuori dalla notte).
  String? get passo =>
      sub == 'notte' && passoIdx < passi.length ? passi[passoIdx] : null;

  bool _staAgendo(String playerId, String ruolo) =>
      sub == 'notte' &&
      passoIdx < passi.length &&
      attoriCorrenti.contains(playerId) &&
      ruoloDelPasso[passi[passoIdx]] == ruolo;

  String? _fatto(String playerId) {
    if (sub != 'notte') return 'La notte è finita';
    if (seat(playerId) == null) return 'Giocatore non valido';
    if (!attori().contains(playerId)) return 'Non tocca a te';
    fatti.add(playerId);
    _controllaPasso();
    return null;
  }

  String? _guarda(String playerId, Map<String, dynamic> args) {
    if (sub != 'notte') return 'Non è il momento di guardare';
    if (seat(playerId) == null) return 'Giocatore non valido';
    if (carte[playerId] != 'veggente') return 'Solo il veggente può guardare';
    if (!_staAgendo(playerId, 'veggente')) {
      return 'Non è il tuo momento: aspetta il tuo turno';
    }
    if (agiti.contains(playerId)) return 'Hai già guardato';

    if (args['centro'] == true) {
      if (centro.length < 2) return 'Il centro non è disponibile';
      visto[playerId] = {
        'centro': [centro[0], centro[1]],
      };
      agiti.add(playerId);
      return null;
    }

    final bersaglio = '${args['bersaglio'] ?? ''}';
    if (bersaglio.isEmpty) return 'Scegli chi guardare';
    if (seat(bersaglio) == null) return 'Bersaglio non valido';
    visto[playerId] = {
      'giocatore': bersaglio,
      'carta': carte[bersaglio],
    };
    agiti.add(playerId);
    return null;
  }

  String? _scambia(String playerId, Map<String, dynamic> args) {
    if (sub != 'notte') return 'Non è il momento di scambiare';
    if (seat(playerId) == null) return 'Giocatore non valido';
    final ruolo = carte[playerId] ?? '';

    if (ruolo == 'ladro') {
      if (!_staAgendo(playerId, 'ladro')) {
        return 'Non è il tuo momento: aspetta il tuo turno';
      }
      if (agiti.contains(playerId)) return 'Hai già scambiato';
      final bersaglio = '${args['bersaglio'] ?? ''}';
      if (bersaglio.isEmpty) return 'Scegli con chi scambiare';
      if (bersaglio == playerId) return 'Non puoi scambiare con te stesso';
      if (seat(bersaglio) == null) return 'Bersaglio non valido';
      carte[playerId] = carte[bersaglio]!;
      carte[bersaglio] = ruolo;
      // Il ladro guarda la carta che ha preso: ora la conosce.
      conoscenza[playerId] = carte[playerId];
      agiti.add(playerId);
      return null;
    }

    if (ruolo == 'disturbatore') {
      if (!_staAgendo(playerId, 'disturbatore')) {
        return 'Non è il tuo momento: aspetta il tuo turno';
      }
      if (agiti.contains(playerId)) return 'Hai già scambiato';
      final a = '${args['a'] ?? ''}';
      final b = '${args['b'] ?? ''}';
      if (a.isEmpty || b.isEmpty) return 'Scegli due giocatori';
      if (a == b) return 'Devi scegliere due giocatori diversi';
      if (a == playerId || b == playerId) {
        return 'Devi scambiare due carte altrui';
      }
      if (seat(a) == null || seat(b) == null) return 'Bersaglio non valido';
      final tmp = carte[a]!;
      carte[a] = carte[b]!;
      carte[b] = tmp;
      // Nessuno guarda: nessuno impara nulla.
      agiti.add(playerId);
      return null;
    }

    if (ruolo == 'ubriaco') {
      if (!_staAgendo(playerId, 'ubriaco')) {
        return 'Non è il tuo momento: aspetta il tuo turno';
      }
      if (agiti.contains(playerId)) return 'Hai già scambiato';
      if (args['centro'] != true) return 'L\'ubriaco scambia solo con il centro';
      if (centro.isEmpty) return 'Il centro non è disponibile';
      final i = rng.nextInt(centro.length);
      final presa = centro[i];
      centro[i] = carte[playerId]!;
      carte[playerId] = presa;
      // L'ubriaco non guarda: non sa più che carta ha.
      conoscenza[playerId] = null;
      agiti.add(playerId);
      return null;
    }

    return 'Non puoi scambiare carte';
  }

  void _controllaPasso() {
    final chi = attori();
    if (chi.isEmpty) {
      _avanti();
      return;
    }
    if (chi.every(fatti.contains)) _avanti();
  }

  void _avanti() {
    if (passoIdx + 1 < passi.length) {
      passoIdx++;
      fatti.clear();
      _avviaPasso();
      return;
    }
    _iniziaGiorno();
  }

  // ------------------------------------------------------------ giorno e voto ---

  void _iniziaGiorno() {
    sub = 'giorno';
    passoIdx = passi.length;
    fatti.clear();
    attoriCorrenti.clear();
    agiti.clear();
    votanti.clear();
    timeLeft = const Duration(seconds: durataGiorno);
    notteLeft = const Duration(seconds: durataPasso);
  }

  String? _votaOra(String playerId) {
    if (sub == 'voto') return 'Si sta già votando';
    if (sub != 'giorno') return 'Non è il momento di votare';
    final s = seat(playerId);
    if (s == null) return 'Giocatore non valido';
    if (s.out) return 'Sei fuori dal tavolo';
    votanti.add(playerId);
    _controllaGiorno();
    return null;
  }

  void _controllaGiorno() {
    final richiesti = seats.where((s) => !s.out).toList(growable: false);
    if (richiesti.isEmpty) {
      _vaiAlVoto();
      return;
    }
    if (richiesti.every((s) => votanti.contains(s.id))) _vaiAlVoto();
  }

  void _vaiAlVoto() {
    if (sub != 'giorno') return;
    sub = 'voto';
    voti.clear();
  }

  String? _voto(String playerId, Map<String, dynamic> args) {
    if (sub != 'voto') return 'Non è il momento di votare';
    final s = seat(playerId);
    if (s == null) return 'Giocatore non valido';
    if (s.out) return 'Sei fuori dal tavolo';
    if (voti.containsKey(playerId)) return 'Hai già votato';
    final bersaglio = '${args['bersaglio'] ?? ''}';
    if (bersaglio.isEmpty) return 'Scegli chi votare';
    if (bersaglio != nessuno && seat(bersaglio) == null) {
      return 'Bersaglio non valido';
    }
    voti[playerId] = bersaglio;
    _controllaVoto();
    return null;
  }

  void _controllaVoto() {
    if (sub != 'voto') return;
    final richiesti = seats.where((s) => !s.out).toList(growable: false);
    if (richiesti.every((s) => voti.containsKey(s.id))) _scrutina();
  }

  void _scrutina() {
    final conteggio = <String, int>{};
    var astenuti = 0;
    for (final v in voti.values) {
      if (v == nessuno) {
        astenuti++;
        continue;
      }
      conteggio[v] = (conteggio[v] ?? 0) + 1;
    }

    String? vittima;
    if (conteggio.isNotEmpty) {
      var massimo = 0;
      for (final n in conteggio.values) {
        if (n > massimo) massimo = n;
      }
      final primi =
          conteggio.entries.where((e) => e.value == massimo).toList();
      // Pareggio: non viene eliminato nessuno.
      if (primi.length == 1) vittima = primi.first.key;
    }

    final ruoloVittima = vittima == null ? nessuno : (carte[vittima] ?? nessuno);
    final vincitore = ruoloVittima == 'lupo' ? 'villaggio' : 'lupi';

    result = {
      'vittima': vittima ?? nessuno,
      'ruolo': ruoloVittima,
      'vincitore': vincitore,
      'astenuti': astenuti,
      'conteggio': [
        for (final e in conteggio.entries) {'chi': e.key, 'quanti': e.value},
      ],
      'rivelo': [
        for (final s in seats)
          {
            'seat': s.id,
            'nome': s.name,
            'ruolo': carte[s.id] ?? nessuno,
          }
      ],
    };

    sub = 'over';
    phase = PartyPhase.over;
  }

  // ----------------------------------------------------------------- clock ---

  @override
  void tick(Duration dt) {
    if (phase != PartyPhase.playing) return;
    if (dt <= Duration.zero) return;
    if (sub == 'notte') {
      _tickNotte(dt);
      return;
    }
    if (sub != 'giorno') return;
    timeLeft -= dt;
    if (timeLeft <= Duration.zero) {
      timeLeft = Duration.zero;
      _vaiAlVoto();
    }
  }

  /// Consuma il tempo della notte: ogni passo ha la sua scadenza e, quando
  /// finisce, chi non ha ancora detto 'fatto' viene dato per pronto e la notte
  /// va avanti. Il tempo che avanza passa al passo successivo.
  void _tickNotte(Duration dt) {
    var resto = dt;
    while (resto > Duration.zero &&
        sub == 'notte' &&
        phase == PartyPhase.playing) {
      if (notteLeft > resto) {
        notteLeft -= resto;
        return;
      }
      resto -= notteLeft;
      notteLeft = Duration.zero;
      _passoScaduto();
    }
  }

  /// Scadenza del passo: gli attori che non hanno confermato vengono saltati.
  void _passoScaduto() {
    if (sub != 'notte') return;
    fatti.addAll(attori());
    _controllaPasso();
  }

  // -------------------------------------------------------------- fughe ---

  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null || s.out) return;
    s.out = true;
    if (phase != PartyPhase.playing) return;
    // Un giocatore sparito non deve bloccare il tavolo.
    switch (sub) {
      case 'notte':
        fatti.remove(playerId);
        _controllaPasso();
        break;
      case 'giorno':
        _controllaGiorno();
        break;
      case 'voto':
        _controllaVoto();
        break;
      default:
        break;
    }
  }

  // ----------------------------------------------------------------- viste ---

  @override
  Map<String, dynamic> publicView() {
    final chi = attori();
    return {
      'sub': sub,
      'passo': passo,
      'passoNumero': sub == 'notte' && passoIdx < passi.length ? passoIdx + 1 : 0,
      'passiTotale': passi.length,
      'inAttesa': chi.where((id) => !fatti.contains(id)).length,
      'tempo': sub == 'giorno' ? timeLeft.inSeconds : 0,
      'durataGiorno': durataGiorno,
      'votaOra': votanti.toList(growable: false),
      'hannoVotato': voti.keys.toList(growable: false),
      'players': [
        for (final s in seats)
          {
            'id': s.id,
            'name': s.name,
            'connected': s.connected,
            'out': s.out,
          }
      ],
      'result': phase == PartyPhase.over ? result : null,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final view = <String, dynamic>{
      // null = non sai che carta hai (l'ubriaco dopo lo scambio).
      'ruolo': conoscenza[playerId],
      'partenza': partenza[playerId],
      'agito': agiti.contains(playerId),
      'tocca': attori().contains(playerId),
    };
    if (complici.containsKey(playerId)) view['complice'] = complici[playerId];
    if (visto.containsKey(playerId)) view['visto'] = visto[playerId];
    if (sub == 'voto') view['mioVoto'] = voti[playerId];
    return view;
  }
}
