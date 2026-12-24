import 'package:party_engine/party_engine.dart';

/// PerUdo (Perudo) is not a [PartyGame]: it has its own engine, its own host
/// and its own screens. This entry only lets the game wall and the tutorial
/// screen treat it like any other card.
final GameInfo perudoInfo = GameInfo(
  id: 'perudo',
  title: 'PerUgo · Perudo',
  tagline: 'Dadi coperti e offerte al buio: chi bluffa meglio vince.',
  minPlayers: 2,
  maxPlayers: 6,
  accent: 0xFFF9A825,
  artAsset: 'assets/games/perudo.png',
  rules: perudoRulesMarkdown,
  tutorial: perudoTutorial,
  // Never called: tapping the card opens PerUdo's own home screen.
  create: (rng) => throw StateError('PerUdo has its own host'),
);

/// Short illustrated tutorial for PerUdo.
const GameTutorial perudoTutorial = GameTutorial(
  summary:
      'Cinque dadi a testa, nascosti sotto il bicchiere: dichiari quanti dadi '
      'di un valore ci sono sul tavolo, e gli altri possono dubitare.',
  duration: '15–25 min',
  difficulty: 'Facile',
  steps: [
    TutorialStep(
      emoji: '🎲',
      title: 'Cinque dadi a testa',
      text: 'Li tiri senza farli vedere: conosci solo i tuoi.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Dichiara quantità e valore',
      text: '"4 dadi da 3": si contano TUTTI i dadi sul tavolo.',
    ),
    TutorialStep(
      emoji: '🃏',
      title: 'Il Paco è jolly',
      text: 'La faccia con l\'1 vale come il valore dichiarato, ma non si apre con il Paco.',
    ),
    TutorialStep(
      emoji: '📈',
      title: 'Rilancia o dubita',
      text: 'Più dadi, o stesso numero con valore più alto. Oppure «Dubito!».',
    ),
    TutorialStep(
      emoji: '🤨',
      title: 'Chi sbaglia perde un dado',
      text: 'Se la dichiarazione regge perde chi ha dubitato, altrimenti chi ha dichiarato.',
    ),
    TutorialStep(
      emoji: '🎯',
      title: 'Calza, la variante esperta',
      text: '"Calza!" se pensi che il numero sia esatto: guadagni un dado, o lo perdi.',
    ),
    TutorialStep(
      emoji: '👑',
      title: 'Ultimo con i dadi',
      text: 'Chi resta senza dadi è fuori. Con un dado solo si apre il round Palifico.',
    ),
  ],
  tips: [
    'I tuoi 1 valgono come qualunque altra faccia: non contarli due volte.',
    'Se dichiari tanti Paco, poi tornare ai numeri costa il doppio + 1.',
    'Nel round Palifico gli 1 non sono jolly e si può solo alzare la quantità.',
  ],
  fact: 'Il Perudo arriva dal Perù e in Sudamerica si chiama "Dudo", che '
      'significa esattamente «Dubito».',
);

/// The long version, shown folded away under the tutorial.
const String perudoRulesMarkdown = r'''
# PerUgo · Perudo

## Obiettivo
- Resta l'unico giocatore con dadi in gioco.
- Si gioca in 2–6 persone, ognuna con 5 dadi.

## Round
- Tutti tirano i propri dadi sotto il bicchiere, senza farli vedere.
- Il primo giocatore dichiara quanti dadi di un certo valore pensa ci siano sul tavolo, contando TUTTI i dadi.
- La dichiarazione è un minimo: "7 × 4" significa almeno 7 dadi da 4.

## Paco (il jolly)
- La faccia con Paco vale come jolly: conta come il valore dichiarato.
- Non si può aprire un round dichiarando Paco (tranne nel round Palifico).
- Per passare a Paco servono almeno metà dei dadi dichiarati (arrotondati per eccesso): da 8 × 6 → almeno 4 Paco.
- Per tornare ai numeri dopo i Paco serve il doppio + 1: da 4 Paco → almeno 9 di un numero.

## Il tuo turno
- Rilancia: più dadi (qualsiasi valore) oppure stesso numero di dadi con valore più alto.
- Dubito ("Dudo"): metti in dubbio l'ultima dichiarazione. Si scoprono i dadi: se la dichiarazione regge, chi ha dubitato perde un dado; se non regge, la perde chi ha dichiarato.
- Chi perde un dado apre il round successivo. Chi resta senza dadi è eliminato.

## Palifico (ultimo dado)
- Chi resta con 1 dado annuncia "Palifico": il round successivo ha regole speciali.
- Nel round Palifico i Paco NON sono jolly e si può solo aumentare la quantità.
- Il Palifico non si applica quando restano solo 2 giocatori.

## Calza (variante esperta)
- Dopo una dichiarazione, chi non deve giocare può dire "Calza!" se pensa che il numero sia ESATTO.
- Se ha ragione recupera un dado (massimo 5); se sbaglia ne perde uno.
- Non si usa nei round Palifico né con 2 giocatori.

## Come si gioca
- In locale: un telefono apre l'hotspot e ospita la partita, gli altri si uniscono dalla stessa rete.
- Online: si crea una stanza e si condivide il codice di 4 lettere.
''';
