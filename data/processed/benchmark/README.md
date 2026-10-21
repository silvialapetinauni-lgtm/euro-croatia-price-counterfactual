# `benchmark/` — benchmark a bassa dimensione

La stessa voce della serie croata negli altri 25 paesi: circa 25 predittori, per l'OLS di confronto.
Destagionalizzati con 12 medie su tutto il campione 2005–2025, **non** standardizzati (punti percentuali).

| File | Contenuto | Step |
|---|---|---|
| `benchmark_TOTAL_destag` | indice generale (TOTAL) dei 25 paesi | **Fase 2 e 3**: benchmark per HR_TOTAL |
| `benchmark_CP111_destag` | ristoranti e bar (CP111) dei 25 paesi | **Fase 2 e 3**: benchmark per HR_CP111 |
| `benchmark_TOTAL_inflazione_grezza` | TOTAL dei 25 paesi, variazioni mensili **non** destagionalizzate (stesse colonne di `benchmark_TOTAL_destag`) | **Fase 2 (CV)**: benchmark ricalcolato per finestra; **Fase 4, placebo tra paesi**: il paese "finto trattato" si destagionalizza come la Croazia (medie sul solo pre, un blocco) |

Nella CV la versione grezza di CP111 si ottiene dalle colonne `*_CP111` di
`../controlli_gruppi/controlli_gruppi_inflazione_grezza`.
