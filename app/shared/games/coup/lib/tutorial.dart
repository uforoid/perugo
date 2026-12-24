import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Coup.
const GameTutorial coupTutorial = GameTutorial(
  summary:
      'Due ruoli segreti, qualche moneta e una regola sola: chi mente meglio '
      'resta in piedi.',
  duration: '15–30 min',
  difficulty: 'Media',
  steps: [
    TutorialStep(
      emoji: '🎩',
      title: 'Due ruoli segreti',
      text: 'Duca, Killer, Capitano, Ambasciatore o Contessa: li vedi solo tu.',
    ),
    TutorialStep(
      emoji: '🪙',
      title: 'Un\'azione per turno',
      text: 'Reddito, Tassa, Colpo di Stato… anche se quel ruolo non ce l\'hai.',
    ),
    TutorialStep(
      emoji: '🤨',
      title: 'Chiunque può sfidarti',
      text: 'Se ti sfidano devi mostrare il ruolo, altrimenti perdi una carta.',
    ),
    TutorialStep(
      emoji: '🛡️',
      title: 'Si può bloccare',
      text: 'Il bersaglio risponde con il ruolo giusto: può essere un bluff.',
    ),
    TutorialStep(
      emoji: '💀',
      title: 'Perdi le influenze',
      text: 'Ogni carta persa è un potere in meno: senza carte sei fuori.',
    ),
    TutorialStep(
      emoji: '👑',
      title: 'Resta l\'ultimo',
      text: 'Con 10 monete il Colpo di Stato diventa obbligatorio.',
    ),
  ],
  tips: [
    'Non bluffare sempre lo stesso ruolo: diventi prevedibile.',
    'Sfidare chi ha 2 monete è spesso gratis: non può pagare l\'assassinio.',
    'Tieni il Duca per la Tassa, non spenderlo per bloccare.',
  ],
  fact: 'Le carte sono 3 per ruolo e tornano nel mazzo quando vengono mostrate: '
      'non sai mai quante Contesse girino davvero.',
);
