/// Regole e tutoriale di Wavelength, mostrati in app.
const String wavelengthRules = r'''
# Wavelength

Un gioco **cooperativo** di sintonia. Si gioca in 3–8, tutti dalla stessa parte:
c'è **un solo punteggio per tutta la squadra**. A ogni round uno di voi diventa
l'**indovino**, vede un bersaglio nascosto su una scala e deve far indovinare
agli altri dove si trova. L'obiettivo è arrivare a **20 punti** (la partita
finisce comunque dopo 8 round).

## Come si gioca

1. **La scala** — L'app pesca una carta con due estremi opposti, per esempio
   *Buono* ↔ *Cattivo* oppure *Caldo* ↔ *Freddo*. Ogni cosa del mondo può stare
   in un punto qualsiasi da 0 a 100 di quella scala.
2. **L'indovino vede il bersaglio** — Il ruolo gira in senso orario, un round a
   testa. Solo l'indovino vede una **cuneo luminoso**: la fascia della scala
   dove secondo l'app si trova la risposta giusta. Gli altri vedono solo la
   carta e i due estremi.
3. **L'indizio** — L'indovino scrive **una frase di massimo 60 caratteri**: un
   esempio, una Persona, un oggetto, un ricordo. Deve far capire dove sta il
   bersaglio senza dire il numero.
4. **Le stime** — Tutti gli altri scelgono in segreto un numero da **0 a 100** e
   lo confermano. Ogni giocatore può stimare **una volta sola**.
5. **La lancetta** — Quando tutti hanno stimato, l'app calcola la **media
   aritmetica** delle stime (arrotondata): quella è la posizione della
   lancetta della squadra.
6. **Il punteggio** — Si guarda la distanza fra lancetta e bersaglio:

   - distanza **fino a 5** → **4 punti**
   - fino a **10** → **3 punti**
   - fino a **15** → **2 punti**
   - fino a **20** → **1 punto**
   - oltre 20 → **0 punti**

   I punti si sommano al totale della squadra, uguale per tutti.
7. **Si ricomincia** — Chiunque può toccare *Prossimo round*: l'indovino passa al
   giocatore successivo e si pesca una carta nuova.

## Dettagli che contano

- Il **bersaglio non si vede mai** finché non è il momento del risultato: né
  nell'indizio né durante le stime. La media compare solo quando tutti hanno
  votato, così nessuno può copiare.
- Le **stime restano segrete** fino alla fine del round: mentre il round è
  aperto si vede solo **quanti** hanno già stimato, non **cosa**. Ognuno vede
  la propria stima sul proprio telefono; tutte le stime compaiono insieme al
  risultato. Così l'ultimo a stimare non può tirare la media dalla parte
  giusta.
- Nessuno può stimare **al posto dell'indovino**: lui ha già parlato con
  l'indizio.
- Un indizio **vuoto** o più lungo di 60 caratteri viene rifiutato dall'app.
- Il round finisce **solo** quando tutti hanno stimato: non ci sono timer.
- La partita finisce quando la squadra arriva a **20 punti** (vittoria) oppure
  dopo **8 round**: in quel caso il risultato è il punteggio raggiunto.

## Consigli

- Pensa a **un esempio estremo ma non troppo**: se il bersaglio è a 70, un
  esempio perfettamente a 70 è già troppo facile da sbagliare; uno a 85 sposta
  tutti verso l'alto.
- L'indovino deve tarare l'indizio **sulla squadra**: un riferimento che solo tu
  conosci vale zero punti.
- Se il cuneo è vicino a un estremo, usa un esempio **quasi assurdo**: è più
  chiaro di uno "medio".
- Chi stima per ultimo **non** vede le stime degli altri: ognuno posiziona la
  propria lancetta alla cieca, e la media si scopre solo alla fine.
- Non serve essere tutti d'accordo: la media premia la **direzione** giusta, non
  la precisione di una singola stima.
''';
