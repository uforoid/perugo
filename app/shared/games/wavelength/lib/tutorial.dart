import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Wavelength.
const GameTutorial wavelengthTutorial = GameTutorial(
  summary:
      'Un indizio, una manopola e una squadra che deve entrare nella testa '
      'dell\'indovino. Tutti insieme, contro la scala.',
  duration: '15–25 min',
  difficulty: 'Facile',
  cooperative: true,
  steps: [
    TutorialStep(
      emoji: '🎚️',
      title: 'Una scala fra due estremi',
      text: '"Sovrastimato ↔ Sottostimato": una linea da 0 a 100.',
    ),
    TutorialStep(
      emoji: '🎯',
      title: 'Il bersaglio è segreto',
      text: 'L\'indovino vede una zona nascosta della scala: gli altri no.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Dà un indizio',
      text: 'Una frase breve: "il sushi", "la domenica", "un materasso".',
    ),
    TutorialStep(
      emoji: '🤔',
      title: 'La squadra discute',
      text: 'Ognuno stima una posizione: la media è la manopola finale.',
    ),
    TutorialStep(
      emoji: '🎉',
      title: 'Punteggio',
      text: 'Più vicini al bersaglio, più punti: 4, 3, 2, 1 o zero.',
    ),
    TutorialStep(
      emoji: '🏁',
      title: 'A 20 punti si vince',
      text: 'In alternativa la partita finisce dopo 8 round.',
    ),
  ],
  tips: [
    'Meglio un indizio concreto che uno poetico: agli altri serve una direzione.',
    'Discutete le stime: la media conta, una stima folle rovina tutto.',
    'L\'indovino ruota: il prossimo bersaglio lo conosce il vicino di posto.',
  ],
  fact: 'Un centro perfetto vale 4 punti: cinque centri e la partita è finita.',
);
