# Controlli di `07_cv_previsioni.R` (Fase 2, step 2.1–2.3) — 24 ottobre 2026

Script: [`R/fase2_cv/07_cv_previsioni.R`](../../R/fase2_cv/07_cv_previsioni.R); formato dei file in
[`R/fase2_cv/README.md`](../../R/fase2_cv/README.md). Output in `output/fase2_cv/`; i numeri qui sotto
vengono da `output/fase2_cv/controlli_cv.txt`, che lo script riscrive a ogni esecuzione.

| # | Controllo | Esito |
|---|---|---|
| 1 | Lo script gira da capo a fondo senza interventi a mano | **OK** — `Rscript R/fase2_cv/07_cv_previsioni.R`, 5 minuti, 737.856 righe (quelle attese con `cv_k_max` = 40 dallo step 2.5; erano 368.928 prima di Bai e Ng e 386.496 con k fino a 20) |
| 2 | Date della prima e dell'ultima origine | **OK** — vedi sotto |
| 3 | OLS benchmark identico nelle due versioni | **OK** — differenza massima 0 per `TOTAL` e `CP111` |
| 4 | PCR e FarmTreat diversi nelle due versioni | **OK** — differenza massima 1,8 punti con k = 1..40 (1,3–1,7 con k ≤ 20; Bai e Wang pre: 0,8–1,1; Bai e Ng: 0,2–1,0) |
| 5 | k = 14, std, RMSE di `TOTAL` sul livello vicini alla v2.8 (0,41 e 0,90) | **OK** — PCR 0,414 e 0,900; FarmTreat 0,411 e 0,893 |
| + | Regola d'oro: dati croati dopo l'origine non entrano nelle stime | **OK** — vedi sotto |
| 6 | Con Bai e Ng aggiunto, le previsioni degli altri metodi restano quelle della PR #13 | **OK** — differenza massima 0 su tutte le 368.928 righe (`previsto` e `vero`); lasso identico. Lo script confronta con il file presente prima del lancio: al primo lancio era quello della PR #13, verificato anche sul `.csv` |
| 7 | Bai e Ng, variante a proiezione (Croazia pre sui fattori tall) = Bai e Wang pre | **OK** — differenza massima 0 |
| 8 | Firewall di Bai e Ng: dati croati dopo l'origine sostituiti da numeri casuali | **OK** — previsioni identiche (differenza 0), origini t = 130 e 160 |

## 2. Date delle origini

- Prima origine: stima gen 2005 – dic 2014, previsione gen 2015 – dic 2017.
- Ultima origine (61ª): stima gen 2005 – dic 2019, previsione gen 2020 – dic 2022.
- Nessun mese dopo dicembre 2022 è toccato dalla CV (né controlli né serie croata).

## 3–4. Le due versioni

Differenza massima, su tutte le origini, k e orizzonti, tra la previsione `std` e `nostd`:

| Metodo | `TOTAL` | `CP111` |
|---|---|---|
| OLS benchmark | 0 | 0 |
| PCR (gruppi, k = 1..40) | 1,82 | 1,76 |
| FarmTreat (gruppi, k = 1..40) | 1,82 | 1,76 |
| Bai e Wang pre (divisioni, k = 2) | 1,06 | 0,81 |
| Bai e Ng tall-wide (divisioni, k = 2) | 0,92 | 0,20 |
| Bai e Ng con ristima (divisioni, k = 2) | 1,00 | 0,46 |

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
4. **Bai e Ng** è nel file dal 25 ottobre (`BaiNg_tw`, `BaiNg_ristima`): vedi la sezione qui sotto.
5. k è scelto nello step 2.5 (script 10): k = 14 nella versione std, k = 21 nella nostd. Il file ha ora
   k = 1..40 per PCR e FarmTreat (griglia allargata); le righe con k ≤ 20 non sono cambiate (controllo 6).
6. **Stagionalità di `CP111` (da decidere nello step 2.7).** Con i due blocchi, versione std, senza
   le finestre con gennaio 2017, nessun metodo batte il benchmark a 12 e 36 mesi (PCR k = 14:
   0,33 / 1,24 / 2,71; benchmark 0,37 / 1,19 / 2,15). Con la stagionalità della v2.8 (un set di
   medie + gradino 2013) lo stesso codice ritrova esattamente i numeri del memorandum (PCR 0,32 /
   1,02 / 2,02; benchmark 0,37 / 1,31 / 2,19). Tabella completa nel memorandum v2.14 (Tabella 25).
7. **Versione non standardizzata:** il k migliore della PCR per `TOTAL` a h = 12 è 20, il massimo
   della griglia (`cv_k_max` in `R/config.R`): valutare se allargarla.

