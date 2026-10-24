# Fase 2 — Cross-validation rolling

Qui vanno gli script della cross-validation rolling-origin sul solo pre-trattamento
(finestra iniziale 120 mesi, orizzonte 36, 61 origini) e del confronto fuori campione dei metodi
(memorandum v2.13, Sez. 10; scaletta, Fase 2).

Metodi da confrontare, ciascuno sul suo pannello:

| Metodo | Pannello dei controlli | k |
|---|---|---|
| Benchmark OLS | stessa voce nei 25 paesi (`benchmark/`) | — |
| Bai e Wang (parte pre) | divisioni | 2 |
| PCR e FarmTreat (lasso con BIC) | gruppi | scelto dalla CV (RMSE di `TOTAL` a h = 12; nella v2.8 era 14) |
| Bai e Ng tall-wide, con e senza ristima | divisioni | 2 |

Tutto in due versioni, controlli standardizzati (principale) e non standardizzati (confronto),
con la stessa regola per k. `CP111` usa lo stesso k di `TOTAL`.

Input: i file `*_inflazione_grezza` in `data/processed/croazia/`, `data/processed/controlli_*/` e
`data/processed/benchmark/` (in ogni finestra si ricalcolano medie stagionali e standardizzazione)
e `data/processed/supporto/calendario`.
Output: `output/fase2_cv/`, con gli errori salvati origine per origine (non solo l'RMSE medio).
Numerazione: da `07_` in poi. Le scelte finali vanno in `docs/scelte_cv.md`.

Punto di partenza: `R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R` ha già il ciclo
sulle 61 origini, le due versioni, PCR e FarmTreat. Attenzione: la sua `lasso_bic` chiama `glmnet`
senza `standardize = FALSE`, quindi nella versione non standardizzata il lasso viene standardizzato
lo stesso. Va corretto.
