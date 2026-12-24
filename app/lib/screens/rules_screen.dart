import 'package:flutter/material.dart';

/// Player-facing summary of the official Perudo rules used by the engine.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = <(String, List<String>)>[
      (
        'Obiettivo',
        [
          'Resta l\'unico giocatore con dadi in gioco.',
          'Si gioca in 2–6 persone, ognuna con 5 dadi (al massimo 5 in tutta la partita).',
        ]
      ),
      (
        'Round',
        [
          'Tutti tirano i propri dadi sotto il bicchiere, senza farli vedere.',
          'Li guardi solo tu. Il primo giocatore dichiara quanti dadi di un certo valore pensa ci siano sul tavolo, contando TUTTI i dadi.',
          'La dichiarazione è un minimo: "7 × 4" significa almeno 7 dadi da 4.',
        ]
      ),
      (
        'Paco (il jolly)',
        [
          'La faccia con Paco vale come jolly: conta come il valore dichiarato.',
          'Non si può aprire un round dichiarando Paco (tranne nel round Palifico).',
          'Per passare a Paco servono almeno metà dei dadi dichiarati (arrotondati per eccesso): da 8 × 6 → almeno 4 Paco.',
          'Per tornare ai numeri dopo i Paco serve il doppio + 1: da 4 Paco → almeno 9 di un numero.',
        ]
      ),
      (
        'Il tuo turno',
        [
          'Rilancia: più dadi (qualsiasi valore) oppure stesso numero di dadi con valore più alto.',
          'Dubito ("Dudo"): metti in dubbio l\'ultima dichiarazione. Si scoprono i dadi: se la dichiarazione regge, chi ha dubitato perde un dado; se non regge, la perde chi ha dichiarato.',
          'Chi perde un dado lo restituisce al sacchetto e apre il round successivo. Chi resta senza dadi è eliminato e il round dopo parte dal giocatore alla sua sinistra.',
        ]
      ),
      (
        'Palifico (ultimo dado)',
        [
          'Chi perde il quarto dado (resta con 1) annuncia "Palifico": il round successivo è un round Palifico, con regole speciali.',
          'Nel round Palifico i Paco NON sono jolly e si può solo aumentare la quantità, non cambiare il valore.',
          'Chi ha già avuto il proprio round Palifico può cambiare valore anche nei round Palifico altrui.',
          'Il Palifico non si applica quando restano solo 2 giocatori in partita.',
        ]
      ),
      (
        'Calza (variante esperta)',
        [
          'Dopo una dichiarazione, qualsiasi giocatore tranne chi deve giocare può dire "Calza!" se pensa che il numero dichiarato sia ESATTO.',
          'Se ha ragione recupera un dado (massimo 5); se sbaglia ne perde uno. Si scoprono subito i dadi.',
          'Non si usa nei round Palifico né quando restano 2 giocatori.',
        ]
      ),
      (
        'Come si gioca in LAN',
        [
          'Un telefono crea la partita e diventa l\'host: gli altri si collegano al suo stesso hotspot/Wi-Fi.',
          'Gli altri telefoni toccano «Cerca partite»: l\'host viene trovato automaticamente sulla rete locale.',
          'Non serve internet: tutto passa dall\'hotspot.',
        ]
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Regole di PerUgo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final s in sections) ...[
            Text(s.$1, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            for (final line in s.$2)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(line)),
                  ],
                ),
              ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
