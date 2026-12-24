import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Avalon.
const GameTutorial avalonTutorial = GameTutorial(
  summary:
      'Servi Artù o Mordred: cinque missioni, voti palesi e un traditore da '
      'smascherare prima che colpisca Merlino.',
  duration: '30–45 min',
  difficulty: 'Impegnativa',
  steps: [
    TutorialStep(
      emoji: '🎭',
      title: 'Ruoli segreti',
      text: 'Buoni (Merlino, Percival, fedeli) contro i malvagi (Assassino, Morgana…).',
    ),
    TutorialStep(
      emoji: '👁️',
      title: 'Cosa vede Merlino',
      text: 'Riconosce i malvagi, tranne Mordred: per questo è in pericolo.',
    ),
    TutorialStep(
      emoji: '🧑‍⚖️',
      title: 'Il capo propone',
      text: 'Sceglie una squadra della dimensione richiesta dalla missione.',
    ),
    TutorialStep(
      emoji: '🗳️',
      title: 'Tutti votano',
      text: 'Maggioranza semplice: un pareggio rifiuta la proposta.',
    ),
    TutorialStep(
      emoji: '⚔️',
      title: 'La missione',
      text: 'I membri giocano "riuscita": i malvagi possono farla fallire.',
    ),
    TutorialStep(
      emoji: '🔪',
      title: 'L\'Assassino colpisce',
      text: 'Dopo 3 missioni riuscite, se indovina Merlino vincono i malvagi.',
    ),
  ],
  tips: [
    'Cinque proposte rifiutate di fila fanno vincere i malvagi: contale.',
    'Merlino deve guidare senza farsi scoprire: accusa poco e osserva molto.',
    'Un malvagio può anche giocare "riuscita" per confondere le acque.',
  ],
  fact: 'Le squadre cambiano dimensione a ogni missione: da 2 fino a 5 '
      'giocatori, a seconda di quanti siete al tavolo.',
);