## Bai e Ng (2021) tall-wide (Silvia, 25 ottobre)

Funzione `bai_ng` di `07_cv_previsioni.R`, chiamata nel ciclo sulle origini al posto del
segnaposto. Divisioni, k = 2, senza e con ristima (`BaiNg_tw`, `BaiNg_ristima`), versione std e nostd.
Per ogni origine o:

1. **Blocco alto (tall)**: la stessa PCA dei controlli usata per Bai e Wang pre (mesi 1..o+36). Da qui i
   fattori `F_tall`.
2. **Blocco largo (wide)**: mesi 1..o, controlli più serie croata. La serie croata è trattata come i
   controlli: nella versione std è standardizzata con media e sd fino all'origine, nella nostd è solo
   centrata. Da qui i caricamenti `Λ_wide`, compreso quello croato.
3. **Rotazione**: i caricamenti dei controlli della PCA tall si regrediscono su quelli della PCA wide; la
   matrice ottenuta è `H`.
4. **Controfattuale**: `F_tall,t' H Λ_wide,HR`, riportato in punti percentuali (× sd, + media). La
   costante rende nulla la media del residuo croato nel pre, come l'intercetta di Bai e Wang.
5. **Ristima**: le celle croate mancanti si riempiono con il controfattuale, si rifà una PCA sul
   pannello completo (mesi 1..o+36) e si ricalcola la parte comune croata nei mesi previsti.

**`CP111`, gennaio 2017**: Bai e Ng non ha l'impulso. Se gennaio 2017 cade nella stima è trattato come
una cella mancante: è fuori dal blocco wide e dalla media croata, e nella ristima è riempito dal modello.
È l'equivalente dell'impulso negli altri metodi, perché un impulso in OLS equivale a togliere
quell'osservazione.

### Cosa si trova

**Fino alle origini di giugno 2018 Bai e Ng coincide con Bai e Wang pre**, come previsto dal
memorandum (Sez. 9.4): con un solo trattato, stesso pannello e stesso k, cambia solo il modo di stimare
il caricamento croato. **Dalle origini di luglio 2018 si stacca, e la previsione a 36 mesi peggiora.**

RMSE sul livello a 36 mesi, versione std, punti percentuali:

| Serie | Metodo | Origini fino a giu 2018 (43) | Origini da lug 2018 (18) |
|---|---|---|---|
| `TOTAL` | Bai e Wang pre | 3,59 | 5,03 |
| `TOTAL` | Bai e Ng tall-wide | 3,58 | 5,81 |
| `TOTAL` | Bai e Ng ristima | 3,62 | 5,51 |
| `CP111` | Bai e Wang pre | 3,17 | 4,53 |
| `CP111` | Bai e Ng tall-wide | 3,18 | 7,61 |
| `CP111` | Bai e Ng ristima | 3,21 | 6,86 |

Per `CP111` le origini fino a giugno 2018 a h = 36 sono 18 (senza le finestre con gennaio 2017).

**Perché.** Dall'origine di luglio 2018 il blocco tall arriva a luglio 2021 e oltre, e contiene l'ondata
di inflazione 2021–2022. Lì nasce un secondo fattore forte (lo stesso cambio di regime delle diagnostiche
della Fase 1b). Il blocco wide si ferma all'origine (2018–2019) e quel fattore non lo contiene. Lo si vede
dalla diagnostica della rotazione (`output/fase2_cv/diagnostica_bai_ng.csv`):

| Versione std, `TOTAL` | R² fattore 1 | R² fattore 2 | Corr. canonica 1 | Corr. canonica 2 |
|---|---|---|---|---|
| Origini fino a giu 2018 | 0,97 | 0,75 | 0,998 | 0,89 |
| Origini da lug 2018 | 0,77 | 0,25 | 0,992 | 0,31 |

R²: regressione (non centrata) dei caricamenti dei controlli tall su quelli wide, fattore per fattore.
Correlazioni canoniche: tra i due fattori tall e i due fattori wide, nei mesi fino all'origine; misurano
se le due PCA vedono lo stesso spazio, qualunque sia l'ordine o il segno dei fattori.

- Il primo fattore si riallinea sempre (correlazione canonica ≥ 0,99).
- Il secondo no: tra novembre 2018 e dicembre 2019 la seconda correlazione canonica scende a
  0,05–0,30 (figura `output/fase2_cv/figure/bai_ng_correlazione_canonica.png`). Più è bassa, più
  Bai e Ng si allontana da Bai e Wang (correlazione −0,73 tra le origini per `TOTAL` e −0,66 per `CP111`, std).
