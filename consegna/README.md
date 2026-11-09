# L'euro in Croazia e i prezzi al consumo: codice

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).
Autrici: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

Questa cartella contiene **tutto il codice dell'analisi**, dal download dei dati Eurostat ai placebo.
Un solo comando rifà tutto nell'ordine giusto.

## Come si esegue

Dalla cartella `consegna/`:

```
Rscript esegui_tutto.R
```

Lo script lancia uno dopo l'altro i 25 passi elencati sotto, ognuno in un processo separato. Se uno
script si ferma (per esempio perché un controllo interno non è superato), si ferma tutto e viene detto
quale; il registro completo è in `output/log_esegui_tutto.txt`. Tempo: circa 30 minuti, più il download.

**Requisiti**
- R (≥ 4.1) con i pacchetti `hicp`, `data.table`, `glmnet`, `dplyr`, `tidyr`, `readr`, `lubridate`,
  `ggplot2`, `R.utils`, `sandwich`: li installa il primo passo (`R/00_setup.R`).
- Python 3 con `pandas`, `numpy`, `matplotlib`, `pyreadr`
  (`pip install pandas numpy matplotlib pyreadr`).
- Connessione a internet per il download da Eurostat (solo il passo 2).

**Il download.** I dati sono quelli di Eurostat `prc_hicp_minr` (HICP, ECOICOP v2, base 2025 = 100) e
`prc_hicp_iw` (pesi), scaricati con il pacchetto `hicp`. Se `data/raw/hicp_minr_I25.rds` esiste già,
lo script 01 lo riusa e non riscarica. Eurostat rivede le serie: con un nuovo download i numeri possono
differire leggermente da quelli del paper, che usa il download di ottobre 2026.

## I passi, in ordine

| # | Script | Cosa fa |
|---|---|---|
| 1 | `R/00_setup.R` | installa e carica i pacchetti; crea le cartelle |
| | **Fase 1 — Dati** | |
| 2 | `R/fase1_dati/01_download_hicp.R` | scarica indici HICP e pesi (UE27, Norvegia, Islanda, Svizzera); conta N, n0, T0 per livello ECOICOP |
| 3 | `R/fase1_dati/03_trasforma_dati.R` | variazioni log mensili ×100; stagionalità croata tolta con due blocchi di medie (2005–2012, 2013–2022, solo sul pre); controlli destagionalizzati, standardizzati e no; pannelli dei gruppi (1.113 serie) e delle divisioni (325) |
| 4 | `R/fase1_dati/02_verifica_dati.R` | controlli dei dati e rumore delle serie croate |
| 5 | `R/fase1_dati/06_diagnostiche_fattori.R` | forza dei fattori, correlazione dei residui, stabilità dei caricamenti, cambio di regime |
| | **Fase 1 — Verifiche che hanno deciso le trasformazioni** | |
| 6 | `R/fase1_scelte_trasformazioni/04_confronto_livelli.R` | controlli ai gruppi o alle divisioni ECOICOP |
| 7 | `R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R` | CV su dummy croate e standardizzazione |
| 8 | `python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py` | grafici sulla standardizzazione |
| 9 | `python/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.py` | test di Canova-Hansen, ricerca di shock, dummy |
| | **Fase 2 — Cross-validation rolling sul pre (61 origini, orizzonte 36 mesi)** | |
| 10 | `R/fase2_cv/07_cv_previsioni.R` | previsioni di benchmark OLS, Bai e Wang, PCR e FarmTreat (k = 1..40), Bai e Ng; versione standardizzata e no |
| 11 | `R/fase2_cv/08_cv_errori.R` | errori sul livello dei prezzi e RMSE a h = 1, 12, 36 |
| 12 | `R/fase2_cv/10_scelta_k.R` | scelta di k per PCR e FarmTreat (minimo dell'RMSE di `TOTAL` a h = 12) |
| 13 | `R/fase2_cv/09_tabella_cv.R` | tabelle della CV |
| 14 | `R/fase2_cv/11_lasso_mde.R` | serie scelte dal lasso ed effetto minimo rilevabile |
| 15 | `R/fase2_cv/12_stagionalita_cp111.R` | CV di `CP111` con tre stagionalità (appendice) |
| | **Fase 3 — Stime (pre gen 2005 – dic 2022, post gen 2023 – dic 2025)** | |
| 16 | `R/fase3_stime/13_diagnostica_rho.R` | rotazione di Bai e Ng (ρ₁, ρ₂), prima di ogni stima sulla Croazia |
| 17 | `R/fase3_stime/14_bai_wang.R` | Bai e Wang (2026): effetto sistematico mese per mese con intervalli HAC, effetto medio, test |
| 18 | `R/fase3_stime/15_bai_ng.R` | Bai e Ng (2021): tall-wide con ristima, effetto medio con intervallo |
| 19 | `R/fase3_stime/16_figure_bai_ng.R` | figure di Bai e Ng |
| 20 | `R/fase3_stime/17_benchmark_ols.R` | benchmark OLS a bassa dimensione |
| 21 | `R/fase3_stime/18_farmtreat.R` | FarmTreat (fattori + lasso): percorso mensile, impatto, cumulato con inferenza a blocchi |
| 22 | `R/fase3_stime/19_tre_numeri.R` | i tre numeri di sintesi (impatto, cumulato a dicembre 2023 e 2025) |
| 23 | `python/fase3_stime/20_persistenza.py` | gradino o rampa: confronto dei quattro metodi |
| | **Fase 4 — Placebo** | |
| 24 | `R/fase4_robustezza/21_placebo_tempo.R` | placebo nel tempo (data finta gennaio 2017) |
| 25 | `R/fase4_robustezza/22_placebo_spazio.R` | placebo nello spazio (14 paesi come finti trattati) |

`R/config.R` contiene i parametri comuni (date, paesi, k, schema della CV); `R/utils.R` alcune funzioni
di supporto.

## Dove sono i risultati

| Cartella | Contenuto |
|---|---|
| `data/raw/` | dati scaricati da Eurostat |
| `data/processed/` | serie trasformate, pronte per la CV e le stime |
| `output/fase1_dati/`, `output/fase1_scelte_trasformazioni/` | controlli dei dati, diagnostiche, figure |
| `output/fase2_cv/` | previsioni, errori, RMSE, scelta di k, tabelle (`tabelle/`), figure |
| `output/fase3_stime/` | stime di ogni metodo (csv), figure (`figure/`) |
| `output/fase4_robustezza/` | placebo (csv), figure (`figure/`) |

Ogni script di stima controlla prima i propri calcoli (per esempio, che con una data finta ritrovi
esattamente le previsioni della CV) e salva l'esito in un file `controlli_*.txt` nella sua cartella di
output; se un controllo non è superato, si ferma.
