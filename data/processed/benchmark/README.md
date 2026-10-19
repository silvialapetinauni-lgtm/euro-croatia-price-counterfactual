# `benchmark/` — benchmark a bassa dimensione

La stessa voce della serie croata negli altri 25 paesi: circa 25 predittori, per l'OLS di confronto.
Destagionalizzati con 12 medie su tutto il campione 2005–2025, **non** standardizzati (punti percentuali).

| File | Contenuto | Step |
|---|---|---|
| `benchmark_TOTAL_destag` | indice generale (TOTAL) dei 25 paesi | **Fase 2 e 3**: benchmark per HR_TOTAL |
| `benchmark_CP111_destag` | ristoranti e bar (CP111) dei 25 paesi | **Fase 2 e 3**: benchmark per HR_CP111 |

Nella CV le versioni grezze si ottengono dalle colonne `*_CP111` di
`../controlli_gruppi/controlli_gruppi_inflazione_grezza`; per TOTAL vanno ricalcolate da `data/raw/`.
