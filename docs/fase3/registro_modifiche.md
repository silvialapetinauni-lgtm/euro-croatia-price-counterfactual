# Fase 3 — Registro delle modifiche

Correzioni di bug fatte durante la Fase 3, dopo il congelamento delle scelte (tag
`scelte-congelate-2026-10-28`). Ogni voce dice cosa è cambiato, perché, in quale PR, e se la correzione è
stata fatta prima o dopo aver visto le stime che tocca. Le scelte di `docs/scelte_cv.md` non si cambiano
qui.

| Data | Script | Cosa è cambiato | Perché | PR | Prima o dopo aver visto le stime |
|---|---|---|---|---|---|
| 6 novembre 2026 | `15_bai_ng.R` | Tolte due parentesi in più (controllo D e tabella di sintesi) | Errore di sintassi (due parentesi), corretto prima che venisse stampata o salvata qualsiasi stima; il primo lancio si era fermato dopo i controlli A–C. I controfattuali erano già calcolati in memoria (servono ai controlli B e C), ma non mostrati; l'effetto medio non era ancora calcolato | #29 | prima |
| 6 novembre 2026 | `15_farmtreat.R` → `18_farmtreat.R` | Step 3.2 (branch `claude/happy-clarke-unoeti`, mai unito) portato su questo branch per lo step 3.5: script rinominato in `18_farmtreat.R` (il 15 era già `15_bai_ng.R` su `main`), file dei controlli `controlli_15_farmtreat.txt` → `controlli_18_farmtreat.txt` (cambiata solo l'intestazione con il nome dello script), sezione "Inferenza a blocchi" di `scelte_cv.md` rinumerata da 7 a 8 (testo invariato, ancora da approvare dal gruppo). Nessuna riga di calcolo cambiata, script non rieseguito: gli input (`data/processed`, output della Fase 2, `R/config.R`) sono identici a quelli del 31 ottobre | conflitto di numerazione con lo step 3.3, nato sul `main` dopo il 31 ottobre | PR dello step 3.5 | dopo (le stime del 3.2 erano già state prodotte il 31 ottobre; nessun numero cambia) |
