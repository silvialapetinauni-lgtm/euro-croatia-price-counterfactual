# L'euro in Croazia e i prezzi al consumo — codice di replica

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).
Autrici: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

Questa cartella basta per rifare tutta l'analisi del paper, partendo dal download dei dati Eurostat.
Tutto il codice è in **R**.

## Come si esegue

Dalla cartella che contiene questo file:

```
Rscript esegui_tutto.R
```

In circa 10 minuti, più il download, vengono eseguiti in ordine i quattro file delle fasi. Se un passo si
ferma, si ferma tutto e viene detto dove; il registro completo è in `output/log_esegui_tutto.txt`. I file
si possono anche lanciare uno per volta, nell'ordine: `Rscript 01_dati.R`, poi `02_cross_validation.R`,
`03_stime.R`, `04_placebo.R`.

**Requisiti:** R ≥ 4.1 e una connessione a internet. I pacchetti (`data.table`, `glmnet`, `R.utils`,
`hicp`) li installa `00_setup.R` da CRAN se mancano. Risultati verificati con R 4.3.3, data.table
1.14.10, glmnet 4.1-8.

## I file

| File | Cosa fa |
|---|---|
| `esegui_tutto.R` | lancia in ordine i quattro file qui sotto |
| `00_setup.R` | pacchetti, parametri comuni (date, paesi, numero di fattori, schema della CV), funzioni di supporto; lo leggono tutti gli altri file |
| `01_dati.R` | **Dati.** Download da Eurostat degli indici HICP (ECOICOP v2, 2025 = 100) e dei pesi; variazioni log mensili; stagionalità croata tolta con due blocchi di medie del solo pre-trattamento; pannelli di controllo (25 paesi UE, 1.113 serie ai gruppi e 325 alle divisioni), destagionalizzati, standardizzati e no |
| `02_cross_validation.R` | **Cross-validation.** 61 finte adozioni dell'euro nel pre-trattamento (2014–2019, orizzonte 36 mesi): previsioni di benchmark OLS, PCR, FarmTreat, Bai e Wang, Bai e Ng; errori sul livello dei prezzi; scelta del numero di fattori (k = 14); tabelle; effetto minimo rilevabile; CV di `CP111` con tre stagionalità |
| `03_stime.R` | **Stime.** Condizione di rotazione di Bai e Ng; Bai e Wang (con tabelle e figure del paper); Bai e Ng; benchmark OLS; FarmTreat; i tre numeri di sintesi; figura "gradino o rampa" |
| `04_placebo.R` | **Placebo.** Nel tempo (finto euro a gennaio 2017) e nello spazio (14 paesi UE come finti trattati), su `TOTAL` e sull'impatto di `CP111` |

Dentro ogni file i passi sono funzioni (`passo_07_cv_previsioni`, `passo_18_farmtreat`, …), ognuna
preceduta da un commento con cosa fa, cosa legge e cosa scrive; in fondo al file i passi vengono eseguiti
in ordine. I commenti citano a volte documenti interni del gruppo (memorandum, `scelte_cv.md`) e i nomi
originali degli script: non servono per eseguire il codice.

## Il download e la revisione dei dati

Dati Eurostat `prc_hicp_minr` (indici) e `prc_hicp_iw` (pesi), scaricati con il pacchetto R `hicp` per i
27 paesi UE più Norvegia, Islanda e Svizzera. Se `data/raw/hicp_minr_I25.rds` esiste già, il download non
si ripete; per riscaricare basta cancellarlo. **Eurostat rivede le serie:** il paper usa il download di
ottobre 2026; un download successivo può dare numeri leggermente diversi.

## Controlli interni

I passi di stima controllano i propri calcoli prima di stimare. Per esempio verificano che, con una fine
del pre-trattamento finta a dicembre 2019, le stime ritrovino esattamente le previsioni della
cross-validation, o che sostituendo i dati croati dopo il 2022 con numeri casuali il controfattuale non
cambi. Gli esiti sono nei file `output/<fase>/controlli_*.txt`; se un controllo non è superato, il passo
si ferma.

## Dove sono i risultati del paper

| Nel paper | File |
|---|---|
| Impatto a gennaio 2023, `TOTAL` e `CP111` (tabella) | `output/fase3_stime/tre_numeri_sintesi.csv` |
| Effetto medio sui 36 mesi, Bai e Wang e Bai e Ng | idem |
| Effetto cumulato di FarmTreat a dicembre 2023 e 2025 (tabella) | idem |
| Figura "A step or a ramp?" | `output/fase3_stime/figure/persistenza_TOTAL.png` |
| Sezione Bai e Wang: tabelle e figure | `output/fase3_stime/paper_bai_wang/` (`tab_*.tex`, `fig_bw_tau_*.png`) |
| Robustezze (k = 1, sola costante, versione non standardizzata, Bai e Ng ai gruppi) | `output/fase3_stime/*_sintesi.csv` |
| Cross-validation: RMSE, scelta di k, effetto minimo rilevabile | `output/fase2_cv/` (`rmse_cv.csv`, `scelta_k.csv`, `tabelle/`) |
| `CP111`: CV con tre stagionalità (appendice) | `output/fase2_cv/tabelle/stagionalita_cp111.csv` e `.tex` |
| `CP111`: percorso e cumulato a 12 e 36 mesi (appendice) | `output/fase3_stime/tre_numeri_sintesi.csv`, `tre_numeri_cumulati.csv` |
| Placebo nel tempo (tabella e figura) | `output/fase4_robustezza/placebo_tempo_sintesi.csv`, `figure/placebo_tempo.png` |
| Placebo nello spazio (figura) | `output/fase4_robustezza/placebo_spazio_sintesi.csv`, `figure/placebo_spazio.png` |
| Placebo nello spazio sull'impatto di `CP111` | `output/fase4_robustezza/placebo_spazio_cp111_sintesi.csv`, `figure/placebo_spazio_cp111.png` |

### Numeri principali da ritrovare (`TOTAL`, versione standardizzata, dati di ottobre 2026)

| Risultato | Valore |
|---|---|
| Fattori scelti dalla cross-validation per FarmTreat | k = 14 |
| Condizione di rotazione di Bai e Ng | ρ₁ = 0,999; ρ₂ = 0,998 |
| Impatto a gennaio 2023, FarmTreat | 0,41 punti (t = 1,73, p empirico = 0,113) |
| Impatto a gennaio 2023 su `CP111` (ristoranti e bar), FarmTreat | 2,82 punti (t = 8,44, p = 0,016) |
| Effetto medio mensile, Bai e Wang | 0,113 (IC al 95% −0,009 – 0,236) |
| Effetto medio mensile, Bai e Ng | 0,113 (IC al 95% 0,021 – 0,205) |
| Effetto cumulato, FarmTreat, dicembre 2023 | 2,17 punti (banda al 95% 0,10 – 3,84) |
| Effetto cumulato, FarmTreat, dicembre 2025 | 7,95 punti (banda al 95% 5,72 – 9,38) |
| Placebo nel tempo, impatto con FarmTreat | −0,43 (p = 0,098) |
| Placebo nello spazio: posizione della Croazia | 11ª su 15 (p = 0,733) |
| Placebo nello spazio sull'impatto di `CP111`: posizione della Croazia | 1ª su 15 (p = 0,067) |
