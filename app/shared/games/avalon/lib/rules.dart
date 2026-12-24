/// Regole e tutoriale di The Resistance: Avalon, mostrati in app.
const String avalonRules = r'''
# The Resistance: Avalon

Un gioco di bluff e tradimenti per **5–10 giocatori**. Il tavolo si divide in
due fazioni: i **Buoni** (Merlino, Percival e i Fedeli di Artù) e i **Malvagi**
(l'Assassino, Morgana, Mordred e Oberon). Nessuno rivela il proprio ruolo:
si discute, si accusa, si vota. I Buoni vincono se **3 missioni su 5**
riescono; i Malvagi vincono se **3 missioni falliscono**, oppure se il tavolo
**rifiuta 5 proposte di fila**.

## I ruoli

- **Merlino** (Buono) — vede chi sono i Malvagi, **tranne Mordred**.
- **Percival** (Buono) — vede Merlino e Morgana, ma **non sa chi è dei due**.
- **Fedele di Artù** (Buono) — non vede nulla: la sua arma è il ragionamento.
- **Assassino** (Malvagio) — alla fine, se i Buoni vincono, ha un ultimo colpo:
  se indovina Merlino vincono i Malvagi.
- **Morgana** (Malvagio) — appare a Percival come Merlino.
- **Mordred** (Malvagio) — non è visto da Merlino.
- **Oberon** (Malvagio) — **non vede nessuno e non è visto da nessuno**: gioca
  da solo, anche contro i suoi.

I Malvagi si riconoscono fra loro (tranne Oberon) e per questo sanno chi
colpire e chi salvare.

## Come si gioca

1. **Il capo propone la squadra** — A turno uno dei giocatori è il capo: sceglie
   esattamente il numero di giocatori previsto per la missione in corso (2 o 3
   nelle prime missioni, fino a 5 nelle ultime). Può metterci dentro chi vuole,
   anche se stesso.
2. **Si vota la proposta** — **Tutti** votano sì o no, compresi i membri della
   squadra e il capo. Serve la **maggioranza stretta**: un pareggio vale come
   rifiuto. I voti sono pubblici, li vedono tutti.
3. **Se la proposta è rifiutata** — Il comando passa al giocatore successivo,
   che fa una nuova proposta. **5 rifiuti di fila** e i Malvagi vincono subito.
4. **Se la proposta è approvata** — Solo i membri della squadra scelgono in
   segreto: **riuscita** o **fallita**. I Buoni **non possono** far fallire una
   missione: se ci provano, la mossa viene rifiutata. Basta un solo fallimento
   perché la missione fallisca, **tranne nella quarta missione con 7 o più
   giocatori**: lì servono **due** carte fallimento.
5. **Si passa alla missione successiva** — Il comando va al giocatore dopo il
   capo, i rifiuti tornano a zero e si riparte dal punto 1. Il tavolo sa solo se
   la missione è riuscita o fallita: **non** chi ha giocato la carta fallimento.
6. **Fine partita** — 3 missioni fallite: vincono i Malvagi. 3 missioni
   riuscite: i Buoni hanno vinto, ma l'**Assassino** indica un giocatore. Se è
   Merlino vincono i Malvagi, altrimenti vincono i Buoni. A quel punto tutti i
   ruoli vengono svelati.

## Dettagli che contano

- Un pareggio nel voto **non** approva nulla: 2 sì e 2 no è un rifiuto.
- Il capo è obbligatorio: nessuno può proporre la squadra al posto suo.
- Anche i Malvagi possono votare sì a una squadra tutta buona: a volte conviene
  far riuscire una missione per non farsi scoprire.
- Merlino sa molto, ma se parla troppo l'Assassino lo trova: è il sale del gioco.
- La missione si decide **in contemporanea**: nessuno vede la scelta degli
  altri membri finché la missione non è chiusa.
- Se i Buoni arrivano a 3 missioni riuscite, la partita **non è finita**:
  aspettate sempre il colpo dell'Assassino. Se l'Assassino ha lasciato il
  tavolo il colpo passa a un altro Malvagio ancora in gioco.

## Consigli

- Conta le missioni: se i Malvagi hanno già 2 successi, la missione in corso è
  l'ultima occasione per fermarli.
- Una squadra approvata con troppa facilità spesso nasconde un Malvagio dentro.
- Come Malvagio, non far fallire tutte le missioni: un solo fallimento basta e
  un membro "pulito" resta credibile per il futuro.
- Come Percival, proteggi Merlino senza nominarlo: due candidati bastano a
  confondere Morgana.
- Ricorda i rifiuti: a 4 rifiuti il prossimo voto consegna la vittoria ai
  Malvagi, anche se nessuna missione è ancora fallita.
''';
