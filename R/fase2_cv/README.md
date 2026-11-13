# Fase 2 — Cross-validation rolling

Script della cross-validation rolling-origin sul solo pre-trattamento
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

Punto di partenza è stato `R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R` (ciclo sulle
61 origini, due versioni, PCR e FarmTreat). La sua `lasso_bic` chiamava `glmnet` senza
`standardize = FALSE`, quindi nella versione non standardizzata il lasso veniva standardizzato lo
stesso: corretto in `07_cv_previsioni.R` (`standardize = standardizza`).

## Script

| Script | Cosa fa | Output |
|---|---|---|
| `07_cv_previsioni.R` | step 2.1–2.3 (Giulia): schema rolling, previsioni di benchmark OLS, Bai e Wang pre, PCR e FarmTreat (k = 1..`cv_k_max`, 40 dallo step 2.5), versione standardizzata e non; Bai e Ng tall-wide, senza e con ristima (Silvia). Circa 3,5 minuti. La figura della correlazione canonica ha la soglia 0,71 della regola per la stima finale (`scelte_cv.md`, sezione 2) | `output/fase2_cv/previsioni_cv.csv.gz` (+ `.rds`), `lasso_selezione_cv.csv` (+ `.rds`), `diagnostica_bai_ng.csv`, `figure/bai_ng_correlazione_canonica.png`, `controlli_cv.txt`; report in `docs/fase2_cv/controlli_07_cv_previsioni.md` |
| `08_cv_errori.R` | step 2.4, prima parte (Silvia): errore sul livello a h = 1, 12, 36 origine per origine, filtro di gennaio 2017 per `CP111`, RMSE e RMSE relativo al benchmark, figura dell'errore a 12 mesi. Meno di un secondo | `output/fase2_cv/errori_cv.csv`, `rmse_cv.csv`, `figure/errore_h12_per_origine.png`, `controlli_errori_cv.txt`; report in `docs/fase2_cv/controlli_08_cv_errori.md` |

| `09_tabella_cv.R` | step 2.4, seconda parte (Silvia): tabella finale della CV nel formato della Tabella 24 del memorandum (RMSE del benchmark, RMSE relativo ed errore medio per gli altri metodi; std e nostd; h = 1, 12, 36; PCR e FarmTreat con il k scelto dallo script 10, uno per versione), su tutte le origini e su quelle fino a giugno 2018. Pochi secondi | `output/fase2_cv/tabelle/tabella_cv.csv`, `tabella_cv_numeri.csv`, `tabella_cv_<serie>[_fino_giu2018].tex`; report in `docs/fase2_cv/controlli_09_tabella_cv.md` |

