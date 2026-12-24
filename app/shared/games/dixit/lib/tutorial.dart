import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Dixit.
const GameTutorial dixitTutorial = GameTutorial(
  summary:
      'Un indizio, tante carte illustrate: nascondi la tua tra le altre e '
      'indovina quella del narratore.',
  duration: '20–40 min',
  difficulty: 'Facile',
  steps: [
    TutorialStep(
      emoji: '🃏',
      title: 'Una mano di carte',
      text: 'Sei carte a testa, quattro se siete in cinque o sei: le vedi solo tu.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Il narratore racconta',
      text: 'Sceglie una carta e scrive un indizio di massimo 80 caratteri.',
    ),
    TutorialStep(
      emoji: '🤫',
      title: 'Gli altri nascondono',
      text: 'Ognuno sceglie in segreto la propria carta che sta bene con l\'indizio.',
    ),
    TutorialStep(
      emoji: '🔀',
      title: 'Tutte al tavolo',
      text: 'La carta del narratore e le altre si mescolano coperte al centro.',
    ),
    TutorialStep(
      emoji: '🗳️',
      title: 'Si vota quella vera',
      text: 'Chi non racconta vota la carta che crede del narratore, mai la sua.',
    ),
    TutorialStep(
      emoji: '🏅',
      title: 'Tre punti a chi indovina',
      text: 'Il narratore prende 3 punti, chi indovina 3, chi si fa votare 1 a voto.',
    ),
    TutorialStep(
      emoji: '⚖️',
      title: 'Troppo facile o troppo oscuro',
      text: 'Se indovinano tutti o nessuno, il narratore prende 0 e gli altri 2.',
    ),
  ],
  tips: [
    'Un indizio né ovvio né cifrato: se lo capiscono in due o tre, è quello giusto.',
    'Farsi votare la propria carta vale 1 punto a voto: è lì che si vincono le partite.',
    'Non votare la tua carta: l\'app non te lo lascia fare, e chi si tradisce si scopre.',
  ],
  fact: 'Dixit nasce in Francia nel 2008 da un\'idea di Jean-Louis Roubira, '
      'psichiatra infantile, illustrata da Marie Cardouat.',
);
