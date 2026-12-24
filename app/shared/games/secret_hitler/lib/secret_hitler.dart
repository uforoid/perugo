import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// Nomi italiani dei ruoli, per il testo mostrato a schermo.
const Map<String, String> shNomiRuolo = {
  'liberale': 'Liberale',
  'fascista': 'Fascista',
  'hitler': 'Hitler',
};

/// Nomi italiani dei poteri presidenziali.
const Map<String, String> shPoteri = {
  'sbircia': 'Sbircia le politiche',
  'indaga': 'Indagine',
  'esecuzione': 'Esecuzione',
};

/// Cosa sa un ruolo, in una riga (usato dalla scheda ruolo).
const Map<String, String> shDescrizioniRuolo = {
  'liberale': 'Non sai nulla di nessuno: la tua arma è il ragionamento.',
  'fascista': 'Vedi gli altri Fascisti e sai chi è Hitler.',
  'hitler': 'Con 5 o 6 giocatori conosci i Fascisti; da 7 in su non conosci nessuno.',
};

/// Secret Hitler — elezioni, politiche segrete e poteri presidenziali.
///
/// Il tavolo si divide in Liberali e Fascisti: i Fascisti sanno chi sono i
/// compagni (e chi è Hitler), i Liberali non sanno nulla. A ogni turno il
/// Presidente propone un Cancelliere, il tavolo vota, e il governo eletto
/// promulga una politica. Cinque politiche liberali fanno vincere i Liberali;
/// sei fasciste (oppure Hitler eletto Cancelliere con 3 fasciste già in
/// tavola) fanno vincere i Fascisti. Se Hitler viene giustiziato vincono i
/// Liberali.
class SecretHitlerGame extends PartyGame {
  SecretHitlerGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'secret_hitler', seats: seats, rng: rng);

  // -------------------------------------------------------------- costanti ---

  /// Politiche liberali che fanno vincere i Liberali.
  static const int liberaliPerVincere = 5;

  /// Politiche fasciste che fanno vincere i Fascisti.
  static const int fascistiPerVincere = 6;

  /// Elezioni fallite di fila che fanno promulgare la politica in cima.
  static const int elezioniPerCaos = 3;

  /// Composizione del mazzo: 11 fasciste e 6 liberali.
  static const int carteFasciste = 11;
  static const int carteLiberali = 6;

  /// Ruoli in gioco per ogni numero di giocatori.
  ///
  /// 5 → 1 fascista + hitler + 3 liberali; 6 → 1 + hitler + 4;
  /// 7 → 2 + hitler + 4; 8 → 2 + hitler + 5; 9 → 3 + hitler + 5;
  /// 10 → 3 + hitler + 6.
  static List<String> ruoliPer(int giocatori) {
    final n = giocatori < 5 ? 5 : (giocatori > 10 ? 10 : giocatori);
    final fascisti = n <= 6 ? 1 : (n <= 8 ? 2 : 3);
    final liberali = switch (n) {
      5 => 3,
      6 => 4,
      7 => 4,
      8 => 5,
      9 => 5,
      _ => 6,
    };
    return [
      'hitler',
      for (var i = 0; i < fascisti; i++) 'fascista',
      for (var i = 0; i < liberali; i++) 'liberale',
    ];
  }

  // ----------------------------------------------------------------- stato ---

  /// Sotto-fase: 'elezione', 'voto', 'legislativa', 'legislativa2', 'potere',
  /// 'over'.
  String sub = 'elezione';

  /// Ruolo di ogni giocatore (per seat id): 'liberale' | 'fascista' | 'hitler'.
  final Map<String, String> ruoli = {};

  /// Mazzo delle politiche: la cima è l'indice 0. Ordine segreto.
  final List<String> deck = [];

  /// Scarti delle politiche (pubbliche solo come numero).
  final List<String> scarti = [];

  /// Politiche promulgate, in ordine (pubbliche).
  final List<String> politiche = [];

  int liberali = 0;
  int fascisti = 0;

  /// Presidente di turno e chi lo era prima (limite di mandato).
  String? presidente;
  String? presidentePrecedente;

  /// Cancelliere candidato/eletto e chi lo era prima del governo in carica.
  String? cancelliere;
  String? cancellierePrecedente;

  /// Elezioni fallite di fila in questa "girandola".
  int elezioniFallite = 0;

  /// Voti sull'ultima candidatura: pubblici, come nel gioco vero.
  final Map<String, bool> voti = {};

  /// Le 3 politiche in mano al Presidente (segrete, fase 'legislativa').
  final List<String> manoPresidente = [];

  /// Le 2 politiche in mano al Cancelliere (segrete, fase 'legislativa2').
  final List<String> manoCancelliere = [];

  /// Potere presidenziale in sospeso: 'sbircia' | 'indaga' | 'esecuzione'.
  String? potere;

  /// Le tre politiche in cima alla pila viste con il potere di sbirciata:
  /// private del Presidente, svuotate appena il potere si chiude.
  List<String> sbirciate = [];

  /// Chi è stato indagato (pubblico). L'esito è solo del Presidente.
  String? indagato;

  /// Esiti delle indagini: presidente → {bersaglio: 'fascista'|'liberale'}.
  final Map<String, Map<String, String>> indagini = {};

  String? vincitore;
  String? motivo;

  /// Ultimi avvenimenti, in italiano, per il registro a schermo.
  final List<String> log = [];

  @override
  String get title => 'Secret Hitler';

  @override
  int get minPlayers => 5;

  @override
  int get maxPlayers => 10;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'elezione';
    ruoli.clear();
    deck.clear();
    scarti.clear();
    politiche.clear();
    voti.clear();
    manoPresidente.clear();
    manoCancelliere.clear();
    indagini.clear();
    log.clear();
    liberali = 0;
    fascisti = 0;
    elezioniFallite = 0;
    presidente = null;
    presidentePrecedente = null;
    cancelliere = null;
    cancellierePrecedente = null;
    potere = null;
    sbirciate = [];
    indagato = null;
    vincitore = null;
    motivo = null;

    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }

    for (var i = 0; i < carteFasciste; i++) {
      deck.add('fascista');
    }
    for (var i = 0; i < carteLiberali; i++) {
      deck.add('liberale');
    }
    deck.shuffle(rng);

    final mazzoRuoli = ruoliPer(seats.length).toList()..shuffle(rng);
    for (var i = 0; i < seats.length; i++) {
      ruoli[seats[i].id] = i < mazzoRuoli.length ? mazzoRuoli[i] : 'liberale';
    }

    presidente = seats.isEmpty ? null : seats.first.id;
    _nota('La presidenza va a ${_nome(presidente)}.');
  }

  // --------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    switch (name) {
      case 'candidato':
        return _candidato(playerId, args['bersaglio']);
      case 'voto':
        return _voto(playerId, args['si']);
      case 'scarta':
        return _scarta(playerId, args['politica']);
      case 'promulga':
        return _promulga(playerId, args['politica']);
      case 'indaga':
        return _indaga(playerId, args['bersaglio']);
      case 'esecuzione':
        return _esecuzione(playerId, args['bersaglio']);
      case 'sbircia':
        return _sbircia(playerId);
      default:
        return 'Azione sconosciuta';
    }
  }

  /// I giocatori che il Presidente può candidare adesso.
  ///
  /// Non il Presidente stesso, non il Cancelliere appena eletto, e — con più
  /// di 5 giocatori al tavolo — nemmeno il Presidente appena eletto. Se i
  /// divieti non lasciassero nessun candidato (tavolo quasi vuoto) si
  /// allentano, così la partita non si blocca mai.
  List<String> candidatiLegali() {
    final vivi =
        active.where((s) => s.id != presidente).map((s) => s.id).toList();
    bool vietato(String id) =>
        id == cancellierePrecedente ||
        (seats.length > 5 && id == presidentePrecedente);
    var legali = vivi.where((id) => !vietato(id)).toList();
    if (legali.isEmpty) {
      legali = vivi.where((id) => id != cancellierePrecedente).toList();
    }
    if (legali.isEmpty) legali = vivi;
    return legali;
  }

  String? _candidato(String playerId, dynamic raw) {
    if (sub != 'elezione') return 'Non è il momento di candidare il Cancelliere';
    if (playerId != presidente) {
      return 'Solo il Presidente candida il Cancelliere';
    }
    final tgt = raw == null ? '' : '$raw';
    if (tgt.isEmpty) return 'Scegli un candidato';
    final s = seat(tgt);
    if (s == null) return 'Bersaglio non valido';
    if (s.out) return '${s.name} non è più in gioco';
    if (tgt == playerId) return 'Non puoi candidare te stesso';
    if (!candidatiLegali().contains(tgt)) {
      if (tgt == cancellierePrecedente) {
        return 'Non puoi candidare chi è stato appena eletto Cancelliere';
      }
      if (seats.length > 5 && tgt == presidentePrecedente) {
        return 'Non puoi candidare chi è stato appena eletto Presidente';
      }
      return 'Candidato non valido';
    }
    cancelliere = tgt;
    voti.clear();
    sub = 'voto';
    _nota('${_nome(playerId)} candida ${_nome(tgt)} a Cancelliere.');
    return null;
  }

  String? _voto(String playerId, dynamic raw) {
    if (sub != 'voto') return 'Non c\'è un voto in corso';
    final s = seat(playerId);
    if (s == null) return 'Giocatore non valido';
    if (s.out) return 'Non sei più in gioco';
    if (raw is! bool) return 'Voto non valido';
    if (voti.containsKey(playerId)) return 'Hai già votato';
    voti[playerId] = raw;
    if (active.every((e) => voti.containsKey(e.id))) _chiudiVoto();
    return null;
  }

  String? _scarta(String playerId, dynamic raw) {
    if (sub != 'legislativa') return 'Non è il momento di scartare';
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (playerId != presidente) return 'Solo il Presidente scarta una politica';
    if (manoPresidente.isEmpty) return 'Non hai politiche in mano';
    final i = _indicePolitica(manoPresidente, raw);
    if (i < 0) return 'Non hai quella politica in mano';
    scarti.add(manoPresidente.removeAt(i));
    manoCancelliere
      ..clear()
      ..addAll(manoPresidente);
    manoPresidente.clear();
    sub = 'legislativa2';
    _nota('Il Presidente scarta una politica e ne passa due al Cancelliere.');
    return null;
  }

  String? _promulga(String playerId, dynamic raw) {
    if (sub != 'legislativa2') return 'Non è il momento di promulgare';
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (playerId != cancelliere) {
      return 'Solo il Cancelliere promulga una politica';
    }
    if (manoCancelliere.isEmpty) return 'Non hai politiche in mano';
    final i = _indicePolitica(manoCancelliere, raw);
    if (i < 0) return 'Non hai quella politica in mano';
    final scelta = manoCancelliere.removeAt(i);
    scarti.addAll(manoCancelliere);
    manoCancelliere.clear();
    final avanti = _promulgaPolitica(scelta, conPotere: true);
    if (!avanti) return null;
    // Con una politica fascista il Presidente deve ancora usare il potere.
    if (sub == 'potere') return null;
    _fineTurno();
    return null;
  }

  String? _indaga(String playerId, dynamic raw) {
    if (sub != 'potere' || potere != 'indaga') {
      return 'Non c\'è un\'indagine in corso';
    }
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (playerId != presidente) return 'Solo il Presidente può indagare';
    final tgt = raw == null ? '' : '$raw';
    if (tgt.isEmpty) return 'Scegli un giocatore da indagare';
    final s = seat(tgt);
    if (s == null) return 'Bersaglio non valido';
    if (s.out) return '${s.name} non è più in gioco';
    if (tgt == playerId) return 'Non puoi indagare te stesso';
    // Tessera di partito: Hitler risulta un fascista, non "Hitler".
    final esito = ruoli[tgt] == 'liberale' ? 'liberale' : 'fascista';
    indagini.putIfAbsent(playerId, () => <String, String>{})[tgt] = esito;
    indagato = tgt;
    _nota('Il Presidente indaga ${s.name}.');
    _fineTurno();
    return null;
  }

  String? _esecuzione(String playerId, dynamic raw) {
    if (sub != 'potere' || potere != 'esecuzione') {
      return 'Non c\'è un\'esecuzione in corso';
    }
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (playerId != presidente) {
      return 'Solo il Presidente può ordinare l\'esecuzione';
    }
    final tgt = raw == null ? '' : '$raw';
    if (tgt.isEmpty) return 'Scegli chi giustiziare';
    final s = seat(tgt);
    if (s == null) return 'Bersaglio non valido';
    if (s.out) return '${s.name} non è più in gioco';
    if (tgt == playerId) return 'Non puoi giustiziare te stesso';
    s.out = true;
    _nota('${s.name} viene giustiziato.');
    if (ruoli[tgt] == 'hitler') {
      _fine('liberali', 'Hitler è stato giustiziato');
      return null;
    }
    _fineTurno();
    return null;
  }

  /// Il Presidente ha guardato le tre politiche in cima: il potere si chiude.
  String? _sbircia(String playerId) {
    if (sub != 'potere' || potere != 'sbircia') {
      return 'Non c\'è una sbirciata in corso';
    }
    if (seat(playerId)?.out == true) return 'Non sei più in gioco';
    if (playerId != presidente) {
      return 'Solo il Presidente può sbirciare le politiche';
    }
    _fineTurno();
    return null;
  }

  // ------------------------------------------------------------- internals ---

  /// Indice della politica [raw] in [mano]: accetta il nome o la posizione.
  int _indicePolitica(List<String> mano, dynamic raw) {
    if (raw is int) return raw >= 0 && raw < mano.length ? raw : -1;
    final s = raw == null ? '' : '$raw';
    if (s == 'fascista' || s == 'liberale') return mano.indexOf(s);
    final i = int.tryParse(s);
    if (i != null && i >= 0 && i < mano.length) return i;
    return -1;
  }

  void _chiudiVoto() {
    final si = voti.values.where((v) => v).length;
    final no = voti.length - si;
    // Maggioranza stretta: un pareggio è un rifiuto.
    if (si > no) {
      elezioniFallite = 0;
      _nota('Governo eletto $si a $no.');
      // Con 3 politiche fasciste in tavola, Hitler Cancelliere vince subito.
      if (fascisti >= 3 && ruoli[cancelliere] == 'hitler') {
        _fine('fascisti', 'Hitler è stato eletto Cancelliere');
        return;
      }
      _apriLegislativa();
      return;
    }
    elezioniFallite++;
    _nota('Governo respinto $si a $no '
        '($elezioniFallite/$elezioniPerCaos elezioni fallite).');
    cancelliere = null;
    if (elezioniFallite >= elezioniPerCaos) {
      elezioniFallite = 0;
      _caos();
      return;
    }
    voti.clear();
    _prossimoPresidente();
    sub = 'elezione';
  }

  /// Tre elezioni fallite di fila: la politica in cima alla pila viene
  /// promulgata senza alcun potere.
  void _caos() {
    _nota('Tre governi falliti: si promulga la politica in cima alla pila.');
    _rifornisci();
    final p = _pesca();
    if (p != null) {
      final avanti = _promulgaPolitica(p, conPotere: false);
      if (!avanti) return;
    }
    voti.clear();
    _prossimoPresidente();
    sub = 'elezione';
  }

  void _apriLegislativa() {
    manoPresidente.clear();
    manoCancelliere.clear();
    _rifornisci();
    for (var i = 0; i < 3; i++) {
      final c = _pesca();
      if (c != null) manoPresidente.add(c);
    }
    if (manoPresidente.isEmpty) {
      // Impossibile con 17 politiche, ma non lasciamo mai il tavolo fermo.
      _fineTurno();
      return;
    }
    sub = 'legislativa';
    _nota('Il Presidente pesca tre politiche.');
  }

  /// Promulga [p]: aggiorna i contatori, controlla le vittorie e apre il
  /// potere presidenziale quando serve. Ritorna false se la partita è finita.
  bool _promulgaPolitica(String p, {required bool conPotere}) {
    politiche.add(p);
    if (p == 'liberale') {
      liberali++;
      _nota('Politica liberale promulgata ($liberali/$liberaliPerVincere).');
      if (liberali >= liberaliPerVincere) {
        _fine('liberali', 'Cinque politiche liberali');
        return false;
      }
      return true;
    }
    fascisti++;
    _nota('Politica fascista promulgata ($fascisti/$fascistiPerVincere).');
    if (fascisti >= fascistiPerVincere) {
      _fine('fascisti', 'Sei politiche fasciste');
      return false;
    }
    // Il potere si apre solo se il Presidente è ancora al tavolo: un seat
    // uscito non può usarlo e il tavolo resterebbe fermo.
    if (conPotere && !(seat(presidente ?? '')?.out ?? true)) {
      // I poteri dipendono dalla plancia: con 5-6 giocatori la terza politica
      // fascista fa sbirciare le tre in cima e la quarta fa indagare; da 7 in
      // su la terza fa indagare e la quarta e la quinta fanno giustiziare.
      final String? nuovo;
      if (fascisti == 3) {
        nuovo = seats.length <= 6 ? 'sbircia' : 'indaga';
      } else if (fascisti == 4) {
        nuovo = seats.length <= 6 ? 'indaga' : 'esecuzione';
      } else if (fascisti == 5) {
        nuovo = 'esecuzione';
      } else {
        nuovo = null;
      }
      if (nuovo != null) {
        potere = nuovo;
        sub = 'potere';
        if (nuovo == 'sbircia') {
          // Come per gli altri poteri: prima si rimescolano gli scarti, poi si
          // guarda la cima della pila senza toccarla.
          _rifornisci();
          sbirciate = deck.take(3).toList(growable: false);
          _nota('Il Presidente sbircia le tre politiche in cima alla pila.');
        }
      }
    }
    return true;
  }

  /// Rimescola gli scarti nel mazzo quando restano meno di 3 politiche.
  void _rifornisci() {
    if (deck.length < 3 && scarti.isNotEmpty) {
      deck.addAll(scarti);
      scarti.clear();
      deck.shuffle(rng);
      _nota('Restano poche politiche: si rimescolano gli scarti.');
    }
  }

  String? _pesca() => deck.isEmpty ? null : deck.removeAt(0);

  /// Chiude il governo: il Cancelliere diventa "precedente", la presidenza
  /// gira al prossimo seat e si torna alla candidatura.
  void _fineTurno() {
    cancellierePrecedente = cancelliere;
    cancelliere = null;
    potere = null;
    sbirciate = [];
    manoPresidente.clear();
    manoCancelliere.clear();
    voti.clear();
    elezioniFallite = 0;
    _prossimoPresidente();
    sub = 'elezione';
  }

  void _prossimoPresidente() {
    final attuale = presidente;
    if (attuale != null) presidentePrecedente = attuale;
    presidente = _prossimo(attuale);
    _nota('La presidenza passa a ${_nome(presidente)}.');
  }

  /// Il prossimo seat ancora in gioco dopo [da], girando intorno al tavolo.
  String? _prossimo(String? da) {
    if (seats.isEmpty) return da;
    final vivi = active;
    if (vivi.isEmpty) return da;
    final i = seats.indexWhere((s) => s.id == da);
    final start = i < 0 ? 0 : i;
    for (var k = 1; k <= seats.length; k++) {
      final s = seats[(start + k) % seats.length];
      if (!s.out) return s.id;
    }
    return da;
  }

  void _fine(String vinc, String perche) {
    vincitore = vinc;
    motivo = perche;
    sub = 'over';
    phase = PartyPhase.over;
    potere = null;
    sbirciate = [];
    _nota(vinc == 'liberali'
        ? 'Vincono i Liberali: $perche.'
        : 'Vincono i Fascisti: $perche.');
  }

  void _nota(String testo) {
    log.add(testo);
    while (log.length > 12) {
      log.removeAt(0);
    }
  }

  String _nome(String? id) => seat(id ?? '')?.name ?? 'Giocatore';

  /// Un telefono è sparito per sempre: la partita non deve restare ferma.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null || s.out) return;
    s.out = true;
    if (phase != PartyPhase.playing) return;
    _nota('${s.name} lascia il tavolo.');
    if (sub == 'voto') {
      // Se sparisce il candidato, il voto non ha più senso.
      if (playerId == cancelliere) {
        cancelliere = null;
        voti.clear();
        _prossimoPresidente();
        sub = 'elezione';
        return;
      }
      // Se sparisce il Presidente, il governo non può nascere: il voto si
      // annulla e si ricomincia dal prossimo Presidente in gioco (altrimenti
      // le tre politiche finirebbero in mano a un seat vuoto).
      if (playerId == presidente) {
        cancelliere = null;
        voti.clear();
        _prossimoPresidente();
        sub = 'elezione';
        return;
      }
      if (active.isNotEmpty && active.every((e) => voti.containsKey(e.id))) {
        _chiudiVoto();
      }
      return;
    }
    if ((sub == 'elezione' || sub == 'legislativa') && playerId == presidente) {
      manoPresidente.clear();
      manoCancelliere.clear();
      voti.clear();
      cancelliere = null;
      potere = null;
      sbirciate = [];
      _prossimoPresidente();
      sub = 'elezione';
      return;
    }
    // Il Cancelliere eletto sparisce prima di ricevere le due politiche: le
    // mani si buttano via e si torna a votare un governo nuovo.
    if (sub == 'legislativa' && playerId == cancelliere) {
      manoPresidente.clear();
      manoCancelliere.clear();
      voti.clear();
      cancelliere = null;
      potere = null;
      sbirciate = [];
      _prossimoPresidente();
      sub = 'elezione';
      return;
    }
    if (sub == 'legislativa2' && playerId == cancelliere) {
      manoPresidente.clear();
      manoCancelliere.clear();
      voti.clear();
      cancelliere = null;
      potere = null;
      sbirciate = [];
      _prossimoPresidente();
      sub = 'elezione';
      return;
    }
    if (sub == 'potere' && playerId == presidente) {
      potere = null;
      sbirciate = [];
      _fineTurno();
    }
  }

  // ----------------------------------------------------------------- viste ---

  String? _attesa() {
    switch (sub) {
      case 'elezione':
      case 'legislativa':
      case 'potere':
        return presidente;
      case 'legislativa2':
        return cancelliere;
      default:
        return null; // al voto tocca a tutti
    }
  }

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
      'presidente': presidente,
      'presidentePrecedente': presidentePrecedente,
      'cancelliere': cancelliere,
      'cancellierePrecedente': cancellierePrecedente,
      'elezioniFallite': elezioniFallite,
      'elezioniPerCaos': elezioniPerCaos,
      'liberali': liberali,
      'fascisti': fascisti,
      'liberaliPerVincere': liberaliPerVincere,
      'fascistiPerVincere': fascistiPerVincere,
      'politiche': politiche.toList(growable: false),
      'mazzo': deck.length,
      'scarti': scarti.length,
      'voti': {for (final e in voti.entries) e.key: e.value},
      'candidati':
          sub == 'elezione' ? candidatiLegali() : const <String>[],
      'attesa': _attesa(),
      'potere': potere,
      'indagato': indagato,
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

  /// Chi [playerId] riconosce come Fascista (o Hitler) accanto a sé.
  List<String> _conosce(String playerId) {
    final mio = ruoli[playerId];
    final out = <String>[];
    if (mio == null || mio == 'liberale') return out;
    if (mio == 'hitler') {
      // Con 5-6 giocatori Hitler conosce i Fascisti; da 7 in su no.
      if (seats.length > 6) return out;
      for (final s in seats) {
        if (s.id != playerId && ruoli[s.id] == 'fascista') out.add(s.id);
      }
      return out;
    }
    // Un Fascista vede gli altri Fascisti e Hitler.
    for (final s in seats) {
      if (s.id == playerId) continue;
      final r = ruoli[s.id];
      if (r == 'fascista' || r == 'hitler') out.add(s.id);
    }
    return out;
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final mio = ruoli[playerId];
    final view = <String, dynamic>{
      'ruolo': mio,
      'nomeRuolo': shNomiRuolo[mio] ?? '',
      'descrizione': shDescrizioniRuolo[mio] ?? '',
      'conosci': _conosce(playerId),
      'indagini': <String, String>{...?indagini[playerId]},
    };
    // Le politiche pescate sono solo di chi le ha in mano.
    if (sub == 'legislativa' && playerId == presidente) {
      view['mano'] = manoPresidente.toList(growable: false);
    }
    if (sub == 'legislativa2' && playerId == cancelliere) {
      view['mano'] = manoCancelliere.toList(growable: false);
    }
    // La sbirciata è solo del Presidente che la sta usando.
    if (sub == 'potere' &&
        potere == 'sbircia' &&
        playerId == presidente &&
        sbirciate.isNotEmpty) {
      view['sbirciate'] = sbirciate.toList(growable: false);
    }
    return view;
  }
}
