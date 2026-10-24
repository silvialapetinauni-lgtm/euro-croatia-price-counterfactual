# Controlli di `07_cv_previsioni.R` (Fase 2, step 2.1–2.3) — 24 ottobre 2026

Script: [`R/fase2_cv/07_cv_previsioni.R`](../../R/fase2_cv/07_cv_previsioni.R); formato dei file in
[`R/fase2_cv/README.md`](../../R/fase2_cv/README.md). Output in `output/fase2_cv/`; i numeri qui sotto
vengono da `output/fase2_cv/controlli_cv.txt`, che lo script riscrive a ogni esecuzione.

| # | Controllo | Esito |
|---|---|---|
| 1 | Lo script gira da capo a fondo senza interventi a mano | **OK** — `Rscript R/fase2_cv/07_cv_previsioni.R`, 3 minuti, 368.928 righe (quelle attese) |
| 2 | Date della prima e dell'ultima origine | **OK** — vedi sotto |
| 3 | OLS benchmark identico nelle due versioni | **OK** — differenza massima 0 per `TOTAL` e `CP111` |
| 4 | PCR e FarmTreat diversi nelle due versioni | **OK** — differenza massima 1,3–1,7 punti (anche Bai e Wang pre: 0,8–1,1) |
| 5 | k = 14, std, RMSE di `TOTAL` sul livello vicini alla v2.8 (0,41 e 0,90) | **OK** — PCR 0,414 e 0,900; FarmTreat 0,411 e 0,893 |
| + | Regola d'oro: dati croati dopo l'origine non entrano nelle stime | **OK** — vedi sotto |

## 2. Date delle origini

- Prima origine: stima gen 2005 – dic 2014, previsione gen 2015 – dic 2017.
- Ultima origine (61ª): stima gen 2005 – dic 2019, previsione gen 2020 – dic 2022.
- Nessun mese dopo dicembre 2022 è toccato dalla CV (né controlli né serie croata).

## 3–4. Le due versioni

Differenza massima, su tutte le origini, k e orizzonti, tra la previsione `std` e `nostd`:

| Metodo | `TOTAL` | `CP111` |
|---|---|---|
| OLS benchmark | 0 | 0 |
| PCR (gruppi, k = 1..20) | 1,70 | 1,34 |
| FarmTreat (gruppi, k = 1..20) | 1,74 | 1,34 |
| Bai e Wang pre (divisioni, k = 2) | 1,06 | 0,81 |

Il benchmark è calcolato dentro la stessa funzione con l'opzione `standardizza`, quindi il controllo 3
verifica che l'opzione tocchi solo i controlli. Nel lasso ora `glmnet(..., standardize = standardizza)`:
nella versione `nostd` il lasso non seleziona quasi mai nulla (a k = 14: 0% delle origini per `TOTAL`,
2% per `CP111`), contro il 33% della versione `std`.

## 5. Confronto con la v2.8 (`TOTAL`, std, RMSE sul livello, punti percentuali)

| Metodo | k | h = 1 | h = 12 | h = 36 | v2.8 (memorandum, Sez. 10) |
|---|---|---|---|---|---|
| OLS benchmark | — | 0,263 | 0,918 | 3,931 | 0,26 / 0,92 / 3,93 |
| Bai e Wang pre (divisioni) | 2 | 0,232 | 1,063 | 4,072 | 0,23 / 1,06 / 4,07 |
| PCR (gruppi) | 14 | 0,238 | 0,414 | 0,900 | 0,24 / 0,41 / 0,90 |
| FarmTreat (gruppi) | 14 | 0,239 | 0,411 | 0,893 | 0,24 / 0,41 / 0,90 |

Tutti i numeri di `TOTAL` coincidono con la v2.8 fino alla seconda cifra decimale: leggere i file
`*_inflazione_grezza` di `data/processed/` invece di `data/raw/` non cambia nulla.

## Regola d'oro (controllo in più)

Test fatto a mano (non è nello script): si rilancia lo script su due origini (t = 130, ott 2015,
gennaio 2017 nella previsione; t = 160, apr 2018, gennaio 2017 nella stima) sostituendo `HR_TOTAL` e
`HR_CP111` dopo l'origine con numeri casuali. Le previsioni restano **identiche** (differenza massima
0), cambia solo la colonna `vero`. Medie stagionali croate, coefficienti e lasso usano quindi solo
i mesi fino all'origine.

## Da sapere per gli step 2.4–2.7 (Silvia)

1. **Il lasso per `TOTAL` non è sempre vuoto.** Il memorandum (Sez. 9.3, "Esito nella CV (v2.8)") dice che con
   k = 14 il lasso non seleziona nulla per `TOTAL`. Qui, versione `std`, seleziona almeno una serie in
   20 origini su 61 (quasi sempre `ES_CP073`, servizi di trasporto in Spagna; qualche volta `DE_CP074`,
   `CY_CP072`). L'RMSE quasi non cambia (0,411 contro 0,414 a h = 12), quindi la conclusione "il
   controfattuale di FarmTreat è di fatto quello della PCR" regge; va però corretta la frase nel
   memorandum. Per `CP111` (std, k = 14) seleziona 1–7 serie nel 33% delle origini. Dettaglio in
   `output/fase2_cv/lasso_selezione_cv.csv`.
2. **Gennaio 2017 per `CP111`.** Nelle origini prima di gennaio 2017 (le prime 25) quel mese è tra i
   mesi previsti e il `vero` contiene il salto dell'IVA (impulso a 0 nella previsione). Il filtro
   delle finestre "senza gennaio 2017" (come nella v2.8) si fa sul file, con la colonna `mese`.
3. **Bai e Wang pre** è già nel file (`metodo = "BaiWang_pre"`, divisioni, k = 2, entrambe le
   versioni).
4. **Bai e Ng**: segnaposto nel ciclo sulle origini di `07_cv_previsioni.R`, con gli oggetti da usare
   e i nomi dei metodi (`BaiNg`, `BaiNg_ristima`); l'output ha già le colonne giuste.
5. k non è ancora scelto: il file ha k = 1..20 per PCR e FarmTreat in tutte e due le versioni.
6. **Stagionalità di `CP111` (da decidere nello step 2.7).** Con i due blocchi, versione std, senza
   le finestre con gennaio 2017, nessun metodo batte il benchmark a 12 e 36 mesi (PCR k = 14:
   0,33 / 1,24 / 2,71; benchmark 0,37 / 1,19 / 2,15). Con la stagionalità della v2.8 (un set di
   medie + gradino 2013) lo stesso codice ritrova esattamente i numeri del memorandum (PCR 0,32 /
   1,02 / 2,02; benchmark 0,37 / 1,31 / 2,19). Tabella completa nel memorandum v2.14 (Tabella 25).
7. **Versione non standardizzata:** il k migliore della PCR per `TOTAL` a h = 12 è 20, il massimo
   della griglia (`cv_k_max` in `R/config.R`): valutare se allargarla.
