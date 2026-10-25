# Controlli di `08_cv_errori.R` (Fase 2, step 2.4, prima parte) — 25 ottobre 2026

Script: [`R/fase2_cv/08_cv_errori.R`](../../R/fase2_cv/08_cv_errori.R); formato dei file in
[`R/fase2_cv/README.md`](../../R/fase2_cv/README.md). Input: `output/fase2_cv/previsioni_cv.csv.gz`
(script 07, non modificato). I numeri qui sotto vengono da `output/fase2_cv/controlli_errori_cv.txt`,
che lo script riscrive a ogni esecuzione.

| # | Controllo | Esito |
|---|---|---|
| 0 | Lo script gira da capo a fondo senza interventi a mano | **OK** — `Rscript R/fase2_cv/08_cv_errori.R`, meno di un secondo |
| 1 | Origini usate: `TOTAL` 61 / 61 / 61, `CP111` 60 / 49 / 36 a h = 1 / 12 / 36 | **OK** |
| 2 | `CP111`: nessun errore usato ha gennaio 2017 tra i primi h mesi previsti | **OK** — vedi sotto |
| 3 | RMSE della versione std uguali al memorandum v2.14 (seconda cifra decimale) | **OK** — 18 numeri su 18 |
| 4 | RMSE relativo del benchmark = 1 | **OK** |

## Errore sul livello

Le variazioni mensili sono `100 · Δlog P`. Sommando le prime h si ottiene di quanto è salito il prezzo
(in log, cioè circa in %) dall'origine. Previsione e realtà partono dallo stesso livello all'origine,
quindi `somma(vero − previsto)` sui primi h mesi è lo scarto percentuale tra il prezzo vero e quello
previsto dopo h mesi. Le medie stagionali si cancellano: tornando al livello si riaggiungono uguali
a tutti e due.

## 2. Gennaio 2017 per `CP111`

Il filtro usa la colonna `mese`: un errore a orizzonte h è escluso se gennaio 2017 è tra i mesi
previsti 1..h di quell'origine. Le origini escluse sono:

| h | Origini escluse | Quante | Restano |
|---|---|---|---|
| 1 | dic 2016 | 1 | 60 |
| 12 | gen 2016 – dic 2016 | 12 | 49 |
| 36 | dic 2014 – dic 2016 | 25 | 36 |

In `errori_cv.csv` le righe escluse restano, con `usata = FALSE`, per poterle guardare.

## 3. Confronto con il memorandum v2.14 (versione std, RMSE sul livello, punti percentuali)

| Serie | Metodo | k | h = 1 | h = 12 | h = 36 | Memorandum | RMSE relativo (h = 1 / 12 / 36) |
|---|---|---|---|---|---|---|---|
| `TOTAL` | OLS benchmark | — | 0,263 | 0,918 | 3,931 | 0,26 / 0,92 / 3,93 | 1 / 1 / 1 |
| `TOTAL` | Bai e Wang pre (divisioni) | 2 | 0,232 | 1,063 | 4,072 | 0,23 / 1,06 / 4,07 | 0,88 / 1,16 / 1,04 |
| `TOTAL` | PCR (gruppi) | 14 | 0,238 | 0,414 | 0,900 | 0,24 / 0,41 / 0,90 | 0,91 / 0,45 / 0,23 |
| `CP111` | OLS benchmark | — | 0,367 | 1,191 | 2,148 | 0,37 / 1,19 / 2,15 | 1 / 1 / 1 |
| `CP111` | Bai e Wang pre (divisioni) | 2 | 0,336 | 1,149 | 3,909 | 0,34 / 1,15 / 3,91 | 0,92 / 0,96 / 1,82 |
| `CP111` | PCR (gruppi) | 14 | 0,332 | 1,242 | 2,709 | 0,33 / 1,24 / 2,71 | 0,91 / 1,04 / 1,26 |

`CP111` con la stagionalità a due blocchi, senza le finestre con gennaio 2017. FarmTreat a k = 14 è
in `rmse_cv.csv` (per `TOTAL` 0,239 / 0,411 / 0,893, come nel report dello script 07).

## Figura

![Errore a 12 mesi per origine](../../output/fase2_cv/figure/errore_h12_per_origine.png)

`output/fase2_cv/figure/errore_h12_per_origine.png`: `TOTAL`, versione std, errore a h = 12 per
origine (vero − previsto; positivo = prezzi saliti più del previsto).

- Benchmark e Bai e Wang pre sbagliano quasi sempre dalla stessa parte (errore positivo, in media
  +0,9 / +1,1 punti nelle origini 2014–2016): sottostimano i prezzi croati. La PCR a k = 14 è
  centrata sullo zero.
- Nelle origini del 2019 (che a h = 12 prevedono il 2020) la PCR sbaglia nell'altra direzione
  (fino a −1 punto: prezzi croati saliti meno del previsto nel 2020). Benchmark e Bai e Wang lì
  sbagliano meno. Il peggioramento delle ultime origini si vede soprattutto a h = 36, che arriva al
  2022: per l'origine di dic 2019 l'errore a 36 mesi è 9,5 punti per il benchmark, 7,8 per Bai e
  Wang pre e 1,0 per la PCR.

## Da sapere per gli step successivi

1. **k sul bordo della griglia.** Il k che minimizza l'RMSE è 20 (il massimo di `cv_k_max`) in molti
   casi: `TOTAL` nostd a h = 12 e 36, `CP111` std a tutti gli h. Per `TOTAL` std il minimo è a k = 14
   (h = 12 e 36). La regola del gruppo sceglie k sul solo `TOTAL` a h = 12 (step 2.5), quindi nella
   versione std la griglia basta; nella nostd no. **Aggiornamento (step 2.5):** griglia allargata a 40; il
   minimo nostd di `TOTAL` a h = 12 è a k = 21 (`docs/fase2_cv/controlli_10_scelta_k.md`).
2. **`CP111`: nessun metodo batte il benchmark a 36 mesi** con la stagionalità a due blocchi (PCR k = 14:
   RMSE relativo 1,26; Bai e Wang 1,82). Con k = 20 la PCR batterebbe il benchmark a 12 mesi (0,83) ma
   non a 36 (1,12). Resta la decisione dello step 2.7 sulla stagionalità.
3. **Versione non standardizzata, `TOTAL`, k = 14:** la PCR batte il benchmark a 12 mesi (0,86 contro
   0,92) ma non a 36 (4,29 contro 3,93). La versione std è molto migliore a 12 e 36 mesi.
4. **Bai e Ng** (25 ottobre): ora è nel file delle previsioni (`BaiNg_tw`, `BaiNg_ristima`) e quindi anche
   in `errori_cv.csv` e `rmse_cv.csv`. Nello script è cambiato solo il numero di righe atteso, che dallo step 2.5 si calcola da `cv_k_max`; i
   controlli 1–4 restano tutti OK. Risultati nel report dello script 07, sezione "Bai e Ng".
