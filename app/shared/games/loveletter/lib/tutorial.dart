import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Love Letter.
const GameTutorial loveLetterTutorial = GameTutorial(
  summary:
      'Sedici carte, una in mano: devi restare l\'ultimo a corte per '
      'consegnare la lettera alla principessa.',
  duration: '15–20 min',
  difficulty: 'Facile',
  steps: [
    TutorialStep(
      emoji: '✉️',
      title: 'Una carta in mano',
      text: 'Al tuo turno peschi una carta e ne giochi una delle due.',
    ),
    TutorialStep(
      emoji: '🗡️',
      title: 'Ogni carta ha un potere',
      text: 'La Guardia indovina, il Barone confronta, il Re scambia le mani.',
    ),
    TutorialStep(
      emoji: '🛡️',
      title: 'L\'Ancella ti protegge',
      text: 'Fino al tuo turno successivo nessuno può prenderti di mira.',
    ),
    TutorialStep(
      emoji: '💔',
      title: 'La Principessa è fragile',
      text: 'Se sei costretto a scartarla esci dal round.',
    ),
    TutorialStep(
      emoji: '🏅',
      title: 'Un favore per round',
      text: 'Chi resta in gioco, o ha la carta più alta, prende un gettone.',
    ),
    TutorialStep(
      emoji: '👑',
      title: 'Prima a 7 gettoni',
      text: 'Con 3 giocatori ne bastano 5, con 4 giocatori 4.',
    ),
  ],
  tips: [
    'Con Contessa e Re in mano devi giocare la Contessa: è obbligatorio.',
    'La Guardia è forte all\'inizio, quando tutti hanno carte alte.',
    'Ricorda le carte scartate: ti dicono cosa gli altri NON hanno.',
  ],
  fact: 'Le Guardie sono cinque su sedici: la carta più comune e la più '
      'pericolosa del mazzo.',
);
