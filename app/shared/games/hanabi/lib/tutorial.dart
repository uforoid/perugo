import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Hanabi.
const GameTutorial hanabiTutorial = GameTutorial(
  summary:
      'Una squadra sola: vedete le carte degli altri e dovete far esplodere '
      'cinque fuochi d\'artificio, dall\'1 al 5.',
  duration: '20–30 min',
  difficulty: 'Media',
  cooperative: true,
  steps: [
    TutorialStep(
      emoji: '🙈',
      title: 'Non vedi le tue carte',
      text: 'Vedi solo quelle degli altri: le tue restano coperte.',
    ),
    TutorialStep(
      emoji: '🔥',
      title: 'Cinque pile in ordine',
      text: 'Ogni colore va giocato 1, 2, 3, 4, 5: niente salti.',
    ),
    TutorialStep(
      emoji: '🎯',
      title: 'Gioca o scarta',
      text: 'Giocare fuori ordine costa un errore, scartare restituisce un indizio.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Dai indizi',
      text: 'Spendi un gettone: "queste sono gialle", "queste sono 2".',
    ),
    TutorialStep(
      emoji: '💥',
      title: 'Tre errori e finisce',
      text: 'Alla terza carta sbagliata la partita è persa.',
    ),
    TutorialStep(
      emoji: '🎆',
      title: 'Punteggio fino a 25',
      text: 'Conta la carta più alta di ogni colore: 25 è la perfezione.',
    ),
  ],
  tips: [
    'Un indizio ben dato vale più di una carta giocata a caso.',
    'Quando il mazzo finisce ognuno ha un ultimo turno: pianificalo.',
    'Ricorda anche i "non detti": sapere cosa NON è giallo è informazione.',
  ],
  fact: 'Il punteggio massimo è 25 e si ottiene solo con tutte e cinque le pile '
      'complete: è raro, e si festeggia.',
);
