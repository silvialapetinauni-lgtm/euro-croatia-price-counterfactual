# Scelta di k per PCR e FarmTreat (`10_scelta_k.R`, Fase 2, step 2.5) — 25 ottobre 2026

Script: [`R/fase2_cv/10_scelta_k.R`](../../R/fase2_cv/10_scelta_k.R). Input: `output/fase2_cv/rmse_cv.csv`
(script 08). Output: `output/fase2_cv/scelta_k.csv` e `output/fase2_cv/figure/scelta_k_TOTAL.png`.
Ordine di esecuzione: 07 → 08 → **10** → 09 (la tabella dello script 09 legge il k scelto).

**Regola** (memorandum v2.12, approvata; Sez. 5.6): k = quello con l'RMSE sul livello più basso per
`TOTAL` a h = 12, scelto separatamente nella versione std e nella nostd con la stessa regola. `CP111` usa
lo stesso k e non entra nella scelta. Se PCR e FarmTreat dessero k diversi lo script non sceglierebbe
(decisione di gruppo): non succede.

## Risultato

| Versione | k scelto (PCR) | k scelto (FarmTreat) | RMSE `TOTAL`, h = 12 | RMSE relativo, h = 1 / 12 / 36 |
|---|---|---|---|---|
| std (principale) | **14** | **14** | 0,414 (PCR), 0,411 (FarmTreat) | 0,91 / 0,45 / 0,23 |
| nostd (confronto) | **21** | **21** | 0,817 | 0,93 / 0,89 / 1,02 |

PCR e FarmTreat scelgono lo stesso k in tutte e due le versioni: il lasso di FarmTreat cambia la
previsione di pochissimo, quindi le due curve sono quasi sovrapposte.

![RMSE di TOTAL al variare di k](../../output/fase2_cv/figure/scelta_k_TOTAL.png)

## Versione std: il minimo resta a k = 14

È lo stesso k della v2.8. La curva però **non è piatta** vicino al minimo: k = 14 è un minimo stretto.

| k | 13 | **14** | 15 | 16 | 17 | 20 | 21 |
|---|---|---|---|---|---|---|---|
| RMSE `TOTAL`, h = 12 (PCR) | 0,495 | **0,414** | 0,443 | 0,461 | 0,429 | 0,489 | 0,487 |
| Distanza dal minimo | +20% | 0 | +7% | +11% | +4% | +18% | +18% |

- Solo k = 14 e k = 17 stanno entro il 5% del minimo.
- Tutta la zona tra k = 14 e 22 resta comunque molto migliore del benchmark (RMSE relativo tra 0,45 e
  0,54 a 12 mesi). La conclusione "con i gruppi la PCR batte nettamente il benchmark" non dipende da k = 14.
- A h = 36 il minimo è ancora a k = 14; a h = 1 è a k = 9 (ma a 1 mese le differenze tra k sono piccole:
  0,23–0,24 tra k = 5 e 14).
- Con 61 origini sovrapposte, parte della differenza tra k = 14 e i vicini è fortuna: il valore di k = 14
  va letto come "una dozzina abbondante di fattori", non come un numero esatto.

## Versione nostd: griglia allargata, il minimo è k = 21

Con la griglia fino a 20 il minimo era sul bordo (k = 20). Ho portato `cv_k_max` da 20 a **40** in
`R/config.R`. Motivo: nella finestra di stima più corta (120 mesi) la regressione croata con k fattori ha
k + 1 parametri (k + 2 per `CP111` con l'impulso); 40 = 120 / 3 lascia circa 3 mesi per parametro. Oltre,
la regressione sarebbe quasi satura e si adatterebbe al rumore. La PCA dei controlli usa almeno 156 mesi
(120 + 36), quindi 40 componenti si calcolano senza problemi.

- Il minimo è a **k = 21**, appena oltre il vecchio bordo e lontano dal nuovo (40). La curva sale dopo
  k = 26 (0,88–0,98 tra k = 30 e 40).
- Il bordo non nascondeva molto: k = 21 è meglio di k = 20 solo dello 0,3%. **La curva è piatta**: tutti i
  k tra 10 e 26 (tranne 14) stanno entro il 5% del minimo (0,82–0,86).
- A h = 36 il minimo nostd è a k = 24; a h = 1 a k = 13.

## Le previsioni già calcolate non cambiano

Allargare la griglia aggiunge solo righe (k = 21..40 per PCR e FarmTreat): `previsioni_cv.csv.gz` passa
da 386.496 a 737.856 righe. Controllo 6 dello script 07: **differenza massima 0** su tutte le 386.496 righe
già presenti (k = 1..20 di PCR e FarmTreat e tutti gli altri metodi), sia in `previsto` sia in `vero`, al
lancio che ha allargato la griglia (nei lanci successivi il controllo confronta con il lancio precedente:
dopo la compressione del csv, 737.856 righe identiche). Anche
il lasso per k ≤ 20 è identico. Lo script 08 ora calcola il numero di righe atteso da `cv_k_max`, invece di
averlo scritto a mano.

## Robustezze (k scelto − 1 e + 1)

RMSE relativo al benchmark, h = 1 / 12 / 36 (`CP111` senza le finestre con gennaio 2017).

| Versione | Metodo | k | `TOTAL` | `CP111` |
|---|---|---|---|---|
| std | FarmTreat | 13 | 0,88 / 0,53 / 0,27 | 0,91 / 1,04 / 1,29 |
| std | FarmTreat | **14** | 0,91 / 0,45 / 0,23 | 0,91 / 1,03 / 1,25 |
| std | FarmTreat | 15 | 0,92 / 0,48 / 0,25 | 0,92 / 1,00 / 1,26 |
| std | PCR | 13 | 0,89 / 0,54 / 0,27 | 0,90 / 1,05 / 1,30 |
| std | PCR | **14** | 0,91 / 0,45 / 0,23 | 0,91 / 1,04 / 1,26 |
| std | PCR | 15 | 0,93 / 0,48 / 0,25 | 0,91 / 1,02 / 1,27 |
| nostd | FarmTreat | 20 | 0,93 / 0,89 / 1,05 | 0,91 / 0,99 / 2,10 |
| nostd | FarmTreat | **21** | 0,93 / 0,89 / 1,02 | 0,92 / 0,98 / 2,06 |
| nostd | FarmTreat | 22 | 0,92 / 0,89 / 1,00 | 0,90 / 0,99 / 2,06 |

Le robustezze previste (FarmTreat con k = 13 e 15) non cambiano le conclusioni: per `TOTAL` FarmTreat batte
nettamente il benchmark a 12 e 36 mesi con tutti e tre i k (RMSE sul livello a 12 mesi 0,49 / 0,41 / 0,44);
per `CP111` a 36 mesi non lo batte con nessuno dei tre (1,25–1,29). Tutti i valori, per ogni k da 1 a 40,
sono in `scelta_k.csv`.

## Formato di `output/fase2_cv/scelta_k.csv`

Una riga per versione × metodo (PCR, FarmTreat) × k (1..40), 160 righe: `ruolo` (`scelto`, `robustezza`
per k scelto ± 1, vuoto altrimenti), `k_scelto` (vuoto se PCR e FarmTreat non concordano), `k_minimo`
(il minimo di quel metodo), `distanza_dal_minimo_pct` (RMSE di `TOTAL` a h = 12 rispetto al minimo, in %),
`rmse_TOTAL_h1/h12/h36`, `rel_TOTAL_h1/h12/h36` (relativo al benchmark), `rmse_CP111_h1/h12/h36`.