| `10_scelta_k.R` | step 2.5 (Silvia): scelta di k per PCR e FarmTreat (minimo dell'RMSE di `TOTAL` a h = 12, separatamente in std e nostd); grafico delle curve; robustezze k ± 1. Risultato: k = 14 (std), k = 21 (nostd). Pochi secondi | `output/fase2_cv/scelta_k.csv`, `figure/scelta_k_TOTAL.png`; report in `docs/fase2_cv/controlli_10_scelta_k.md` |

| `11_lasso_mde.R` | step 2.6 (Silvia): lasso di FarmTreat al k scelto (origini con selezione, serie selezionate con nome leggibile, differenza FarmTreat − PCR) ed effetto minimo rilevabile = 2,8 × RMSE (Tabella 27 del memorandum; Bai e Ng su tutte le origini e su quelle fino a giugno 2018). Pochi secondi | `output/fase2_cv/tabelle/lasso_sintesi.csv`, `lasso_serie.csv`, `mde.csv`, `mde_std.tex`, `mde_nostd.tex`, `lasso_serie_std.tex`; report in `docs/fase2_cv/controlli_11_lasso_mde.md` |

| `12_stagionalita_cp111.R` | step 2.7 (Silvia): CV di `CP111` con tre stagionalità (due blocchi, un set di medie, un set + gradino 2013), tutti i metodi ai k scelti, per la decisione di gruppo in `docs/scelte_cv.md`. Legge dati e funzioni dallo script 07 senza rieseguirne il ciclo; con i due blocchi ritrova esattamente le previsioni dello script 07. Circa 1 minuto | `output/fase2_cv/tabelle/stagionalita_cp111.csv`, `stagionalita_cp111.tex` |

Ordine di esecuzione: 07 → 08 → 10 → 09 → 11 → 12 (lo script 09 legge il k scelto dallo script 10; gli script 11 e 12 leggono i file di 07, 08 e 10). Le scelte, approvate dal gruppo il 28 ottobre 2026 prima delle stime (tag `scelte-congelate-2026-10-28`), sono in `docs/scelte_cv.md`.

```r
source("R/fase2_cv/07_cv_previsioni.R")   # oppure: Rscript R/fase2_cv/07_cv_previsioni.R
source("R/fase2_cv/08_cv_errori.R")       # dopo il 07: legge previsioni_cv.csv.gz
source("R/fase2_cv/10_scelta_k.R")        # dopo l'08: legge rmse_cv.csv, sceglie k
source("R/fase2_cv/09_tabella_cv.R")      # dopo il 10: legge errori_cv.csv e scelta_k.csv
source("R/fase2_cv/11_lasso_mde.R")       # dopo il 10: lasso al k scelto ed effetto minimo rilevabile
source("R/fase2_cv/12_stagionalita_cp111.R") # dopo il 10: CP111 con tre stagionalita'
```

Parametri in `R/config.R`: `cv_initial_window` (120), `cv_horizon` (36), `cv_k_max` (40; era 20 fino allo step 2.5),
`k_bai_wang` (2), `donor_countries`, `last_pre`.

### Cosa fa `07_cv_previsioni.R`

Per ognuna delle 61 origini o (ultimo mese di stima, da dic 2014 a dic 2019) e per ognuna delle due
versioni, tutto si ricalcola da capo:

1. **Croazia** (`HR_TOTAL`, `HR_CP111`, mai standardizzate): medie stagionali a due blocchi
   (2005–2012 e dal 2013) calcolate sui soli mesi fino a o; per `CP111` gennaio 2017 è escluso dalla
   media dei gennaio e, se cade nella finestra di stima, entra un impulso nella regressione (nella
   previsione vale 0). Nelle prime origini il secondo blocco ha solo 2 anni.
2. **Controlli** (gruppi e divisioni): un set di 12 medie stagionali e standardizzazione (o solo
   centratura) sui mesi fino a o + 36; PCA sugli stessi mesi. **Benchmark**: stesse medie
   stagionali, mai standardizzato.
3. **Regressioni** sui mesi 1..o, previsione dei mesi o+1..o+36:
   - `OLS_benchmark`: y croata su costante + la stessa voce nei 25 paesi (`TOTAL` da
     `benchmark_TOTAL_inflazione_grezza`, `CP111` dalle colonne `*_CP111` dei gruppi);
   - `BaiWang_pre`: y su costante + 2 fattori delle divisioni (k fisso, il criterio di Bai e Ng
     non si ricalcola);
   - `PCR`: y su costante + k fattori dei gruppi, k = 1..`cv_k_max` (40);
   - `FarmTreat`: PCR + lasso del residuo croato sui residui idiosincratici dei controlli
     (`Z − F Λ'` con gli stessi k fattori), penalità scelta con il BIC (al massimo n/4 serie);
     `glmnet(..., standardize = standardizza)`.
   Per `CP111` l'impulso di gennaio 2017 entra in tutti i metodi (stessa y per tutti).
4. **Bai e Ng** (Silvia, funzione `bai_ng`; memorandum Sez. 9.4), divisioni, k = 2:
   - `BaiNg_tw`: la PCA dei controlli sui mesi 1..o+36 (blocco tall, la stessa di Bai e Wang) dà i
     fattori; una PCA sui mesi 1..o di controlli + Croazia (blocco wide) dà il caricamento croato;
     una rotazione H (caricamenti dei controlli tall regrediti su quelli wide) li riallinea. La Croazia
     è trattata come i controlli (standardizzata con media e sd fino all'origine nella versione std,
     solo centrata nella nostd), poi riportata in punti percentuali; la costante rende nulla la media
     del residuo croato nel pre.
   - `BaiNg_ristima`: le celle croate mancanti si riempiono con `BaiNg_tw`, si rifà una PCA sul pannello
     completo e si ricalcola la parte comune croata.
   - `CP111`: gennaio 2017, se cade nella stima, è una cella mancante (fuori dal blocco wide, riempito
     nella ristima), l'equivalente dell'impulso.
   - Diagnostica della rotazione per origine in `diagnostica_bai_ng.csv` (vedi sotto). Risultati e
     interpretazione nel report, sezione "Bai e Ng".

### Formato di `output/fase2_cv/previsioni_cv.csv.gz`

Una riga per origine × serie × metodo × k × versione × mese previsto
(61 × 2 × 84 × 2 × 36 = 737.856 righe; 84 = OLS + Bai e Wang + 2 Bai e Ng + 40 PCR + 40 FarmTreat). Il `.rds` ha lo stesso contenuto a precisione piena
(nel `.csv.gz` previsto e vero sono arrotondati a 6 decimali). Il csv è compresso con gzip (circa 55 MB
non compresso, oltre la soglia di 50 MB oltre cui GitHub avvisa): in R si legge con
`data.table::fread("output/fase2_cv/previsioni_cv.csv.gz")` (serve il pacchetto `R.utils`) o con
`read.csv(gzfile(...))`; fuori da R basta decomprimerlo (`gunzip -k`).

| Colonna | Contenuto |
|---|---|
| `origine` | 1..61 |
| `data_origine` | ultimo mese della finestra di stima (2014-12-01 … 2019-12-01) |
| `serie` | `TOTAL` o `CP111` |
| `metodo` | `OLS_benchmark`, `BaiWang_pre`, `PCR`, `FarmTreat`, `BaiNg_tw`, `BaiNg_ristima` |
| `pannello` | `benchmark`, `divisioni`, `gruppi` |
| `k` | numero di fattori (vuoto per l'OLS; 2 per Bai e Wang e Bai e Ng; 1..40 per PCR e FarmTreat) |
| `versione` | `std` (controlli standardizzati, principale) o `nostd` (solo centrati) |
| `h` | orizzonte, 1..36 |
| `mese` | mese previsto (`data_origine` + h mesi) |
| `previsto` | variazione mensile destagionalizzata prevista, punti percentuali |
| `vero` | variazione mensile destagionalizzata osservata (con le medie stagionali di quella origine) |

**Errore sul livello dei prezzi** (memorandum Sez. 10): `e_h = cumsum(vero − previsto)` lungo h,
dentro ogni origine × serie × metodo × k × versione (le medie stagionali si cancellano). L'RMSE a
h = 1, 12, 36 è la radice della media su 61 origini di `e_h²`.

Per `CP111` le origini prima di gennaio 2017 hanno gennaio 2017 (IVA) tra i mesi previsti, con
`vero` che contiene il salto: per escluderle basta filtrare le combinazioni origine × h con
`mese == 2017-01-01` dentro i primi h mesi (nella v2.8 si riportavano le finestre senza gennaio 2017).

### Formato di `output/fase2_cv/lasso_selezione_cv.csv`

Una riga per origine × serie × k × versione (FarmTreat): `origine`, `data_origine`, `serie`, `k`,
`versione`, `lambda` (penalità scelta dal BIC), `n_selezionate`, `serie_selezionate` (id
`PAESE_VOCE` separati da `;`, vuoto se il lasso non seleziona nulla).

### Formato di `output/fase2_cv/diagnostica_bai_ng.csv`

Una riga per origine × serie × versione (244 righe): `origine`, `data_origine`, `serie`, `versione`,
`r2_f1`, `r2_f2` (R² non centrato della regressione dei caricamenti dei controlli tall su quelli wide,
per fattore), `cc1`, `cc2` (correlazioni canoniche tra i fattori tall e quelli wide nei mesi croati
osservati fino all'origine: vicine a 1 se le due PCA vedono lo stesso spazio). `cc2` bassa vuol dire
che il secondo fattore del blocco tall non esiste nel blocco wide (Assunzione C di Bai e Ng). Figura:
`output/fase2_cv/figure/bai_ng_correlazione_canonica.png`. Da rifare nella Fase 3.

### Formato di `output/fase2_cv/errori_cv.csv` (script 08)

Una riga per origine × serie × metodo × k × versione × h, con h = 1, 12, 36
(61 × 2 × 84 × 2 × 3 = 61.488 righe).

| Colonna | Contenuto |
|---|---|
| `origine` … `versione` | come in `previsioni_cv.csv.gz` |
| `h` | 1, 12 o 36 |
| `mese_h` | ultimo mese previsto (`data_origine` + h mesi) |
| `err_liv` | errore sul livello dopo h mesi: somma dei primi h `vero − previsto`, punti percentuali (positivo = prezzi saliti più del previsto) |
| `iva_2017` | `TRUE` se gennaio 2017 è tra i primi h mesi previsti |
| `usata` | `TRUE` se l'errore entra nell'RMSE: sempre per `TOTAL`, solo con `iva_2017 = FALSE` per `CP111` |

### Formato di `output/fase2_cv/rmse_cv.csv` (script 08)

Una riga per serie × metodo × k × versione × h (1.008 righe): `serie`, `metodo`, `pannello`, `k`,
`versione`, `h`, `n_origini` (61 per `TOTAL`; 60 / 49 / 36 per `CP111`), `rmse` (radice della media
di `err_liv²` sulle origini usate), `rmse_rel` (`rmse` diviso l'RMSE del benchmark OLS con la stessa
serie, versione e h; sotto 1 il metodo batte il benchmark).

### Formato di `output/fase2_cv/tabelle/` (script 09)

- `tabella_cv_numeri.csv`: una riga per campione (`tutte`, `fino_giu2018`) × serie × metodo × versione
  × h, con `n_origini`, `rmse`, `errore_medio` (media di `err_liv`, vero − previsto) e `rmse_rel`. Solo
  k = 14 per PCR e FarmTreat.
- `tabella_cv.csv`: le stesse celle della tabella LaTeX (`"0,45 (-0,05)"`: RMSE per il benchmark, RMSE
  relativo per gli altri metodi, errore medio tra parentesi), una riga per campione × serie × metodo,
  colonne `std_h1` … `nostd_h36`.
- `tabella_cv_TOTAL.tex`, `tabella_cv_CP111.tex` e le versioni `_fino_giu2018`: tabelle `booktabs`
  pronte per Overleaf (servono `booktabs` e `float`, già nel preambolo del memorandum).

### Formato dei file dello script 11 (`output/fase2_cv/tabelle/`)

- `lasso_sintesi.csv`: una riga per serie × versione, al k scelto: `origini_con_selezione` e
  `quota_origini` (su 61), `serie_per_origine_min/max` (quando il lasso seleziona qualcosa),
  `diff_media_abs_mese` (media su origini e mesi di |FarmTreat − PCR|, punti al mese; anche
  `_se_selezione`, solo nelle origini con selezione), `diff_liv_h12/h36_media_abs` e `_max_abs` (sul
  livello, somma dei primi h mesi).
- `lasso_serie.csv`: una riga per serie × versione × serie selezionata: `id` (`PAESE_VOCE`), `nome`
  (paese + gruppo ECOICOP v2: nome ufficiale inglese con l'italiano tra parentesi), `origini` e `quota_origini`.
- `mde.csv`: una riga per versione × serie × metodo × campione (`tutte`, `fino_giu2018`) × h:
  `n_origini`, `rmse`, `mde` (= 2,8 × `rmse`, punti sul livello), `mde_al_mese` (= `mde` / h).

### Formato di `output/fase2_cv/tabelle/stagionalita_cp111.csv` (script 12)

Una riga per versione × stagionalità (`due_blocchi`, `un_set`, `un_set_gradino`) × metodo × h (1, 12, 36),
solo `CP111`, PCR e FarmTreat al k scelto: `k`, `n_origini` (60 / 49 / 36, senza le finestre con gennaio
2017), `rmse`, `errore_medio` (vero − previsto, sul livello), `rmse_rel` (relativo al benchmark della stessa
stagionalità).
