/// Regole e tutoriale di Secret Hitler, mostrati in app.
const String secretHitlerRules = r'''
# Secret Hitler

Un gioco di bluff e sotterfugi per **5–10 giocatori**. Al tavolo ci sono due
fazioni: i **Liberali** e i **Fascisti**, con **Hitler** dalla parte dei
Fascisti. Nessuno dichiara il proprio ruolo: si discute, si accusa, si vota.
A ogni turno un governo (Presidente + Cancelliere) promulga una politica
segreta. I Liberali vincono promulgando **5 politiche liberali** o
**giustiziando Hitler**; i Fascisti vincono con **6 politiche fasciste**, o
eleggendo **Hitler Cancelliere** quando in tavola ci sono già 3 politiche
fasciste.

## I ruoli

- **Liberale** — non sa nulla di nessuno. Il suo unico strumento è il
  ragionamento e il voto.
- **Fascista** — sa chi sono gli altri Fascisti **e chi è Hitler**. In 5–6
  giocatori è uno solo; in 7–8 sono due; in 9–10 sono tre.
- **Hitler** — con **5 o 6 giocatori** conosce i Fascisti; con **7 giocatori o
  più** non conosce nessuno e deve farsi riconoscere da loro. Non usa poteri:
  vince se viene eletto Cancelliere con 3 fasciste in tavola.

## Come si gioca

1. **Il Presidente candida un Cancelliere** — La presidenza gira intorno al
   tavolo, un giocatore alla volta. Il Presidente indica un solo nome. Non può
   candidare **se stesso**, né chi è stato **Cancelliere nel governo
   precedente**, e — con **più di 5 giocatori** — nemmeno chi è stato
   **Presidente** nel governo precedente.
2. **Il tavolo vota** — Tutti votano **sì** o **no**, compresi Presidente e
   candidato. Serve la **maggioranza stretta**: un pareggio vale come rifiuto.
   I voti sono **pubblici**: li vedono tutti, e restano nella storia del voto.
3. **Se il voto passa** — Il governo è eletto. Se in tavola ci sono **3 o più
   politiche fasciste** e il Cancelliere appena eletto è **Hitler**, i Fascisti
   vincono **subito**.
4. **Il Presidente pesca 3 politiche** — Le vede solo lui, e ne **scarta una**
   coperta. Le altre due passano al Cancelliere.
5. **Il Cancelliere promulga** — Delle due politiche ricevute ne **promulga
   una** (e scopre l'altra scartandola). La politica va in tavola: tutti ne
   vedono il colore, nessuno sa cosa è passato per le mani degli altri.
6. **Se il voto viene respinto** — Il contatore delle **elezioni fallite**
   sale di uno e la presidenza passa al giocatore successivo. Dopo **3
   elezioni fallite di fila** la politica in cima alla pila viene promulgata
   **automaticamente**, senza alcun potere, e il contatore torna a zero.
7. **Poteri presidenziali** — Solo le politiche **fasciste** concedono un
   potere, e solo al Presidente che le ha fatte promulgare. I poteri dipendono
   dal numero di giocatori:
   - **5–6 giocatori**: 3ª fascista → **Sbirciata**, 4ª → **Indagine**,
     5ª → **Esecuzione**;
   - **7 o più giocatori**: 3ª fascista → **Indagine**, 4ª → **Esecuzione**,
     5ª → **Esecuzione**.
   Le politiche liberali non danno nessun potere.

## I poteri

- **Sbirciata (3ª politica fascista con 5–6 giocatori)** — Il Presidente guarda
  le **tre politiche in cima** alla pila senza toccarle e senza scartarne
  nessuna. Solo lui le vede: al tavolo può dire la verità o mentire.
- **Indagine (3ª con 7+ giocatori, 4ª con 5–6)** — Il Presidente sceglie un
  giocatore e ne guarda la **tessera di partito**: scopre se è Fascista o
  Liberale. Solo lui vede la risposta. **Hitler risulta un Fascista**, mai
  "Hitler": il Presidente non può distinguerlo. Il tavolo sa chi è stato
  indagato, ma non cosa è uscito.
- **Esecuzione (4ª e 5ª fascista con 7+ giocatori, 5ª con 5–6)** — Il
  Presidente sceglie un giocatore: quel giocatore è **fuori dalla partita**
  (non vota più, non può essere candidato, non torna). Se è **Hitler**, i
  Liberali vincono subito. Un Presidente non può giustiziare se stesso.

## Come si vince

- **5 politiche liberali** in tavola → vincono i **Liberali**.
- **Hitler giustiziato** → vincono i **Liberali**.
- **6 politiche fasciste** in tavola → vincono i **Fascisti**.
- **Hitler eletto Cancelliere** con 3 o più politiche fasciste già in tavola →
  vincono i **Fascisti**.
- Alla fine tutti i ruoli vengono svelati.

## Dettagli che contano

- Il **mazzo** contiene 11 politiche fasciste e 6 liberali. Quando ne restano
  meno di 3, gli scarti si rimescolano e diventano il nuovo mazzo: contare le
  politiche lette è parte del gioco.
- Il **Cancelliere** non può essere due volte di fila (nemmeno se il governo
  precedente è caduto per un voto respinto). È l'unico limite che vale sempre.
- Un governo respinto **non** fa passare il turno al Cancelliere precedente:
  la presidenza gira, il Cancelliere resta lo stesso fino al prossimo governo
  eletto.
- Il voto è **pubblico**: chi vota no e poi si lamenta del governo che ha
  contribuito a far cadere se lo ricorderanno tutti.
- Il potere dell'Indagine **non** basta a riconoscere Hitler: chi risulta
  Fascista potrebbe essere Hitler, e questo cambia molto nel finale.
- Se il tavolo è ridotto a pochi giocatori i divieti di candidatura si
  allentano quanto basta perché esista sempre un candidato.

## Consigli

- Conta le politiche fasciste in tavola: alla **3ª** arriva la Sbirciata (o
  l'Indagine, se siete 7 o più), alla **4ª** l'Indagine (o l'Esecuzione) e alla
  **5ª** l'Esecuzione. Se hai un sospetto su Hitler, quel momento è l'ultima
  occasione per fermarlo.
- Da Presidente, se hai tre fasciste in mano non puoi salvare il tavolo: scegli
  **quale** fascista passare e ricorda che il Cancelliere potrebbe non essere
  del tuo partito.
- I Fascisti mentono poco e in modo coerente: dire "mi hanno dato due liberali"
  quando il governo non ha promulgato nulla di liberale si scopre in fretta.
- Non votare sempre sì: 3 elezioni fallite regalano una politica senza poteri,
  che a volte è esattamente quello che serve ai Liberali.
- Come Hitler, non prenderti il Cancellierato con 3 fasciste in tavola: faresti
  vincere i tuoi, sì, ma solo se il tavolo non ha capito chi sei.
''';
