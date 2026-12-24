/// Regole e tutoriale di Coup, mostrati in app.
const String coupRules = r'''
# Coup

Un gioco di bluff e coltelli. Si gioca in **2–6** con 15 carte ruolo: 3 Duchi,
3 Killer, 3 Capitani, 3 Ambasciatori e 3 Contesse. Ognuno riceve **2 carte
coperte** (le sue "influenze") e **2 monete**. Vinci quando sei l'ultimo con
almeno una carta in mano.

## Come si gioca

1. **Dichiara un'azione** — Sul tuo turno scegli **una sola** azione. Non serve
   avere davvero il ruolo che nomini: puoi mentire, e sta agli altri scoprirti.
2. **Reddito** — Prendi **1 moneta**. Nessuno può sfidarti né bloccarti.
3. **Aiuto** — Prendi **2 monete**. Chiunque può bloccarti dichiarando il **Duca**.
4. **Tassa** — Dichiara il **Duca** e prendi **3 monete**. Sfidabile, non bloccabile.
5. **Assassinio** — Paga **3 monete**, dichiara il **Killer**: il bersaglio perde
   un'influenza. Sfidabile; il bersaglio può bloccarti con la **Contessa**.
6. **Ruba** — Dichiara il **Capitano**: prendi fino a **2 monete** dal bersaglio
   (se ne ha meno, prendi quelle). Sfidabile; si blocca con **Capitano** o
   **Ambasciatore**.
7. **Scambio** — Dichiara l'**Ambasciatore**: peschi 2 carte dal mazzo, tieni
   quelle che vuoi e rimetti le altre nel mazzo.
8. **Colpo di Stato** — Costa **7 monete**: il bersaglio perde un'influenza.
   Non è sfidabile e non si può bloccare. **Con 10 o più monete sei obbligato a
   fare un colpo.**
9. **Sfide** — Dopo ogni azione (o blocco) gli altri, in ordine di tavolo,
   possono **sfidare** o **passare**. Se qualcuno sfida, chi ha dichiarato il
   ruolo lo mostra:
   - **ce l'ha**: mostra la carta, la rimette nel mazzo (e ne pesca una nuova);
     chi ha sfidato perde un'influenza e l'azione va avanti.
   - **non ce l'ha**: perde un'influenza lui e **l'azione è annullata**.
10. **Blocchi** — Se l'azione si può bloccare, a turno gli altri possono
    dichiarare il ruolo che blocca. Anche il blocco si può sfidare: se il
    bloccante mente perde un'influenza e **l'azione passa lo stesso**; se dice
    la verità, chi lo sfida perde un'influenza e l'azione è annullata.
11. **Perdere un'influenza** — Non è il caso a decidere: **scegli tu** quale
    delle tue carte scoprire. Le carte scoperte finiscono negli scarti per
    sempre. Chi resta senza carte è fuori.

## Dettagli che contano

- Le monete per un **Assassinio** (3) o un **Colpo di Stato** (7) si pagano
  quando dichiari l'azione: se vieni sfidato e perdi, le monete restano spese.
- Il **Reddito** (+1) è l'unica azione che non si può contestare in nessun modo:
  se hai paura di bluffare, è sempre lì.
- Chi **blocca** un furto con il Capitano non deve avere il Capitano: può
  mentire anche lì, e la Contessa non blocca i furti (blocca solo l'Assassinio).
- Un blocco dichiarato **non** ferma il Colpo di Stato: quello non si blocca.
- Chi viene sfidato e dimostra di avere il ruolo **non** perde la carta: la
  rimette nel mazzo e ne pesca una nuova, quindi resta a 1 o 2 influenze.
- Alla fine di uno **Scambio** rimetti nel mazzo tante carte quante ne hai
  pescate: non puoi allungarti la mano.

## Consigli

- Bluffa sull'**Ambasciatore** presto: è il ruolo più comodo perché nessuno
  vuole sfidare uno scambio, e ti fa vedere due carte in più.
- Tieni d'occhio le monete: chi arriva a **7** può colpirti senza che tu possa
  fare nulla. Se lo lasci salire, il prossimo colpo è per te.
- Conta le carte **scoperte**: se tutti hanno già mostrato due Duchi, il terzo
  Duca è un bluff quasi certo — ma attento, il mazzo li rimescola.
- Sfidare un'azione che **non ti riguarda** costa un'influenza e non ti
  difende: sfida quando il bersaglio sei tu, o quando la posta è alta.
''';
