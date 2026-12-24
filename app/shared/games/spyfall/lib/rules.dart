/// Regole e tutoriale di Spyfall, mostrati in app.
const String spyfallRules = r'''
# Spyfall

Tutti sanno dove sono, tranne uno. Si gioca in **4–8**: un giocatore è la
**spia** e non sa in quale dei 22 luoghi si trova; gli altri lo sanno e devono
parlarne senza rivelarlo. Se la spia viene scoperta vincono i giocatori, se
nessuno la scopre entro il tempo vince lei.

## Come si gioca

1. **Il luogo segreto** — Il telefono sceglie un luogo fra i 22 (Aeroporto,
   Banca, Cinema, Ospedale, Teatro, Università…) e una spia. Chi non è la spia
   legge il nome del luogo sulla propria schermata; la spia legge solo
   **"SEI LA SPIA"** con l'elenco completo dei luoghi.
2. **Il turno** — Il conto alla rovescia parte da **6 minuti** ed è visibile a
   tutti. A voce, i giocatori si fanno domande a vicenda: "che cosa stai
   facendo adesso?", "ti piace questo posto?", "quanto costa?". Le risposte
   devono essere brevi e vaghe: chi parla troppo fa capire il luogo alla spia.
3. **L'accusa** — In qualsiasi momento, durante il turno, **chiunque** può
   premere **Accusa**. Si apre la votazione e il tempo continua a correre.
4. **Il voto** — Ogni giocatore vota **una volta sola**: un altro giocatore
   oppure **nessuno**. Quando tutti hanno votato, il più votato viene accusato:
   - è davvero la spia → **vincono i giocatori**;
   - è un innocente → **vince la spia**;
   - parità di voti, o tutti hanno votato "nessuno" → **vince la spia**.
5. **L'ipotesi della spia** — In qualsiasi momento la spia può provare a dire
   **il luogo**: se indovina vince subito, se sbaglia vincono i giocatori.
6. **Tempo scaduto** — Se il conto alla rovescia arriva a zero prima di una
   accusa, **vince la spia**.

## Dettagli che contano

- Il voto vale anche per sé stessi: si può votare chiunque, anche il proprio
  nome.
- La votazione si apre **una sola volta** e il conto alla rovescia non si
  ferma: se scade mentre si vota, vince comunque la spia.
- La spia vede l'elenco di **tutti** i luoghi possibili: è l'unico modo che ha
  di provare a indovinare. Non vede nessun indizio su quale sia quello giusto.
- I voti sono segreti: ognuno vede solo il proprio, il resto del tavolo vede
  soltanto **chi ha già votato**.
- Le domande si fanno **a voce**: l'app tiene il tempo, i luoghi e i voti.
- Una partita è un round solo: per ricominciare si usa **Nuova partita** e il
  telefono ripesca luogo e spia.

## Consigli

- **Ai giocatori**: fate domande che solo chi è del posto capirebbe, ma non
  nominatelo mai. Un "ci torno spesso" vale più di un "qui dentro c'è troppo
  rumore".
- **Alla spia**: non rispondere per primo e non inventare troppo. Domanda tu,
  e impara dai dettagli che gli altri lasciano cadere.
- Non accusate subito: ogni accusa sbagliata è una vittoria regalata alla spia,
  e il tempo che avanza serve a raccogliere indizi.
- Se siete incerti, votate **nessuno**: una parità fa vincere la spia, ma un
  innocente accusato anche.
''';
