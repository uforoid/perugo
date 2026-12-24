import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Spyfall.
const GameTutorial spyfallTutorial = GameTutorial(
  summary:
      'Tutti sanno dove sono… tranne uno. La spia deve capire il luogo prima '
      'che gli altri la votino.',
  duration: '10–15 min',
  difficulty: 'Facile',
  steps: [
    TutorialStep(
      emoji: '📍',
      title: 'Un luogo per tutti',
      text: 'Ricevete lo stesso posto: ospedale, spiaggia, aeroporto…',
    ),
    TutorialStep(
      emoji: '🕵️',
      title: 'Uno resta all\'oscuro',
      text: 'La spia non sa dov\'è, ma vede l\'elenco dei luoghi possibili.',
    ),
    TutorialStep(
      emoji: '❓',
      title: 'Fatevi domande',
      text: '"Che odore c\'è qui?" Solo chi c\'è può rispondere davvero.',
    ),
    TutorialStep(
      emoji: '⏱️',
      title: 'Sei minuti',
      text: 'Se il tempo finisce senza un\'accusa, vince la spia.',
    ),
    TutorialStep(
      emoji: '🗳️',
      title: 'Accusa e voto',
      text: 'Chiunque può aprire il voto: il più votato, se è la spia, la fa finire.',
    ),
    TutorialStep(
      emoji: '🎯',
      title: 'La spia può indovinare',
      text: 'Se nomina il luogo giusto vince all\'istante.',
    ),
  ],
  tips: [
    'Domande troppo vaghe aiutano la spia, troppo precise la smascherano.',
    'Rispondi in fretta: l\'esitazione è il primo indizio.',
    'Una spia brava risponde con un\'altra domanda.',
  ],
  fact: 'I luoghi sono 22 e la spia li vede tutti: il suo rischio non è sapere, '
      'è scegliere.',
);
