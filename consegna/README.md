# L'euro in Croazia e i prezzi al consumo — codice di replica

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).
Autrici: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

Questa cartella basta per rifare **tutta** l'analisi del paper, partendo dal download dei dati
Eurostat. Non serve nient'altro del nostro lavoro.

## In breve

```
Rscript esegui_tutto.R
```

dalla cartella che contiene questo file. In circa 10 minuti (più il download) vengono scaricati i dati,
trasformati, usati nella cross-validation, nelle stime e nei placebo. Tutti i risultati finiscono in
`output/`.

## La domanda e il metodo, in poche righe

La Croazia è entrata nell'euro a gennaio 2023. Ci chiediamo se l'euro abbia alzato il livello dei prezzi
al consumo croati (HICP totale, `TOTAL`; come domanda secondaria ristoranti e bar, `CP111`) rispetto a
un controfattuale senza euro. Il controfattuale si costruisce dai sottoindici HICP degli altri 25 paesi
UE (Bulgaria esclusa): 1.113 serie ai gruppi ECOICOP o 325 alle divisioni, contro 216 mesi
pre-trattamento (gennaio 2005 – dicembre 2022). Con più serie che mesi servono metodi ad alta
dimensione:

- **FarmTreat** (Fan, Masini e Medeiros, 2022): fattori dalla PCA + lasso sui residui; metodo principale
  per l'impatto e il percorso mese per mese;
- **Bai e Wang (2026)**: regressione sui fattori prima e dopo l'euro, effetto sistematico con intervalli
  analitici;
- **Bai e Ng (2021)**: il controfattuale come blocco mancante di un pannello (algoritmo tall-wide);
- **benchmark OLS**: la stessa voce negli altri 25 paesi.

Le scelte (numero di fattori, trasformazioni, confronto tra metodi) si fanno con una cross-validation
rolling **solo sul pre-trattamento** (61 "finte adozioni dell'euro" tra il 2014 e il 2019). Il post va da
gennaio 2023 a dicembre 2025 (36 mesi). Placebo nel tempo (finto euro a gennaio 2017) e nello spazio
(14 paesi come finti trattati).

## I file

| File | Cosa fa |
|---|---|
| `esegui_tutto.R` | lancia in ordine i file qui sotto; si ferma al primo errore e dice dove |
| `00_setup.R` | pacchetti, parametri comuni (date, paesi, k, schema della CV), funzioni di supporto; lo leggono tutti i file `.R` |
| `01_dati.R` | **Fase 1.** Download da Eurostat (indici HICP e pesi); trasformazioni (variazioni log mensili, stagionalità croata tolta con due blocchi di medie del solo pre, controlli destagionalizzati e standardizzati); verifica dei dati; diagnostiche sui fattori |
| `02_scelte_trasformazioni.R` | **Fase 1.** Verifiche che hanno deciso le trasformazioni: gruppi o divisioni ECOICOP; CV su dummy croate e standardizzazione |
| `02_scelte_trasformazioni.py` | **Fase 1** (Python). Grafici sulla standardizzazione; test di Canova-Hansen e ricerca di shock |
| `03_cross_validation.R` | **Fase 2.** CV rolling: previsioni di tutti i metodi a 61 origini, errori sul livello dei prezzi a 1, 12 e 36 mesi, scelta di k (14 fattori), tabelle, lasso ed effetto minimo rilevabile |
| `04_stime.R` | **Fase 3.** Stime sulla Croazia: rotazione di Bai e Ng, Bai e Wang, Bai e Ng, benchmark OLS, FarmTreat, i tre numeri di sintesi |
| `05_persistenza.py` | **Fase 3** (Python). Gradino o rampa: confronto dei quattro metodi |
| `06_placebo.R` | **Fase 4.** Placebo nel tempo e nello spazio |

Dentro ogni file `.R` (e `.py`) i passi sono funzioni (`passo_07_cv_previsioni`, `passo_18_farmtreat`, …),
ognuna preceduta da un commento che dice cosa fa, cosa legge e cosa scrive. In fondo al file i passi
vengono eseguiti in ordine. I file si possono anche lanciare uno per volta, nell'ordine della tabella
(`Rscript 01_dati.R`, `Rscript 02_scelte_trasformazioni.R`, `python3 02_scelte_trasformazioni.py`, …).

