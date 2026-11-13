# Fase 3 — Stime principali

Script delle stime (Fase 3, chiusa): diagnostica della rotazione di Bai e Ng, Bai e Wang, Bai e Ng,
benchmark a bassa dimensione, FarmTreat, tre numeri di sintesi, gradino o rampa.

Input: `data/processed/` (controlli `*_destag_std` / `*_destag_nostd`,
`hr_destag_2blocchi`, `benchmark_*_destag`, `hr_medie_stagionali_2blocchi` per tornare ai livelli).
Output: `output/fase3_stime/`.

## Script

| Script | Cosa fa | Output |
|---|---|---|
| `13_diagnostica_rho.R` | step 3.0, primo passo della Fase 3: diagnostica della rotazione di Bai e Ng (correlazioni canoniche ρ₁, ρ₂ e R² della rotazione tra PCA tall 2005–2025 e wide 2005–2022, k = 2) e regola ρ₂ ≥ 0,71 su `TOTAL` std. Usa la Croazia solo sul pre; controllo di coerenza con la CV (origine di dicembre 2019) | `output/fase3_stime/diagnostica_rho.csv`; report in `docs/fase3_stime/diagnostica_rho.md` |
| `14_bai_wang.R` | step 3.1: Bai e Wang (2026) alle divisioni, k = 2, su `TOTAL` std e nostd: τ*ₜ mese per mese con intervalli (Proposizione 1, HAC di Newey e West), scomposizione costante/caricamenti, effetto medio sui 36 mesi, test t su a(1) − a(0), F di Chow, versione con sola costante; test all'impatto a gennaio 2023 (std, `TOTAL` e `CP111`); robustezza k = 1. Prima delle stime, controllo con la fine del pre fittizia a dicembre 2019 (origine 61 della CV): se non coincide, si ferma. Scelte in `docs/scelte_cv.md`, sezione 6 | `output/fase3_stime/bai_wang_{mensile,sintesi,coefficienti}.csv`, `controlli_14_bai_wang.txt`; report in `docs/fase3_stime/bai_wang.md` |
| `15_bai_ng.R` | step 3.3: Bai e Ng (2021) tall-wide alle divisioni, k = 2, con ristima (principale) e senza, `TOTAL` std e nostd: θₜ mese per mese, effetto medio sui 36 mesi con IC e p-value (varianza della sezione 7.2 di `scelte_cv.md`, HAC con L = 4); gennaio 2023 solo descrittivo (`TOTAL` e `CP111`); rotazione (ρ₁, ρ₂, R²); robustezze ai gruppi (k = 3; proiezione con k = 14 = PCR). Prima delle stime: data finta (= CV, origine 61), post croato casuale, proiezione = Bai e Wang pre; se un controllo fallisce, si ferma | `output/fase3_stime/bai_ng_{mensile,sintesi,rotazione}.csv`, `controlli_15_bai_ng.txt`; report in `docs/fase3_stime/bai_ng.md` |
| `16_figure_bai_ng.R` | step 3.3, figure: θₜ di Bai e Ng mese per mese (`TOTAL`, ristima e tall-wide), effetto medio sui 36 mesi (ristima) con banda dell'IC al 95%, zero tratteggiato; niente intervalli per i singoli mesi. Legge solo gli output di `15_bai_ng.R`, nessuna stima | `output/fase3_stime/figure/bai_ng_mensile_{std,nostd}.png` |
| `17_benchmark_ols.R` | step 3.4: benchmark OLS a bassa dimensione. y croata (`hr_destag_2blocchi`, punti percentuali) su costante + la stessa voce nei 25 paesi (`benchmark_{TOTAL,CP111}_destag`), niente ritardi né standardizzazione; per `CP111` impulso di gennaio 2017 (0 nella previsione), come nella CV. Stima sui 216 mesi del pre, previsione dei 36 del post, effetto = Croazia vera − previsione. La funzione `ols_prev` si prende dal codice dello script 07 (non è riscritta). Prima delle stime: data finta (= CV, origine 61), file destag = trasformazioni dello script 07, post croato casuale; se un controllo fallisce, si ferma. Niente t, p-value né cumulati (step 3.5) | `output/fase3_stime/benchmark_ols_{mensile,coefficienti,sintesi}.csv`, `controlli_17_benchmark_ols.txt`, `figure/benchmark_ols_TOTAL.png`; report in `docs/fase3_stime/benchmark_ols.md` |
| `18_farmtreat.R` | step 3.2: FarmTreat ai gruppi su `TOTAL`, k = 14 (std) e 21 (nostd): percorso mensile, cumulato sul livello, effetto medio, con bande e p-value dai 181 blocchi di 36 mesi di residui del pre; test all'impatto a gennaio 2023 con gli errori della CV (std, `TOTAL` e `CP111` per lo step 3.5). Prima delle stime, controllo con la fine del pre fittizia a dicembre 2019 (origine 61 della CV). Scelte in `docs/scelte_cv.md`, sezioni 4, 5 e 8 | `output/fase3_stime/farmtreat_{mensile,sintesi,lasso}.csv`, `figure/farmtreat_TOTAL.png`, `controlli_18_farmtreat.txt` |
| `19_tre_numeri.R` | step 3.5: i tre numeri di sintesi, versione std, in punti sul livello dei prezzi. `TOTAL`: impatto a gennaio 2023 (FarmTreat k = 14, test principale: t = effetto / RMSE a h = 1 della CV, p empirico (1 + #{|e| ≥ |effetto|}) / 62; robustezza OLS e Bai e Wang con i loro errori; Bai e Ng ristima e tall-wide solo come confronto descrittivo se ρ₂ ≥ 0,71), cumulato a dicembre 2023 e 2025 di FarmTreat (banda e p dei blocchi, letti da `18_farmtreat.R`), effetto medio sui 36 mesi di Bai e Wang e Bai e Ng (letto da 14 e 15). `CP111`: impatto (p / 61, 60 errori senza la finestra con gennaio 2017), robustezza OLS e Bai e Wang; percorso cumulato di FarmTreat solo descrittivo (appendice), ricalcolato con la funzione dello script 18 e controllato sull'impatto. Nessuna altra stima né inferenza. Controlli: numero di errori della CV, RMSE = `rmse_cv.csv`, soglie = scaletta, t e p = quelli già salvati da 14 e 18, cumulati = somma degli effetti; se uno fallisce, si ferma | `output/fase3_stime/tre_numeri_{sintesi,cumulati}.csv`, `controlli_19_tre_numeri.txt`; nota in `docs/fase3_stime/tre_numeri.md` |
| `python/fase3_stime/20_persistenza.py` | step 3.6, gradino o rampa (Python, come gli script di `python/fase1_scelte_trasformazioni/`): confronto visivo e tabella con i soli numeri già prodotti da 14, 15, 17 e 18, nessuna stima né test nuovi. Figura a due pannelli: inflazione mensile osservata e controfattuali dei quattro metodi; effetto cumulato sul livello (FarmTreat con banda dei blocchi; Bai e Ng, Bai e Wang (τ*) e OLS solo descrittivi). Controllo: cumulato di FarmTreat = somma degli effetti | `output/fase3_stime/persistenza_sintesi.csv`, `figure/persistenza_TOTAL.png`; nota in `docs/fase3_stime/persistenza.md` |
| `genera_tabelle_paper_bai_wang.R` | tabelle, numeri (macro `\bw...`) e figure della sezione del paper su Bai e Wang, letti dai CSV di `14_bai_wang.R`: nessuna stima (script spostato da `paper/sezioni/` il 9 novembre 2026; output in `output/fase3_stime/paper_bai_wang/` dal 13 novembre) | `output/fase3_stime/paper_bai_wang/` |

Correzioni di bug durante la Fase 3: `docs/fase3_stime/registro_modifiche.md`.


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

## Formato dei file di `19_tre_numeri.R`

Numeri in punti percentuali sul livello dei prezzi, versione std, arrotondati a 6 decimali. Ordine di
esecuzione: dopo 13, 14, 15, 17 e 18 (legge i loro output) e dopo gli script 07–08 della Fase 2.

**`tre_numeri_sintesi.csv`**: una riga per serie × esito × metodo (`TOTAL`: 5 righe all'impatto, 2 cumulati,
3 effetti medi; `CP111`: 3 righe all'impatto).

| Colonna | Contenuto |
|---|---|
| `serie` | `TOTAL` o `CP111` |
| `esito` | `impatto_gen2023`, `cumulato_dic2023`, `cumulato_dic2025`, `effetto_medio_36_mesi` |
| `metodo` | `FarmTreat` (k = 14), `OLS_benchmark`, `BaiWang_pre` (k = 2), `BaiNg_ristima`, `BaiNg_tw` (k = 2) |
| `ruolo` | `principale` (FarmTreat), `robustezza` (OLS e Bai e Wang all'impatto), `confronto (descrittivo)` (Bai e Ng all'impatto), `effetto medio` / `confronto` (effetto medio sui 36 mesi) |
| `effetto` | impatto = osservato − controfattuale a gennaio 2023; cumulato = somma degli effetti mensili da gennaio 2023; effetto medio come nello script di origine |
| `rmse_cv_h1` | RMSE degli errori della CV a h = 1 del metodo (solo righe con test all'impatto) |
| `soglia` | 1,96 × `rmse_cv_h1` (`qnorm(0.975)`, come negli script 14 e 18) |
| `soglia_scaletta` | soglia della scaletta e di `scelte_cv.md` (sezioni 4 e 5), per il controllo |
| `t` | `effetto / rmse_cv_h1` |
| `n_errori_cv` | errori della CV a h = 1 usati: 61 (`TOTAL`), 60 (`CP111`, senza l'origine di dicembre 2016) |
| `p_value` | impatto: (1 + #{\|e\| ≥ \|effetto\|}) / (`n_errori_cv` + 1); cumulati: p dei 181 blocchi (`18_farmtreat.R`); effetto medio: p dello script 14 o 15 |
| `metodo_p` | da dove viene il p-value |
| `banda_inf`, `banda_sup` | cumulati: banda al 95% dei blocchi; effetto medio: IC al 95% dello script 14 o 15; vuoto all'impatto |
| `significativo_t` | `si` se \|t\| ≥ 1,96 (solo righe con t) |
| `significativo_p` | `si` se `p_value` < 0,05 (righe con p-value) |
| `nota` | numero di errori e formula del p, oppure valore di ρ₂ e regola per Bai e Ng |

Righe di Bai e Ng: solo se ρ₂ (`TOTAL` std, `diagnostica_rho.csv`) ≥ 0,71; altrimenti `effetto` vuoto e una
nota. All'impatto Bai e Ng non ha t né p (`scelte_cv.md`, sezione 7.1: "impatto come confronto").

**`tre_numeri_cumulati.csv`**: una riga per serie × mese del post (2 × 36 = 72 righe).
`serie`, `metodo` (`FarmTreat`), `uso` (`TOTAL`: "testo (bande dei blocchi)"; `CP111`: "appendice, solo
descrittivo"), `mese`, `h` (1–36), `effetto` (mensile), `cumulato` (somma da gennaio 2023),
`cum_banda_inf`, `cum_banda_sup`, `cum_p_blocchi` (banda al 95% e p dei blocchi, copiati da
`farmtreat_mensile.csv`; vuoti per `CP111`, che non ha inferenza).

## Formato di `persistenza_sintesi.csv` (`python/fase3_stime/20_persistenza.py`)

Una riga per strumento della lettura congiunta (memorandum, Sez. "Persistenza"), `TOTAL` std, numeri copiati dagli output di 14, 15 e 18: `strumento` (FarmTreat, Bai e Wang, Bai e Ng (ristima)), `quantita` (`impatto_gen2023`, `cumulato_dic2023`, `cumulato_dic2025`, `effetto_medio_36_mesi`, `diff_costante_a1_meno_a0`), `unita` (punti sul livello o punti al mese), `stima`, `banda_inf`, `banda_sup` (banda dei blocchi o IC al 95%), `p_value`, `fonte` (script e tipo di inferenza).
