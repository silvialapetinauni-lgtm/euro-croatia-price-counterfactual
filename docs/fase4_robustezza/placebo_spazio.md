# Fase 4, step 4.2: placebo nello spazio

Script: `R/fase4_robustezza/22_placebo_spazio.R`. Regola: `docs/scelte_cv.md`, sezione 10, scritta e
committata prima di stimare il placebo. Output: `output/fase4_robustezza/placebo_spazio_{sintesi,mensile}.csv`,
`figure/placebo_spazio.png`, `controlli_22_placebo_spazio.txt`.

## Cosa si fa

I 14 paesi del pool nell'UE da prima del 2004 (AT, BE, DE, DK, EL, ES, FI, FR, IE, IT, LU, NL, PT, SE)
fanno, a turno, il finto trattato a gennaio 2023, con lo stesso metodo della stima vera: FarmTreat, k = 14,
versione std, stima fino a dicembre 2022.
- **Serie trattata:** `TOTAL` del paese, destagionalizzata con un set di 12 medie calcolate sul pre.
- **Controlli:** il pannello dei gruppi della stima vera, senza le serie del paese (41–47 serie). La Croazia
  non entra mai tra i controlli (opzione A).
- **Statistica letta:** rapporto RMSE post / RMSE pre. Si legge la posizione della Croazia tra i 15 casi;
  il p minimo è 1/15 ≈ 0,067, quindi non può mai scendere sotto 0,05.
- **Descrittivi:** impatto e cumulato a dicembre 2025.

## Controlli

| Controllo | Esito |
|---|---|
| Croazia rifatta con la stessa funzione = `farmtreat_mensile.csv` | OK (differenza 5·10⁻⁷) |
| Per ogni paese tolte tutte e sole le sue serie, nessuna serie croata, 14 paesi | OK |
| Serie del paese: medie del pre per mese nulle dopo la destagionalizzazione | OK |

## Risultati

| Posizione | Unità | RMSE pre | RMSE post | Rapporto | Impatto gen 2023 | Cumulato dic 2025 |
|---|---|---|---|---|---|---|
| 1 | AT | 0,185 | 0,573 | 3,10 | 1,44 | 10,94 |
| 2 | BE | 0,241 | 0,652 | 2,71 | −0,18 | 10,07 |
| 3 | DK | 0,229 | 0,620 | 2,70 | 0,37 | 4,24 |
| 4 | FR | 0,151 | 0,329 | 2,18 | 0,39 | 1,72 |
| 5 | FI | 0,184 | 0,382 | 2,08 | −0,62 | −1,28 |
| 6 | SE | 0,241 | 0,497 | 2,07 | −1,74 | −5,62 |
| 7 | IE | 0,212 | 0,395 | 1,87 | −0,35 | 3,61 |
| 8 | PT | 0,304 | 0,537 | 1,76 | −0,68 | 3,11 |
| 9 | ES | 0,305 | 0,528 | 1,73 | 0,77 | 11,36 |
| 10 | IT | 0,276 | 0,474 | 1,71 | −0,90 | −3,13 |
| **11** | **HR (Croazia)** | **0,249** | **0,387** | **1,56** | **0,41** | **7,95** |
| 12 | NL | 0,388 | 0,599 | 1,54 | −1,64 | 1,26 |
| 13 | DE | 0,227 | 0,342 | 1,51 | −0,15 | 1,31 |
| 14 | LU | 0,246 | 0,332 | 1,35 | −0,03 | 4,90 |
| 15 | EL | 0,455 | 0,503 | 1,11 | 0,32 | 7,82 |

- **Croazia: posizione 11 su 15** per il rapporto RMSE post / RMSE pre; p = 11/15 = 0,733.
- **Descrittivi:** tre paesi senza euro nel 2023 hanno un cumulato a dicembre 2025 più grande di quello
  croato (ES 11,4, AT 10,9, BE 10,1) e uno simile (EL 7,8). L'impatto croato (0,41) è più piccolo in valore
  assoluto di quello di 8 paesi su 14.
- **Limite della sezione 10:** i paesi grandi trasmettono i loro shock ai controlli, quindi il loro effetto
  placebo tende a essere più piccolo.
