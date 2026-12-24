import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Secret Hitler.
const GameTutorial secretHitlerTutorial = GameTutorial(
  summary:
      'Due fazioni nascoste, un parlamento che vota ogni volta e cinque leggi '
      'liberali per vincere.',
  duration: '30–45 min',
  difficulty: 'Impegnativa',
  steps: [
    TutorialStep(
      emoji: '🎩',
      title: 'Ruoli segreti',
      text: 'Liberali, fascisti e Hitler: i fascisti si riconoscono fra loro.',
    ),
    TutorialStep(
      emoji: '🗳️',
      title: 'Elezione',
      text: 'Il presidente propone un cancelliere, tutti votano sì o no.',
    ),
    TutorialStep(
      emoji: '📜',
      title: 'Sessione legislativa',
      text: 'Il presidente pesca 3 leggi e ne scarta 1, il cancelliere approva 1 su 2.',
    ),
    TutorialStep(
      emoji: '⚡',
      title: 'Tre elezioni fallite',
      text: 'Caos: entra in vigore la legge in cima al mazzo, senza poteri.',
    ),
    TutorialStep(
      emoji: '🔍',
      title: 'Poteri presidenziali',
      text: 'Indagare o eliminare un giocatore, dalla terza legge fascista in poi.',
    ),
    TutorialStep(
      emoji: '🏛️',
      title: 'Come si vince',
      text: '5 leggi liberali ai liberali, 6 fasciste (o Hitler cancelliere) ai fascisti.',
    ),
  ],
  tips: [
    'Hitler eletto cancelliere con 3 leggi fasciste: vincono i fascisti subito.',
    'Eliminare Hitler fa vincere i liberali all\'istante: tienilo presente.',
    'Le indagini dicono solo la fazione, mai se quel giocatore è Hitler.',
  ],
  fact: 'Il mazzo ha 11 leggi fasciste e 6 liberali: le fasciste sono quasi il '
      'doppio, quindi "pescare bene" aiuta più di quanto sembri.',
);
