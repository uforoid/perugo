/// Regole e tutoriale di Codenames, mostrati in app.
const String codenamesRules = r'''
# Codenames

Due squadre, una griglia di **25 parole** e una chiave segreta. Il capitano di
ogni squadra vede dove sono le proprie parole e dà un indizio fatto di **una
parola e un numero**; i suoi compagni devono indovinare quali carte sono loro.
Chi scopre tutte le proprie parole vince. Si gioca in **4–8 giocatori**.

## Come si gioca

1. **Le squadre** — I giocatori si dividono in due squadre per ordine di
   seduta: la prima metà è **Blu**, la seconda è **Rossa**. In ogni squadra il
   **primo** giocatore è il **capitano** (spymaster), gli altri sono **agenti**.
   Con un numero dispari di giocatori una squadra ha un giocatore in meno.
2. **La chiave** — Sulla griglia 5×5 ci sono 25 parole. La chiave assegna
   **9 parole ai Blu**, **8 ai Rossi**, **7 neutre** e **1 assassino**. Solo i
   due capitani vedono la chiave: per gli agenti le carte coperte sono tutte
   uguali.
3. **L'indizio** — Comincia il capitano dei Blu. Nel suo turno il capitano
   scrive **una sola parola** (al massimo 40 caratteri) e un **numero maggiore
   di zero**, mai più grande delle carte che restano alla sua squadra: la parola
   deve richiamare le proprie carte, il numero dice quante. Per esempio
   "animale 2".
4. **Indovinare** — Gli agenti della squadra di turno (anche il capitano può
   toccare) scelgono una carta coperta per volta. Il numero dell'indizio serve
   a contare: si hanno a disposizione **numero + 1 tentativi**.
   - Carta della **propria squadra**: si scopre e si continua.
   - Carta **neutra**: si scopre e il turno passa all'altra squadra.
   - Carta **dell'altra squadra**: si scopre, la guadagna l'avversario e il
     turno passa a lui.
   - Carta **assassino**: si scopre e la tua squadra **perde subito**.
5. **Fine del turno** — Il turno finisce quando la squadra ha finito i
   tentativi, quando scopre una carta che non è sua, oppure quando decide di
   fermarsi. La squadra può sempre dire **"basta"** e passare la mano.
6. **Vittoria** — Vince la squadra che scopre tutte le proprie parole: 9 per i
   Blu, 8 per i Rossi.

## Dettagli che contano

- Il **capitano non può indovinare al posto degli agenti**? Sì che può: durante
  il turno della sua squadra ogni membro, capitano compreso, può toccare una
  carta. Solo il capitano però può dare l'indizio.
- Se il **capitano sparisce** (telefono perso) la squadra non resta bloccata: il
  primo compagno ancora in gioco prende il suo posto e vede la chiave.
- Il numero dell'indizio **non è un obbligo**: puoi fermarti prima. Serve a
  dare un tetto ai tentativi, non un minimo.
- Puoi anche indovinare una carta in più rispetto al numero: per questo i
  tentativi sono **numero + 1**. Se il numero era 2, hai 3 carte.
- Se sbagli e scopri una carta dell'altra squadra, **gliela regali**: quella
  carta vale per loro e non tornano più indietro.
- L'assassino **non è un rischio calcolato**: se lo scopri hai perso la partita
  in quel momento, anche se ti restavano otto carte buone.
- Le carte già scoperte **non si possono ritoccare**: il colore resta pubblico.
- Chi non è della squadra di turno non può toccare nulla: né indizi, né carte.

## Consigli

- Come capitano, **una parola e un numero**: il numero alto è comodo per il tuo
  team ma rischia di più. Il numero 1 è quasi sempre una trappola o una
  precisione chirurgica.
- State attenti ai **colori avversari**: una parola che assomiglia alle vostre
  può nascondere una carta rossa. Se siete in dubbio, fermatevi prima.
- Non toccate mai una carta che potrebbe essere l'assassino: meglio un turno
  perso che la partita.
- Il capitano deve pensare anche a cosa vede l'altra squadra: i loro indizi
  rivelano quale zona della griglia stanno guardando.
- Contate le carte già uscite: quando i Rossi hanno trovato le loro 8, il
  prossimo errore dei Blu è decisivo.
''';
