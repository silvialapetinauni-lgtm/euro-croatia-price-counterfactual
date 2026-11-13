# L'euro in Croazia e i prezzi al consumo: un controfattuale ad alta dimensione

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).
Autrici: Giulia De Caro, Silvia Lapetina, Sara Melindi, Maria Elena Quatrini.

**Paper consegnato:** [`paper/De_Caro_Lapetina_Melindi_Quatrini_ML_Final_Essay.pdf`](paper/De_Caro_Lapetina_Melindi_Quatrini_ML_Final_Essay.pdf)
(*Did the Euro Raise Prices in Croatia? A High-Dimensional Factor-Model Counterfactual*). Si è consegnato solo
il PDF; questo repository contiene tutto il lavoro che c'è dietro: dati, codice, risultati e scelte.

**Stato:** progetto chiuso (13 novembre 2026). Tutta la pipeline, rilanciata da zero, riproduce esattamente i
file committati, e ogni numero del paper viene da un file di `output/` (tabella [Dal paper ai file](#dal-paper-ai-file)).

## Domanda e risultati

> Did euro adoption in Croatia (January 2023) raise consumer prices relative to a no-euro counterfactual?

Il controfattuale si costruisce dai sottoindici HICP degli altri 25 paesi UE: 1.113 serie ai gruppi ECOICOP e
325 alle divisioni, contro 216 mesi prima dell'euro (gennaio 2005 – dicembre 2022). Con più serie che mesi
servono metodi ad alta dimensione: **FarmTreat** (Fan, Masini e Medeiros, 2022; metodo principale), **Bai e
Wang** (2026), **Bai e Ng** (2021) e un **benchmark OLS**, confrontati in una cross-validation rolling sul solo
pre-trattamento (61 origini, orizzonte 36 mesi). Post-trattamento: gennaio 2023 – dicembre 2025.

Risultati (versione standardizzata):
- `TOTAL`, impatto a gennaio 2023: +0,41 punti con FarmTreat, non significativo (p empirico 0,113).
- `CP111` (ristoranti e bar), impatto: **+2,82 punti**, più grande di tutti gli errori della CV (p = 0,016),
  confermato da benchmark e Bai e Wang; Croazia 1ª su 15 nel placebo nello spazio.
- `TOTAL`, scarto cumulato a dicembre 2025: 7,95 punti con FarmTreat, ma non anomalo nel placebo nello spazio
  (Croazia 11ª su 15); l'effetto medio di Bai e Wang e Bai e Ng (0,113 al mese) compare anche nel placebo del
  2017. Conclusione: effetto settoriale al cambio, nessuna prova solida di un aumento persistente del livello
  generale dei prezzi.

## Struttura

La stessa divisione per fase si ripete in `R/`, `docs/` e `output/`.

```
.
├── paper/                             # il paper consegnato (PDF)
├── R/                                 # tutta la pipeline, script numerati 01-23 (il 20 è in Python)
│   ├── 00_setup.R, config.R           #   pacchetti e parametri comuni (date, paesi, k, CV)
│   ├── fase1_dati/                    #   download (01), verifica (02), trasformazioni (03), diagnostiche (06)
│   ├── fase1_scelte_trasformazioni/   #   verifiche che hanno deciso le trasformazioni (04, 05)
│   ├── fase2_cv/                      #   cross-validation, scelta di k, effetto minimo rilevabile (07-12)
│   ├── fase3_stime/                   #   rho2 (13), Bai e Wang (14), Bai e Ng (15-16), OLS (17),
│   │                                  #   FarmTreat (18), sintesi (19), tabelle e figure di Bai e Wang
│   └── fase4_robustezza/              #   placebo nel tempo (21) e nello spazio (22, 23)
├── python/                            # verifiche su stagionalità e standardizzazione; gradino o rampa (20)
├── data/raw/                          # dati Eurostat originali (non si toccano)
├── data/processed/                    # dati trasformati, pronti per CV e stime
├── output/                            # tabelle, CSV e figure, una cartella per fase
├── docs/
│   ├── memorandum/                    # memorandum (v2.19, PDF + LaTeX) e scaletta (PDF + HTML)
│   ├── scelte_cv.md                   # scelte fissate prima delle stime, con data
│   ├── revisione_finale.md            # verifica di riproducibilità del 7 novembre
│   └── fase1_dati/ ... fase4_robustezza/  # note e controlli di ogni fase
└── archivio/                          # lavoro esplorativo fuori dalla pipeline
```

Ogni cartella di script ha un `README.md` con cosa fa ciascun file; ogni cartella di dati ha un `README.md`
con il contenuto dei file. Le scelte sono state fissate prima di guardare le stime: tag git
`scelte-congelate-2026-10-28`, che precede tutti gli script di stima.

## Come rifare tutto

Requisiti: R ≥ 4.2 (pacchetti installati da `R/00_setup.R`); Python 3 con
`pandas`, `matplotlib` e `pyreadr` per `python/`. Tutti gli script si lanciano dalla cartella principale.
Tempo totale circa 8 minuti (3,5 per la CV), più il download.

```r
source("R/00_setup.R")
source("R/fase1_dati/01_download_hicp.R")        # salta se data/raw/ è già pieno
source("R/fase1_dati/03_trasforma_dati.R")
source("R/fase1_dati/02_verifica_dati.R")
source("R/fase1_dati/06_diagnostiche_fattori.R")
# Fase 2, in quest'ordine: 07 -> 08 -> 10 -> 09 -> 11 -> 12
# Fase 3: 13 -> 14 -> 15 -> 16 -> 17 -> 18 -> 19 -> genera_tabelle_paper_bai_wang.R,
#         poi python3 python/fase3_stime/20_persistenza.py
# Fase 4: 21 -> 22 -> 23
```

Eurostat rivede le serie: il paper usa il download di ottobre 2026 (`data/raw/`); un nuovo download può dare
numeri leggermente diversi.

## Dal paper ai file

Da dove viene ogni tabella e figura del paper. Tutti i numeri sono stati ricontrollati contro questi file il
13 novembre 2026.

| Nel paper | Script | File |
|---|---|---|
| Tab. 1 (pannelli, N, N/T0) | `R/fase1_dati/01_download_hicp.R` | `data/raw/conteggi.csv` |
| Tab. 2 (struttura fattoriale), §2.3 | `R/fase1_dati/06_diagnostiche_fattori.R`; numero effettivo di serie: `python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py` | `output/fase1_dati/numero_fattori.csv`, `output/fase1_dati/diagnostiche_fattori/1_*.csv`; `output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/standardizzazione.txt` |
| §2.2 (rapporto 270 e 30, quote 49% e 44%) | `python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py` | `.../stagionalita_standardizzazione/standardizzazione.txt` |
| Tab. 6 (cross-validation), scelta di k | `R/fase2_cv/07`–`10` | `output/fase2_cv/tabelle/tabella_cv_{TOTAL,CP111}.tex`, `rmse_cv.csv`, `scelta_k.csv` |
| Tab. 8 (impatto a gennaio 2023) | `R/fase3_stime/19_tre_numeri.R` | `output/fase3_stime/tre_numeri_sintesi.csv` |
| Tab. 9, Fig. 1 (FarmTreat, cumulati) | `R/fase3_stime/18_farmtreat.R` | `output/fase3_stime/farmtreat_{sintesi,mensile}.csv`, `figure/farmtreat_TOTAL.png` |
| Tab. 10, Fig. 2, App. C.3, Fig. 9 (Bai e Wang) | `R/fase3_stime/14_bai_wang.R`, `genera_tabelle_paper_bai_wang.R` | `output/fase3_stime/bai_wang_{sintesi,mensile,coefficienti}.csv`, `output/fase3_stime/paper_bai_wang/` |
| Tab. 10, App. C.4 (Bai e Ng) | `R/fase3_stime/13_diagnostica_rho.R`, `15_bai_ng.R` | `output/fase3_stime/bai_ng_sintesi.csv`, `diagnostica_rho.csv`; `output/fase2_cv/diagnostica_bai_ng.csv`; `docs/fase2_cv/controlli_07_cv_previsioni.md` |
| Fig. 3 (gradino o rampa) | `python/fase3_stime/20_persistenza.py` | `output/fase3_stime/figure/persistenza_TOTAL.png` |
| Tab. 11 (placebo nel tempo) | `R/fase4_robustezza/21_placebo_tempo.R` | `output/fase4_robustezza/placebo_tempo_sintesi.csv` |
| §6.2, Fig. 4 (placebo nello spazio, `TOTAL`) | `R/fase4_robustezza/22_placebo_spazio.R` | `output/fase4_robustezza/placebo_spazio_sintesi.csv`, `figure/placebo_spazio.png` |
| §6.3, Fig. 5 (placebo nello spazio, `CP111`) | `R/fase4_robustezza/23_placebo_spazio_cp111.R` | `output/fase4_robustezza/placebo_spazio_cp111_sintesi.csv`, `figure/placebo_spazio_cp111.png` |
| Tab. 12, Tab. 14 (versione non standardizzata) | `18_farmtreat.R`, `14_bai_wang.R`, `15_bai_ng.R` | `farmtreat_{sintesi,lasso}.csv`, `bai_wang_sintesi.csv`, `bai_ng_sintesi.csv` |
| Tab. 13, Fig. 8 (benchmark OLS) | `R/fase3_stime/17_benchmark_ols.R` | `output/fase3_stime/benchmark_ols_sintesi.csv`, `figure/benchmark_ols_TOTAL.png` |
| App. A (stagionalità, gennaio 2017, standardizzazione) | `R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R`, `python/fase1_scelte_trasformazioni/` | `docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md`, `standardizzazione.txt`, `data/processed/croazia/hr_inflazione_grezza.csv` |
| App. B (fit, residui, regime; Fig. 6 e 7) | `R/fase1_dati/02_verifica_dati.R`, `06_diagnostiche_fattori.R` | `output/fase1_dati/verifica_dati.csv`, `diagnostiche_fattori/{2_correlazione_residui,4_regime_*}.csv`, `diagnostiche_fattori/figure/{scree_due_versioni,regime_rapporto_autovalori}.png` |

**Differenze note tra il testo e i file** (piccole, nessuna tocca i risultati):
- App. B, "Residual dependence": il testo riporta 0,088 / 0,085 (dentro i paesi) e 0,071 / 0,066 (tra
  paesi); nessuno script li produce. I valori del repository (2005–2025, k = 2) sono 0,083 / 0,080 e
  0,067 / 0,062 (`2_correlazione_residui.csv`).
- App. B, "Explanatory fit": 14,8% e 30,4% sono calcolati sul solo pre-trattamento (2005–2022), non su
  2005–2025 come dice l'introduzione dell'appendice.
- Le figure 2 e 4 del paper sono impaginate in modo diverso dai file del repository; i valori coincidono.
