# Fase 3 — Registro delle modifiche

Correzioni di bug fatte durante la Fase 3, dopo il congelamento delle scelte (tag
`scelte-congelate-2026-10-28`). Ogni voce dice cosa è cambiato, perché, in quale PR, e se la correzione è
stata fatta prima o dopo aver visto le stime che tocca. Le scelte di `docs/scelte_cv.md` non si cambiano
qui.

| Data | Script | Cosa è cambiato | Perché | PR | Prima o dopo aver visto le stime |
|---|---|---|---|---|---|
| 6 novembre 2026 | `15_bai_ng.R` | Tolte due parentesi in più (controllo D e tabella di sintesi) | Errore di sintassi (due parentesi), corretto prima che venisse stampata o salvata qualsiasi stima; il primo lancio si era fermato dopo i controlli A–C. I controfattuali erano già calcolati in memoria (servono ai controlli B e C), ma non mostrati; l'effetto medio non era ancora calcolato | #29 | prima |