- La seconda correlazione canonica scende anche prima del 2018: tra ottobre 2016 e febbraio 2017
  (fino a 0,58 per `CP111` e 0,60 per `TOTAL`) e a novembre–dicembre 2017 (fino a 0,18 per `TOTAL` e
  0,36 per `CP111`), contro una mediana di 0,89–0,91 nelle origini fino a giugno 2018. Il secondo
  fattore alle divisioni non è quindi molto forte nemmeno lontano dal 2021–2022; lì però i cali durano
  pochi mesi e spostano poco le previsioni (a 36 mesi Bai e Ng resta entro 0,2 punti di livello da
  Bai e Wang, di solito entro 0,06).
- **Non è uno scambio tra i due fattori**, che la rotazione correggerebbe: è il secondo fattore tall che
  manca nel blocco wide. L'**Assunzione C di Bai e Ng (fattori forti in ogni blocco) non regge** in queste
  origini. Il caricamento croato su quel fattore è stimato male e Bai e Ng sottostima l'inflazione del
  2021–2022: in media sulle origini da luglio 2018, a 36 mesi, 0,6 punti di livello sotto Bai e Wang per
  `TOTAL` e 2,2 per `CP111`.
- Nella versione nostd la seconda correlazione canonica scende già dal 2017 (0,4–0,6), ma Bai e Ng resta
  vicino a Bai e Wang: senza standardizzare i fattori spiegano poco della Croazia e il caricamento croato
  è quasi nullo.

**Per la Fase 3.** Nell'applicazione vera il blocco wide arriva a dicembre 2022 e contiene già il
2021–2022, quindi la CV è probabilmente più severa con Bai e Ng della stima finale. La stessa diagnostica
(R² e correlazioni canoniche tall-wide) va rifatta nella Fase 3.

### RMSE ed errore medio sul livello

RMSE (errore medio, vero − previsto: positivo = il metodo sottostima i prezzi), punti percentuali.
`CP111` senza le finestre con gennaio 2017. Numeri da `output/fase2_cv/rmse_cv.csv` e `errori_cv.csv`
(script 08).

| Serie | Versione | Metodo | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|---|
| `TOTAL` | std | Benchmark OLS | 0,26 (+0,06) | 0,92 (+0,70) | 3,93 (+3,43) |
| | | Bai e Wang pre | 0,23 (+0,08) | 1,06 (+0,87) | 4,07 (+3,81) |
| | | Bai e Ng tall-wide | 0,23 (+0,08) | 1,06 (+0,84) | 4,36 (+3,98) |
| | | Bai e Ng ristima | 0,23 (+0,08) | 1,07 (+0,87) | 4,26 (+3,93) |
| `TOTAL` | nostd | Benchmark OLS | 0,26 (+0,06) | 0,92 (+0,70) | 3,93 (+3,43) |
| | | Bai e Wang pre | 0,26 (+0,07) | 1,11 (+0,53) | 5,87 (+4,55) |
| | | Bai e Ng tall-wide | 0,27 (+0,06) | 1,11 (+0,51) | 5,82 (+4,47) |
| | | Bai e Ng ristima | 0,26 (+0,07) | 1,11 (+0,53) | 5,85 (+4,53) |
| `CP111` | std | Benchmark OLS | 0,37 (+0,01) | 1,19 (−0,20) | 2,15 (+0,18) |
| | | Bai e Wang pre | 0,34 (+0,08) | 1,15 (+0,51) | 3,91 (+3,23) |
| | | Bai e Ng tall-wide | 0,34 (+0,08) | 1,15 (+0,53) | 5,83 (+4,31) |
| | | Bai e Ng ristima | 0,34 (+0,08) | 1,17 (+0,52) | 5,36 (+4,07) |
| `CP111` | nostd | Benchmark OLS | 0,37 (+0,01) | 1,19 (−0,20) | 2,15 (+0,18) |
| | | Bai e Wang pre | 0,33 (+0,07) | 1,17 (+0,39) | 6,34 (+4,50) |
| | | Bai e Ng tall-wide | 0,33 (+0,07) | 1,17 (+0,38) | 6,34 (+4,48) |
| | | Bai e Ng ristima | 0,33 (+0,07) | 1,17 (+0,38) | 6,34 (+4,49) |

Tutti i metodi sottostimano i prezzi a 36 mesi (l'inflazione 2021–2022). A 1 e 12 mesi Bai e Ng e
Bai e Wang sono praticamente uguali; la ristima riduce l'errore a 36 mesi rispetto al tall-wide semplice,
come nelle simulazioni del paper.
