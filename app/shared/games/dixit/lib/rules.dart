/// Regole e tutoriale di Dixit, mostrati in app.
const String dixitRules = r'''
# Dixit

Un gioco di immaginazione e di intesa: un giocatore racconta una carta con un
indizio, gli altri nascondono la loro carta migliore tra le proprie e poi tutti
votano. Si gioca in **3–6 giocatori** con 36 carte illustrate, ognuna diversa.
Ogni round assegna punti a chi indovina e a chi riesce a farsi votare: vince la
partita chi arriva per primo a **20 punti**.

## Come si gioca

1. **Preparazione** — Si mescolano le 36 carte. Ognuno riceve **6 carte** (con
   5 o 6 giocatori **4 carte**), che tiene nascoste agli altri. Il **narratore**
   del primo round è il giocatore del primo posto; poi il ruolo gira in senso
   orario.
2. **Il racconto** — Il narratore sceglie **una carta** della sua mano e scrive
   un **indizio**: una parola o una frase, al massimo **80 caratteri**. La carta
   resta coperta, l'indizio lo vedono tutti.
3. **La scelta** — Ogni altro giocatore sceglie **in segreto** una carta della
   propria mano che secondo lui sta bene con quell'indizio. Le carte scelte non
   si vedono e non si sa di chi siano.
4. **Il tavolo** — Quando tutti hanno scelto, la carta del narratore e tutte le
   carte scelte vengono **mescolate insieme**: al centro ci sono tante carte
   copie quante sono i giocatori, in ordine casuale.
5. **Il voto** — Ogni giocatore che non è il narratore vota **una carta del
   tavolo**: quella che secondo lui è del narratore. **Non si può votare la
   propria**.
6. **Il risultato** — Si scoprono le carte, si vede di chi era ognuna e chi ha
   votato cosa. Poi si contano i punti e si passa al round successivo: le carte
   del tavolo vanno negli scarti, tutti ripescano fino ad avere di nuovo la mano
   piena, il narratore cambia.

## Come si segnano i punti

- **Se nessuno indovina** la carta del narratore (o se **tutti** la indovinano):
  il narratore prende **0 punti** e ogni altro giocatore ne prende **2**.
- **Se qualcuno indovina e qualcuno no**: il narratore prende **3 punti**, ogni
  giocatore che ha votato la carta giusta ne prende **3**, e ogni giocatore
  prende **1 punto per ogni voto** ricevuto sulla propria carta.
- Il narratore **non prende punti** dai voti sulla propria carta: quelli
  valgono solo per chi ha indovinato.
- I punti dei voti si contano **solo** quando qualcuno indovina e qualcuno no:
  se tutti indovinano o nessuno indovina, nessuno prende punti dai voti.

## Dettagli che contano

- Un indizio **vuoto** o più lungo di **80 caratteri** viene rifiutato: il
  narratore lo riscrive.
- Un indizio può essere una parola, una frase, un verso, un titolo: l'app non
  controlla il senso, solo la lunghezza.
- Il narratore **non vota** e non sceglie altre carte; chi non è narratore non
  può raccontare.
- Non puoi votare **la tua carta**: l'app te la mostra ma non te la fa votare.
- La carta del narratore è **nel tavolo** insieme alle altre: se nessuno la
  indovina, resta lì fino alla fine del round.
- Se il **mazzo finisce** (succede nelle partite lunghe), gli scarti vengono
  **rimescolati** e diventano il nuovo mazzo: si continua a giocare.
- Il round finisce **solo** quando tutti hanno votato: chi non vota blocca il
  tavolo, quindi l'app mostra sempre chi manca.
- Un solo round può decidere la partita: con 20 punti si vince **subito**, anche
  se più giocatori arrivano vicini.

## Consigli

- Un indizio **troppo ovvio** fa indovinare tutti e il narratore prende zero:
  un indizio **troppo oscuro** non lo indovina nessuno e prende zero lo stesso.
  Il punto giusto è un indizio che solo due o tre persone possono capire.
- Raccogliere **1 o 2 voti** sulla propria carta vale più di un round passato a
  caso: è lì che si fanno i punti che vincono la partita.
- Guarda il **mano degli altri in faccia**: chi ha riso o si è sporto sul
  tavolo mentre si votava ha quasi sempre scritto la carta giusta.
- Come narratore, scegli la carta che ti fa venire in mente qualcosa di
  personale: un ricordo vale più di una descrizione.
- Come elettore, vota la carta che **nessuno** poteva scegliere per caso: se
  stona con tutte le altre, è quella del narratore.
''';
