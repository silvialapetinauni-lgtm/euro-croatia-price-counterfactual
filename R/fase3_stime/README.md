# Fase 3 — Stime principali

Qui vanno gli script delle stime: Bai e Wang (PCA sui controlli, k con Bai e Ng),
FarmTreat (fattori + lasso), benchmark a bassa dimensione, effetti cumulati sul livello.

Input: `data/processed/` (controlli `*_destag_std` / `*_destag_nostd`,
`hr_destag_2blocchi`, `benchmark_*_destag`, `hr_medie_stagionali_2blocchi` per tornare ai livelli).
Output: `output/fase3_stime/`.

## Script

| Script | Cosa fa | Output |
|---|---|---|
| `13_diagnostica_rho.R` | step 3.0, primo passo della Fase 3: diagnostica della rotazione di Bai e Ng (correlazioni canoniche ρ₁, ρ₂ e R² della rotazione tra PCA tall 2005–2025 e wide 2005–2022, k = 2) e regola ρ₂ ≥ 0,71 su `TOTAL` std. Usa la Croazia solo sul pre; controllo di coerenza con la CV (origine di dicembre 2019) | `output/fase3_stime/diagnostica_rho.csv`; report in `docs/fase3/diagnostica_rho.md` |
| `14_bai_wang.R` | step 3.1: Bai e Wang (2026) alle divisioni, k = 2, su `TOTAL` std e nostd: τ*ₜ mese per mese con intervalli (Proposizione 1, HAC di Newey e West), scomposizione costante/caricamenti, effetto medio sui 36 mesi, test t su a(1) − a(0), F di Chow, versione con sola costante; test all'impatto a gennaio 2023 (std, `TOTAL` e `CP111`); robustezza k = 1. Prima delle stime, controllo con la fine del pre fittizia a dicembre 2019 (origine 61 della CV): se non coincide, si ferma. Scelte in `docs/scelte_cv.md`, sezione 6 | `output/fase3_stime/bai_wang_{mensile,sintesi,coefficienti}.csv`, `controlli_14_bai_wang.txt`; report in `docs/fase3/bai_wang.md` |
| `15_bai_ng.R` | step 3.3: Bai e Ng (2021) tall-wide alle divisioni, k = 2, con ristima (principale) e senza, `TOTAL` std e nostd: θₜ mese per mese, effetto medio sui 36 mesi con IC e p-value (varianza della sezione 7.2 di `scelte_cv.md`, HAC con L = 4); gennaio 2023 solo descrittivo (`TOTAL` e `CP111`); rotazione (ρ₁, ρ₂, R²); robustezze ai gruppi (k = 3; proiezione con k = 14 = PCR). Prima delle stime: data finta (= CV, origine 61), post croato casuale, proiezione = Bai e Wang pre; se un controllo fallisce, si ferma | `output/fase3_stime/bai_ng_{mensile,sintesi,rotazione}.csv`, `controlli_15_bai_ng.txt`; report in `docs/fase3/bai_ng.md` |
| `16_figure_bai_ng.R` | step 3.3, figure: θₜ di Bai e Ng mese per mese (`TOTAL`, ristima e tall-wide), effetto medio sui 36 mesi (ristima) con banda dell'IC al 95%, zero tratteggiato; niente intervalli per i singoli mesi. Legge solo gli output di `15_bai_ng.R`, nessuna stima | `output/fase3_stime/figure/bai_ng_mensile_{std,nostd}.png` |
| `17_benchmark_ols.R` | step 3.4: benchmark OLS a bassa dimensione. y croata (`hr_destag_2blocchi`, punti percentuali) su costante + la stessa voce nei 25 paesi (`benchmark_{TOTAL,CP111}_destag`), niente ritardi né standardizzazione; per `CP111` impulso di gennaio 2017 (0 nella previsione), come nella CV. Stima sui 216 mesi del pre, previsione dei 36 del post, effetto = Croazia vera − previsione. La funzione `ols_prev` si prende dal codice dello script 07 (non è riscritta). Prima delle stime: data finta (= CV, origine 61), file destag = trasformazioni dello script 07, post croato casuale; se un controllo fallisce, si ferma. Niente t, p-value né cumulati (step 3.5) | `output/fase3_stime/benchmark_ols_{mensile,coefficienti,sintesi}.csv`, `controlli_17_benchmark_ols.txt`, `figure/benchmark_ols_TOTAL.png`; report in `docs/fase3/benchmark_ols.md` |
| `18_farmtreat.R` | step 3.2: FarmTreat ai gruppi su `TOTAL`, k = 14 (std) e 21 (nostd): percorso mensile, cumulato sul livello, effetto medio, con bande e p-value dai 181 blocchi di 36 mesi di residui del pre; test all'impatto a gennaio 2023 con gli errori della CV (std, `TOTAL` e `CP111` per lo step 3.5). Prima delle stime, controllo con la fine del pre fittizia a dicembre 2019 (origine 61 della CV). Scelte in `docs/scelte_cv.md`, sezioni 4, 5 e 8 | `output/fase3_stime/farmtreat_{mensile,sintesi,lasso}.csv`, `figure/farmtreat_TOTAL.png`, `controlli_18_farmtreat.txt` |

Correzioni di bug durante la Fase 3: `docs/fase3/registro_modifiche.md`.


## Formato dei file di `17_benchmark_ols.R`

Numeri in punti percentuali al mese (variazioni mensili destagionalizzate), arrotondati a 6 decimali.

**`benchmark_ols_mensile.csv`**: una riga per serie × mese del post (2 × 36 = 72 righe, nessun NA).

| Colonna | Contenuto |
|---|---|
| `serie` | `TOTAL` o `CP111` |
| `mese` | gennaio 2023 … dicembre 2025 (primo giorno del mese) |
| `croazia_vera` | Croazia osservata, `hr_destag_2blocchi` (medie stagionali del blocco 2013–2022) |
| `previsione_ols` | controfattuale del benchmark OLS (coefficienti stimati sul pre, predittori del post; impulso di `CP111` = 0) |
| `effetto` | `croazia_vera − previsione_ols` (positivo = prezzi croati saliti più del previsto) |

Per passare all'effetto sul livello dei prezzi basta la somma cumulata di `effetto` lungo i mesi (le medie
stagionali si cancellano), ma nello step 3.4 non si calcola.

**`benchmark_ols_coefficienti.csv`**: una riga per serie × coefficiente (26 per `TOTAL`, 27 per `CP111`):
`serie`, `coefficiente` (`costante`, codice del paese, `imp17` = impulso di gennaio 2017 di `CP111`),
`stima` (OLS sui 216 mesi del pre). Niente errori standard (step 3.5).

**`benchmark_ols_sintesi.csv`**: una riga per serie: `mesi_pre` (216), `impulso_gen2017`, `n_oss` (mesi su
cui si calcolano R² e RMSE: 216 per `TOTAL`, 215 per `CP111`, senza gennaio 2017 che l'impulso toglie dalla
stima), `n_parametri` (costante + 25 paesi [+ impulso]), `r2_pre`, `r2_adj_pre` (con 26 parametri), `rmse_pre`
(radice della media dei residui al quadrato, in campione), `sd_y_pre`, `mesi_post` (36), `NA_post` (0).
