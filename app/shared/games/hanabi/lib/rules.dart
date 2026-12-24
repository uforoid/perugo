/// Regole e tutoriale di Hanabi, mostrati in app.
const String hanabiRules = r'''
# Hanabi

Un gioco **cooperativo**: tutti insieme costruite i fuochi d'artificio, e il
punteggio è **comune**. Si gioca in 2–5 e la particolarità è che vedi le carte
degli altri ma **non le tue**: l'unico modo per sapere che carte hai in mano
sono gli indizi che ti danno i compagni.

Il mazzo ha 5 colori (rosso, giallo, verde, blu, bianco) e per ogni colore le
carte **1, 1, 1, 2, 2, 3, 3, 4, 4, 5**: 50 carte in tutto.

## Come si gioca

1. **Distribuzione** — 5 carte a testa in 2–3 giocatori, 4 carte a testa in
   4–5. Ogni giocatore guarda le mani degli altri, mai la propria.
2. **Il tuo turno** — fai **una sola** di queste tre cose:
   - **Giocare** una carta: si posa solo se è il **numero successivo** del suo
     colore (il primo rosso deve essere l'1 rosso, poi il 2 rosso, e così via).
     Se è giusta va sulla pila, se è sbagliata va negli scarti e prendi un
     **segnalino errore**.
   - **Scartare** una carta: finisce negli scarti e tu **recuperi un segnalino
     indizio** (fino a 8).
   - **Dare un indizio** a un compagno: costa **un segnalino indizio** e
     indica un colore *oppure* un numero. Le carte di quel compagno che
     corrispondono vengono **segnate** con un segnalino, e il segnalino resta
     lì per tutti: anche tu vedi gli indizi che gli altri hanno ricevuto.
3. **Pesca** — dopo aver giocato o scartato, peschi una carta (se il mazzo non
   è finito). Dopo un indizio non si pesca.
4. **Fine partita** — il mazzo non si rimescola mai. Quando finisce, chi ha
   pescato l'ultima carta conclude il turno e **tutti gli altri giocano un
   ultimo turno**, poi la partita finisce. Finisce anche subito al **terzo
   errore**.
5. **Punteggio** — è la somma delle carte posate in ordine, da 0 a **25**.
   Tutti i 5 colori completi (1–5) sono il 25, la partita perfetta.

## Dettagli che contano

- **Non puoi indovinare dalla tua mano**: le carte che vedi sono degli altri.
  Se non hai indizi sulla tua mano, stai rischiando.
- **Un indizio vuoto è vietato**: non puoi dire "rosso" a chi non ha nessuna
  carta rossa. Il gioco te lo rifiuta.
- **Non puoi dare indizi a te stesso**, e con 0 segnalini indizio non puoi
  darne affatto: per questo scartare serve, perché rimette in circolo i
  segnalini.
- **Un errore costa più di una carta**: la carta sbagliata è persa per sempre
  (va negli scarti) *e* consuma uno dei 3 segnalini errore. Tre errori e la
  partita è persa.
- **Le carte in ordine sono uniche**: gli scarti non tornano. Se finite le 1
  rosse negli scarti, il rosso non si potrà mai completare.
- **Contate i 5**: se due 5 dello stesso colore sono già stati scartati o
  giocati, il secondo è carta morta.

## Consigli

- **Un indizio ben scelto dice più di un colore**: se il compagno ha due 2 di
  colori diversi, dì "2" e non "rosso".
- **Preferite gli indizi su carte giocabili subito**: un "1" a chi ha l'1 è un
  punto gratis, un "5" a chi ha il 5 non serve a nulla.
- **Scartate le carte morte**, cioè quelle il cui colore è già oltre quel
  numero: non le giocherete mai.
- **Non siate avari di indizi**: 8 segnalini sono tanti, e un errore costa
  molto più di un segnalino.
- **Chi ha la carta giusta gioca, gli altri scartano**: mentre qualcuno
  sistema il tavolo, gli altri fanno spazio e ricaricano i segnalini.
''';
