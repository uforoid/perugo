/// Regole e tutoriale di Skull & Roses, mostrati in app.
const String skullRules = r'''
# Skull & Roses

Un gioco di bluff e coraggio. Ogni giocatore ha **4 sottobicchieri**: 3 fiori e
1 teschio. Si gioca in 3–6 e vince chi conquista **2 round**.

## Come si gioca

1. **Posare** — A turno, partendo dal primo giocatore, ognuno mette un
   sottobicchieri **coperto** sul tavolo. Scegli tu quale: gli altri non vedono
   se è un fiore o il teschio.
2. **Offrire** — Al posto di posare, sul tuo turno puoi **offrire un numero**:
   "posso scoprire N fiori di fila senza mai trovare un teschio".
   - Non puoi offrire se non hai ancora posato almeno un disco.
   - Non puoi offrire più dei dischi presenti sul tavolo.
   - Il numero deve essere più alto dell'offerta precedente.
3. **Rilanciare o passare** — Gli altri, in ordine, rilanciano o passano.
   Chi passa è fuori dal round. Quando tutti hanno passato, chi ha offerto di
   più deve scoprire.
4. **Scoprire** — Chi ha offerto gira i dischi **uno alla volta**:
   - il **primo** deve essere un disco suo;
   - poi sceglie liberamente fra quelli ancora coperti.
   Se trova solo fiori fino al numero dichiarato, **vince il round**.
   Se trova un teschio, **fallisce** e deve scartare uno dei suoi dischi
   (quel disco esce dal gioco per sempre).

## Dettagli che contano

- I dischi si **scoprono uno per uno**: puoi fermarti a pensarci, ma se il
  primo è un teschio non c'è scampo.
- Chi **vince il round** comincia il successivo. Dopo un fallimento comincia
  il giocatore alla sinistra di chi ha fallito.
- I dischi **scartati non tornano**: se perdi tutti i dischi sei fuori.
- Chi resta solo al tavolo con i dischi vince la partita.

## Consigli

- Offrire **1** è quasi sempre un bluff: se gli altri ci credono, il round è tuo.
- Conta i dischi sul tavolo: se sono 5 e tutti hanno posato, il rischio di
  teschio è alto.
- Se hai già posato il teschio, il primo disco che scopri è il tuo: mettilo al
  sicuro evitando di offrire troppo.
- Chi offri per primo in un round è anche il primo a rischiare: a volte
  conviene lasciar salire l'offerta.
''';