I commenti nel codice citano a volte documenti interni del gruppo (memorandum, `docs/scelte_cv.md`) e i
nomi originali degli script (`R/fase2_cv/07_cv_previsioni.R` = funzione `passo_07_cv_previsioni`): non
servono per eseguire il codice.

## Requisiti

- **R** ≥ 4.1 con `data.table`, `glmnet`, `R.utils` e `hicp` (download). `00_setup.R` installa da CRAN
  quelli che mancano.
- **Python** 3 con `pandas`, `numpy`, `matplotlib`, `pyreadr`:
  `pip install pandas numpy matplotlib pyreadr`. Se l'eseguibile non si chiama `python3`, indicarlo con la
  variabile d'ambiente `PYTHON`.
- Connessione a internet (Eurostat e CRAN).

Versioni con cui abbiamo verificato i risultati: R 4.3.3, data.table 1.14.10, glmnet 4.1-8; Python con
pandas 3.0.5, numpy 2.5.3, matplotlib 3.11.2, pyreadr 0.5.9.

## Il download e la revisione dei dati

I dati sono Eurostat `prc_hicp_minr` (HICP, ECOICOP versione 2, indice 2025 = 100) e `prc_hicp_iw`
(pesi), scaricati con il pacchetto R `hicp` per i 27 paesi UE più Norvegia, Islanda e Svizzera. Se
`data/raw/hicp_minr_I25.rds` esiste già, il download non si ripete; per riscaricare basta cancellarlo.

**Eurostat rivede le serie.** Il paper usa il download di ottobre 2026; un download successivo può dare
numeri leggermente diversi. Con i dati di ottobre 2026 il codice riproduce esattamente i numeri del paper.

## Controlli interni

Molti passi controllano i propri calcoli prima di stimare: per esempio, che con una fine del pre finta a
dicembre 2019 le stime ritrovino esattamente le previsioni della cross-validation, o che sostituendo i dati
croati dopo il 2022 con numeri casuali il controfattuale non cambi. Gli esiti sono nei file
`output/<fase>/controlli_*.txt`. **Se un controllo non è superato, il passo si ferma** e con lui tutta
l'esecuzione.

## Dove trovare i risultati

| Cartella | Contenuto |
|---|---|
| `data/raw/` | dati scaricati da Eurostat |
| `data/processed/` | serie trasformate, pronte per la CV e le stime |
| `output/fase1_dati/`, `output/fase1_scelte_trasformazioni/` | verifiche dei dati, diagnostiche sui fattori, figure |
| `output/fase2_cv/` | previsioni ed errori della CV, RMSE, scelta di k; `tabelle/` (anche in LaTeX), `figure/` |
| `output/fase3_stime/` | stime di ogni metodo (`*_sintesi.csv`, `*_mensile.csv`); `tre_numeri_sintesi.csv`; `figure/` |
| `output/fase4_robustezza/` | placebo (`*_sintesi.csv`), `figure/` |
| `output/log_esegui_tutto.txt` | tutto ciò che i passi hanno stampato |

### Numeri principali da ritrovare (`TOTAL`, versione standardizzata, dati di ottobre 2026)

Effetti in punti percentuali.

| Risultato | Valore | File |
|---|---|---|
| Fattori scelti dalla CV per PCR e FarmTreat | k = 14 | `output/fase2_cv/scelta_k.csv` |
| Impatto a gennaio 2023, FarmTreat | 0,413 (t = 1,73, p empirico = 0,113) | `output/fase3_stime/tre_numeri_sintesi.csv` |
| Effetto cumulato sul livello a dicembre 2023, FarmTreat | 2,17 (banda al 95%: 0,10 – 3,84) | idem |
| Effetto cumulato sul livello a dicembre 2025, FarmTreat | 7,95 (banda al 95%: 5,72 – 9,38) | idem |
| Effetto medio sull'inflazione mensile nei 36 mesi, Bai e Wang | 0,113 (IC al 95%: −0,009 – 0,236) | idem |
| Effetto medio sull'inflazione mensile nei 36 mesi, Bai e Ng | 0,113 (IC al 95%: 0,021 – 0,205) | idem |
| Impatto a gennaio 2023 su `CP111` (ristoranti e bar), FarmTreat | 2,82 (t = 8,44, p empirico = 0,016) | idem |
| Placebo nello spazio: posizione della Croazia tra 15 | 11ª (p = 0,733) | `output/fase4_robustezza/placebo_spazio_sintesi.csv` |
