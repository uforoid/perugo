import 'package:party_engine/party_engine.dart';

/// Visual tutorial for One Night Ultimate Werewolf.
const GameTutorial onuwTutorial = GameTutorial(
  summary:
      'Una sola notte: i lupi si riconoscono, le carte cambiano mano e al '
      'mattino c\'è un solo voto.',
  duration: '10 min',
  difficulty: 'Facile',
  steps: [
    TutorialStep(
      emoji: '🃏',
      title: 'Una carta a testa',
      text: 'Lupo, veggente, ladro, disturbatore, ubriaco o villico.',
    ),
    TutorialStep(
      emoji: '🌙',
      title: 'Notte guidata',
      text: 'L\'app chiama i ruoli uno alla volta: gli altri tengono gli occhi chiusi.',
    ),
    TutorialStep(
      emoji: '🐺',
      title: 'Cosa succede stanotte',
      text: 'I lupi si vedono, il veggente guarda, il ladro scambia la sua carta.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Giorno: si discute',
      text: 'Cinque minuti per capire chi mente e chi ha cambiato carta.',
    ),
    TutorialStep(
      emoji: '🗳️',
      title: 'Un voto solo',
      text: 'Il più votato esce: se era un lupo vince il villaggio.',
    ),
    TutorialStep(
      emoji: '🎭',
      title: 'Rivelazione finale',
      text: 'Alla fine si scoprono tutte le carte, anche quelle scambiate.',
    ),
  ],
  tips: [
    'Se non sai più che ruolo hai, è normale: le carte si scambiano.',
    'Dire "ero il veggente" può essere vero o una trappola ben costruita.',
    'Il ladro che non scambia è un villico onesto… o un bluff.',
  ],
  fact: 'L\'ubriaco scambia la sua carta con il centro senza guardarla: nemmeno '
      'lui sa chi è diventato.',
);
