/// Regole e tutoriale di Love Letter, mostrati in app.
const String loveLetterRules = r'''
# Love Letter

Un gioco di deduzione e fortuna: corteggi la Principessa e cerchi di far
arrivare la tua lettera a destinazione. Si gioca in **2–4 giocatori** con 16
carte. Ogni round vinto vale un **favore** (una lettera consegnata): vince la
partita chi per primo ne conquista **7** in due, **5** in tre, **4** in quattro.

## Come si gioca

1. **Preparazione** — Si mescola il mazzo. Restano **coperte sul tavolo** 3
   carte in 2 giocatori, 1 carta in 3 giocatori, nessuna in 4. Poi ognuno
   riceve **1 carta** in mano.
2. **Il tuo turno** — Pesca una carta dal mazzo: ora hai **2 carte** in mano e
   ne **giochi una sola**, applicandone l'effetto. L'altra resta nascosta a te.
3. **Si passa il turno** — Al giocatore successivo ancora in gioco.
4. **Fine del round** — Il round finisce in due modi:
   - resta **un solo giocatore** in gioco: vince lui;
   - il **mazzo è finito**: vince chi ha in mano la carta di valore più alto
     (la Principessa batte tutto).
   Chi vince il round prende un **favore** e comincia il round successivo.

## Le carte

- **Guardia (valore 1)** — Scegli un altro giocatore e **nomina una carta**
  (non puoi nominare la Guardia). Se ce l'ha in mano, è **fuori dal round**.
  Se sbagli non succede nulla, ma gli altri hanno imparato qualcosa.
- **Sacerdote (valore 2)** — **Guardi in segreto** la mano di un altro
  giocatore: la carta la vedi solo tu, sul tuo telefono.
- **Barone (valore 3)** — Confronti la tua mano con quella di un altro
  giocatore: le due carte si mostrano al tavolo e **chi ha il valore più basso
  è fuori**. In caso di parità non succede nulla.
- **Ancella (valore 4)** — Sei **protetto**: nessuno può sceglierti come
  bersaglio (né con la Guardia, né col Sacerdote, Barone, Re o Principe) fino
  al **tuo prossimo turno**. Non protegge però dagli effetti che non hanno
  bersaglio.
- **Principe (valore 5)** — Scegli un giocatore, **anche te stesso**: scarta la
  carta che ha in mano e ne pesca una nuova dal mazzo. Se scarta la
  **Principessa**, quel giocatore è **fuori dal round**.
- **Re (valore 6)** — **Scambi** la tua mano con quella di un altro giocatore:
  ognuno resta con la carta dell'altro.
- **Contessa (valore 7)** — Non ha effetto. Serve a coprirti: se hai in mano
  **Contessa insieme a Re o Principe**, sei **obbligato a giocare la Contessa**.
- **Principessa (valore 8)** — Non ha effetto: se la **scarti sei fuori** dal
  round. È la carta più forte per il finale di mazzo, ma non puoi giocarla
  senza uscire.

## Dettagli che contano

- Con la **Contessa in mano** insieme a Re o Principe, l'app rifiuta ogni altra
  carta: la Contessa va giocata.
- L'**Ancella** ti protegge fino all'inizio del tuo turno successivo: appena
  peschi, la protezione sparisce.
- Se **tutti gli altri sono protetti** dall'Ancella, una carta con bersaglio
  (Guardia, Sacerdote, Barone, Re) si gioca lo stesso ma **non ha effetto**:
  non si resta mai bloccati.
- Il **Principe può bersagliare te stesso**: è il modo classico per scartare una
  carta scomoda, ma se ti fa scartare la Principessa sei fuori tu.
- Il **Barone** e la **Guardia che indovina** mostrano al tavolo la carta della
  vittima: quelle carte finiscono negli scarti e tutti le vedono.
- Quando un giocatore esce, la sua carta superstite va **scoperta** negli
  scarti: da quel momento è informazione pubblica.
- Se il mazzo finisce **con pari valore** in mano, vince chi ha scartato la
  carta di valore più alto durante il round; se siete ancora pari, vince il
  primo in ordine di turno.
- Tra i **2 giocatori** restano 3 carte coperte fuori dal round: le carte in
  gioco sono poche, quindi conviene contare.

## Consigli

- All'inizio il **Sacerdote** vale più di quanto sembri: sapere una carta ti
  dice subito che Guardia giocare più tardi.
- Non tenere la **Principessa** per il finale se il mazzo è quasi vuoto: se ti
  costringono a scartarla perdi il round.
- L'**Ancella** è la carta più difensiva: giocala quando hai in mano una carta
  forte da proteggere (Contessa o Principessa).
- Con la **Guardia**, se non hai indizi, nomina le carte forti (Principessa,
  Contessa, Re): sono quelle che gli altri tengono in mano più a lungo.
- Ricorda cosa è già finito negli **scarti**: se due Guardie sono già uscite,
  le possibilità che ti indovinino calano.
''';
