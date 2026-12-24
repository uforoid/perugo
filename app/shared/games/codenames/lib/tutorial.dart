import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Codenames.
const GameTutorial codenamesTutorial = GameTutorial(
  summary:
      'Una parola e un numero: la tua squadra deve capire quali carte stai '
      'indicando, prima che lo faccia l\'altra.',
  duration: '15–30 min',
  difficulty: 'Media',
  steps: [
    TutorialStep(
      emoji: '🗺️',
      title: '25 parole sul tavolo',
      text: 'Una griglia 5 per 5, pescata a caso ogni partita.',
    ),
    TutorialStep(
      emoji: '🗝️',
      title: 'La chiave segreta',
      text: 'Solo i due capitani vedono i colori: 9 blu, 8 rossi, 7 neutri, 1 assassino.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Il capitano dà un indizio',
      text: 'Una parola sola e un numero: "animale, 3".',
    ),
    TutorialStep(
      emoji: '🔍',
      title: 'La squadra indovina',
      text: 'Fino a numero + 1 tentativi, poi il turno passa agli altri.',
    ),
    TutorialStep(
      emoji: '❌',
      title: 'Sbagliare costa caro',
      text: 'Neutro: turno finito. Colore avversario: glielo regalate. Assassino: perdete.',
    ),
    TutorialStep(
      emoji: '🏆',
      title: 'Vince chi finisce i suoi',
      text: 'Blu deve scoprire 9 parole, Rosso 8. Chi arriva prima vince.',
    ),
  ],
  tips: [
    'Se la squadra ha già capito, dite "basta": meglio che rischiare.',
    'L\'assassino va tenuto d\'occhio in ogni indizio che date.',
    'Anche il capitano è un compagno di squadra: può indovinare con gli altri.',
  ],
  fact: 'Il mazzo ha 135 parole e ogni partita ne pesca 25: la stessa griglia '
      'non torna mai.',
);
