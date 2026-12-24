import 'package:party_engine/party_engine.dart';

/// Visual tutorial for Skull & Roses.
const GameTutorial skullTutorial = GameTutorial(
  summary:
      'Un mucchio di dischi coperti, un teschio nascosto e una promessa da '
      'mantenere: chi bluffa meglio vince il round.',
  duration: '10–20 min',
  difficulty: 'Facile',
  steps: [
    TutorialStep(
      emoji: '🎴',
      title: 'Quattro dischi a testa',
      text: 'Tre fiori e un teschio. Gli altri non sanno quale posi.',
    ),
    TutorialStep(
      emoji: '⬇️',
      title: 'Si posa a turno',
      text: 'Un disco coperto per turno, finché qualcuno non apre le offerte.',
    ),
    TutorialStep(
      emoji: '🗣️',
      title: 'Offri un numero',
      text: '"Scopro 3 fiori di fila": non puoi offrire più dei dischi sul tavolo.',
    ),
    TutorialStep(
      emoji: '✋',
      title: 'Passa o rilancia',
      text: 'Chi passa è fuori dal round. Resta l\'offerta più alta.',
    ),
    TutorialStep(
      emoji: '🔄',
      title: 'Scopri uno alla volta',
      text: 'Il primo disco deve essere tuo, poi scegli tu quali girare.',
    ),
    TutorialStep(
      emoji: '💀',
      title: 'Teschio: perdi un disco',
      text: 'Chi ha offerto e trova il teschio scarta un disco per sempre.',
    ),
    TutorialStep(
      emoji: '🏆',
      title: 'Due round e hai vinto',
      text: 'Chi vince il round apre il round successivo.',
    ),
  ],
  tips: [
    'Offrire 1 sembra sempre un bluff: se ci credono, il round è tuo.',
    'Conta i dischi sul tavolo: con 5 in gioco il rischio teschio è alto.',
    'Se hai posato il teschio, ricorda che il primo disco da scoprire è tuo.',
  ],
  fact: 'Chi resta solo con i dischi sul tavolo vince subito: nessuno può '
      'più sfidarlo.',
);
