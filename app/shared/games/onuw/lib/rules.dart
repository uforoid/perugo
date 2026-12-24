/// Regole e tutoriale di One Night Ultimate Werewolf, mostrati in app.
const String onuwRules = r'''
# One Night Ultimate Werewolf

Un gioco di deduzione in **una sola notte**. Ogni giocatore riceve una carta
ruolo, tre carte restano coperte al **centro** del tavolo. Di notte i ruoli si
svegliano uno alla volta e **si scambiano le carte**: quello che credevi di
essere al mattino potrebbe non essere più vero. Di giorno si discute cinque
minuti, poi si vota **una sola volta**. Si gioca in 3–10.

**Come si vince:** se il giocatore più votato è un **lupo**, vince tutto il
**villaggio**. Se non viene eliminato nessun lupo (compreso il caso in cui il
voto finisce in parità), vincono i **lupi**.

## I ruoli

- **Lupo (2 carte)** — Di notte riconosce l'altro lupo. Di giorno deve bluffare
  e far votare un innocente.
- **Veggente** — Di notte guarda la carta di **un giocatore** oppure **due
  carte al centro**.
- **Ladro** — Di notte può scambiare la propria carta con quella di un altro
  giocatore: guarda la carta nuova e gioca quella.
- **Disturbatore** — Di notte scambia le carte di **due altri giocatori**, senza
  guardarle. Non sa cosa ha cambiato.
- **Ubriaco** — Di notte scambia la propria carta con una carta del centro,
  **senza guardarla**: al mattino non sa più chi è.
- **Villico** — Nessun potere. Discute, ascolta e vota.

## Come si gioca

1. **Distribuzione** — Ogni giocatore riceve una carta coperta. Le tre carte
   avanzate vanno al centro, coperte: nessuno le guarda. Ognuno guarda solo la
   propria carta.
2. **La notte** — I passi si fanno **sempre in questo ordine**, e chi non è di
   turno tiene gli occhi chiusi (l'app dice *chiudi gli occhi* a tutti gli
   altri). Un passo si salta da solo se quel ruolo non è fra i giocatori.
   - **Lupi** — I lupi si riconoscono: ognuno vede chi è l'altro lupo.
   - **Veggente** — Guarda la carta di un giocatore o due carte del centro. Il
     risultato è privato: solo lui lo vede.
   - **Ladro** — Può scambiare la propria carta con quella di un altro e poi
     guarda la carta che ha preso. Può anche non scambiare nulla.
   - **Disturbatore** — Scambia le carte di due altri giocatori, senza
     guardarle. Chi viene scambiato non sa di esserlo stato.
   - **Ubriaco** — Scambia la propria carta con una carta a caso del centro e
     non guarda: non saprà che ruolo ha.
   Chi ha agito conferma con *fatto* e si passa al ruolo successivo: se
   qualcuno non conferma, dopo un minuto il passo scade da solo e la notte va
   avanti.
3. **Il giorno** — Si discute per **5 minuti** (300 secondi). Il tempo scorre
   sullo schermo di tutti: quando arriva a zero si passa al voto. Se il tavolo
   è pronto prima, ogni giocatore può chiedere il voto subito e si va avanti
   appena tutti hanno detto sì.
4. **Il voto** — Ogni giocatore vota **un solo giocatore** (oppure si astiene
   con *nessuno*). Quando tutti hanno votato si contano i voti: il più votato
   viene eliminato, **in caso di parità non viene eliminato nessuno**.
5. **La rivelazione** — Si scoprono tutte le carte e si guarda quella del
   giocatore eliminato: se è un lupo vince il villaggio, altrimenti vincono i
   lupi.

## Dettagli che contano

- **La tua carta può cambiare.** Se il ladro, il disturbatore o l'ubriaco
  scambiano la tua carta, tu non te ne accorgi: continui a credere di essere
  quello che hai visto all'inizio. Per questo al momento del voto conta il
  ruolo **vero**, non quello che dichiari.
- **I lupi sono sempre due**, ma uno dei due potrebbe non essere più un lupo
  dopo gli scambi: è il motivo per cui il ladro che ruba la carta di un lupo
  può diventare il bersaglio perfetto.
- **Il centro non vota e non parla.** Le tre carte coperte servono a rendere
  incerto il conto dei ruoli: il veggente che guarda al centro impara due
  carte, non tre.
- **Chi non ha un ruolo attivo aspetta.** Se non sei né lupo né veggente né
  ladro né disturbatore né ubriaco, di notte non fai nulla: ascolta i rumori.
- **Il pareggio salva i lupi.** Se il voto si divide, nessuno viene eliminato e
  vincono i lupi: non basta "sporcare" il voto, bisogna concentrarlo.
- **L'astensione non conta.** Chi vota *nessuno* non aiuta a eliminare nessuno:
  il più votato fra i giocatori indicati viene eliminato comunque.

## Consigli

- **Parla prima di votare, non dopo.** Con una sola notte, le informazioni sono
  poche: il veggente e il ladro devono decidere se dire la verità o mentire per
  proteggersi.
- **Diffida delle dichiarazioni troppo precise.** "Ho guardato al centro e non
  c'erano lupi" è esattamente quello che direbbe un lupo.
- **Se sei il ladro**, ricorda che la carta che hai preso è quella che conta:
  se hai preso un lupo, al voto sei un lupo anche tu.
- **Se sei l'ubriaco**, non sai chi sei: dichiaralo subito, così il villaggio
  non spreca il voto su di te.
- **Concentra i voti.** Un pareggio è una vittoria dei lupi: se il tavolo è
  diviso, convincete gli indecisi prima di votare.
''';
