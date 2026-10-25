# Scelte della cross-validation (Fase 2, step 2.7)

**Data:** 25 ottobre 2026
**Stato: BOZZA – da approvare in gruppo.** Una scelta è aperta: la stagionalità di `CP111`
(sezione 3). Tutto il resto riprende la Tabella 28 del memorandum v2.14 (scelte approvate con la v2.12
e la v2.13), aggiornata con i risultati della Fase 2.

Riferimenti: script in `R/fase2_cv/` (07–12), report in `docs/fase2_cv/`, tabelle in
`output/fase2_cv/tabelle/`. Numeri sul livello dei prezzi, in punti percentuali; versione standardizzata
salvo dove indicato.

## 1. Scelte

Stato: **invariata** = come nella Tabella 28; **aggiornata** = stessa scelta, con i numeri della Fase 2;
**nuova** = nata nella Fase 2; **DA DECIDERE** = aperta.

### Dati e trasformazioni

| Scelta | Motivo | Stato | Dove |
|---|---|---|---|
| Stagionalità croata di `TOTAL` a due blocchi (2005–12, 2013–22) | test F (6,07 al netto dei fattori, massimo nel 2013) e CV; ingresso nell'UE nel 2013 | invariata | memorandum Sez. "Trasformazioni e stagionalità" |
| **Stagionalità di `CP111`** (due blocchi, oppure un set + gradino 2013) | vedi sezione 3 | **DA DECIDERE IN GRUPPO** | `12_stagionalita_cp111.R` |
| Gennaio 2017 di `CP111` (IVA sulla ristorazione dal 13% al 25%) escluso dalle medie stagionali; impulso nella regressione, cella mancante in Bai e Ng | aumento IVA documentato | invariata (Bai e Ng: nuova) | `07_cv_previsioni.R` |
| Standardizzato come principale; non standardizzato come confronto | varianze molto diverse tra serie; richiesta del prof | invariata | — |
| Opzione B: gruppi per PCR e FarmTreat, divisioni per Bai e Wang e Bai e Ng | ipotesi dei paper; CV | invariata | — |

### Numero di fattori

| Scelta | Motivo | Stato | Dove |
|---|---|---|---|
| **PCR e FarmTreat: k = 14 (std), k = 21 (nostd)**; griglia k = 1..40 | regola approvata: minimo dell'RMSE di `TOTAL` a h = 12, separatamente nelle due versioni; stesso k per PCR e FarmTreat. Griglia allargata da 20 a 40 perché in nostd il minimo era sul bordo (40 = 120 / 3: circa 3 mesi per parametro nella finestra più corta) | aggiornata | `10_scelta_k.R`, `controlli_10_scelta_k.md` |
| k scelto sul solo `TOTAL`; `CP111` usa lo stesso k | la domanda principale decide | invariata | — |
| Robustezze: FarmTreat con k = 13 e 15 (std; in nostd 20 e 22) | numero di fattori ± 1 | aggiornata | `scelta_k.csv` |
| Bai e Wang e Bai e Ng: k = 2 alle divisioni | fissato nella Fase 1 (criterio di Bai e Ng; tetto k ≤ 5) | invariata | Fase 1 |

Da sapere: in std k = 14 è un minimo stretto (k = 13: +20%, k = 15: +7% di RMSE a 12 mesi), ma tutta la
zona tra 14 e 22 batte nettamente il benchmark; in nostd la curva è piatta (k tra 10 e 26 entro il 5%).

### Bai e Ng

| Scelta | Motivo | Stato | Dove |
|---|---|---|---|
| Serie croata trattata come i controlli nella PCA del blocco wide (standardizzata con media e sd fino all'origine nella versione std, solo centrata nella nostd), poi riportata in punti percentuali | il paper tratta il pannello in modo uniforme | nuova | `07_cv_previsioni.R`, funzione `bai_ng` |
| Gennaio 2017 di `CP111` come cella mancante (fuori dal blocco wide, riempito nella ristima) | equivale all'impulso degli altri metodi | nuova | idem |
| Costante corretta perché il residuo croato nel pre abbia media zero | come l'intercetta di Bai e Wang | nuova | idem |
| Tall-wide con e senza ristima, entrambi nella CV | memorandum Sez. 9.4 | invariata | — |
| **Effetto minimo rilevabile di Bai e Ng: versione principale con l'RMSE su tutte le 61 origini.** Quella sulle origini fino a giugno 2018 solo come nota: il sottocampione cambia anche il periodo (anche il benchmark cambia), non solo la condizione sui fattori | — | nuova | `11_lasso_mde.R`, `controlli_11_lasso_mde.md` |
| **Bai e Wang e Bai e Ng si usano per l'effetto medio con il suo intervallo, non per il cumulato a dicembre 2025** | effetto minimo rilevabile del cumulato a 36 mesi di 10–12 punti per `TOTAL` | nuova | idem |

Risultato della CV: Bai e Ng coincide con Bai e Wang fino alle origini di giugno 2018; dopo, il secondo
fattore del blocco tall (inflazione 2021–2022) non esiste nel blocco wide e la previsione a 36 mesi
peggiora (`controlli_07_cv_previsioni.md`, sezione Bai e Ng).

### FarmTreat e lasso

| Scelta | Motivo | Stato | Dove |
|---|---|---|---|
| Lasso con BIC (al massimo n/4 serie), `glmnet(..., standardize = standardizza)` | come nel paper | aggiornata | `07_cv_previsioni.R` |
| Esito: il lasso seleziona raramente e serie senza legame economico; **FarmTreat ≈ PCR** | `TOTAL` std: almeno una serie in 20 origini su 61 (quasi sempre `ES_CP073`), differenza dalla PCR 0,008 punti al mese; `CP111` std: 1–7 serie nel 33% delle origini, senza legame con ristoranti e bar | aggiornata (va corretta la frase del memorandum "per `TOTAL` il lasso non seleziona nulla") | `11_lasso_mde.R` |

### Domande, test e campione

| Scelta | Motivo | Stato |
|---|---|---|
| `TOTAL` domanda principale, `CP111` secondaria "leggera" | interesse della domanda; `CP111` per il meccanismo | invariata |
| Test principali su `TOTAL`: impatto a gennaio 2023 (FarmTreat; effetto minimo rilevabile 0,7 punti) ed effetto medio sui 36 mesi (Bai e Wang, Bai e Ng); su `CP111` gli stessi, come evidenza secondaria | gerarchia fissata prima, contro i test multipli | invariata (numeri: `controlli_11_lasso_mde.md`) |
| Post fino a dicembre 2025, senza estensione | anni interi; H3 | invariata |
| Se i metodi divergono, più peso a FarmTreat e Bai e Ng | stesso bersaglio, non dipendono dai 36 mesi post | invariata (da tenere presente il controllo della sezione 2 per Bai e Ng) |

## 2. Controllo obbligatorio nella Fase 3 (scelta fissata)

**Prima di usare Bai e Ng nella Fase 3 si rifà la diagnostica della rotazione**, come nella CV
(`output/fase2_cv/diagnostica_bai_ng.csv`): R² della regressione dei caricamenti dei controlli tall su
quelli wide, per fattore, e **seconda correlazione canonica** tra i fattori del blocco tall (controlli
delle divisioni, 2005–2025) e quelli del blocco wide (controlli + Croazia, 2005–2022), nei mesi 2005–2022.
Si riporta per `TOTAL` e `CP111`, versione std e nostd.

Riferimenti dalla CV (std, `TOTAL`): seconda correlazione canonica 0,89 in media quando i due blocchi
vedono gli stessi fattori (origini fino a giugno 2018), 0,05–0,30 quando non li vedono (origini da
novembre 2018). **Cosa fare se risulta bassa** (per esempio presentare Bai e Ng solo come confronto) **va
deciso in gruppo prima di vedere le stime.**

## 3. Stagionalità di `CP111`: DA DECIDERE IN GRUPPO

Tre stagionalità a confronto nella CV, con tutti i metodi (script `12_stagionalita_cp111.R`, tabella
`output/fase2_cv/tabelle/stagionalita_cp111.csv` e `.tex`). Versione std, senza le finestre con gennaio
2017 (60 / 49 / 36 origini); benchmark in RMSE, altri metodi in RMSE relativo al benchmark della stessa
stagionalità (sotto 1 = batte il benchmark):

| Stagionalità | Metodo | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|
| **due blocchi** (v2.11, attuale) | benchmark OLS (RMSE) | 0,37 | 1,19 | 2,15 |
| | Bai e Wang pre | 0,92 | 0,97 | 1,82 |
| | PCR, k = 14 | 0,91 | 1,04 | 1,26 |
| | FarmTreat, k = 14 | 0,91 | 1,03 | 1,25 |
| | Bai e Ng tall-wide | 0,92 | 0,96 | 2,72 |
| | Bai e Ng con ristima | 0,92 | 0,98 | 2,49 |
| **un set di medie** | benchmark OLS (RMSE) | 0,37 | 1,21 | 2,07 |
| | Bai e Wang pre | 0,88 | 0,83 | 1,40 |
| | PCR, k = 14 | 0,87 | 0,92 | 1,11 |
| | FarmTreat, k = 14 | 0,88 | 0,92 | 1,11 |
| | Bai e Ng tall-wide | 0,89 | 0,82 | 2,51 |
| | Bai e Ng con ristima | 0,88 | 0,84 | 2,24 |
| **un set + gradino 2013** (v2.8) | benchmark OLS (RMSE) | 0,37 | 1,31 | 2,19 |
| | Bai e Wang pre | 0,88 | 0,83 | 1,04 |
| | PCR, k = 14 | 0,86 | 0,78 | **0,92** |
| | FarmTreat, k = 14 | 0,86 | 0,78 | **0,92** |
| | Bai e Ng tall-wide | 0,88 | 0,82 | 2,04 |
| | Bai e Ng con ristima | 0,88 | 0,85 | 1,77 |

Note sulla tabella:
- I numeri del benchmark, di Bai e Wang e della PCR per "un set" e "un set + gradino" sono quelli della
  Tabella 25 del memorandum v2.14 (controllo dello script 12); "due blocchi" coincide con lo script 07.
- **Bai e Ng con il gradino** non è definito nel paper (non ha regressori). Per questo confronto il
  coefficiente del gradino si stima nella regressione croata pre sui fattori tall (come in Bai e Wang),
  si toglie dalla serie, si fa il tall-wide sul resto e lo si rimette nella previsione. Se si sceglie il
  gradino, questa scelta va confermata.
- Bai e Ng resta peggiore di Bai e Wang a 36 mesi con tutte e tre le stagionalità: è il problema dei
  fattori del 2021–2022 (sezione 2), non della stagionalità.
- Versione nostd nel file `.csv` e nel `.tex`: stesso ordine (il gradino aiuta a 12 mesi, a 36 mesi nessun
  metodo batte il benchmark con nessuna stagionalità).
- "Un set di medie" senza gradino è intermedio e non è proposto come scelta: è la robustezza già prevista
  per `TOTAL`.

### Opzione A: tenere i due blocchi (scelta attuale, v2.11)

- **A favore:** stesso trattamento di `TOTAL`, più semplice da spiegare; motivazione istituzionale
  dell'ingresso nell'UE nel 2013; rispetta la regola approvata con la v2.12 "**nessuna scelta presa
  guardando `CP111`**" (la stagionalità a due blocchi è stata decisa su `TOTAL` e applicata a entrambe).
- **Contro:** nessun metodo batte il benchmark a 36 mesi, e a 12 mesi solo Bai e Wang e Bai e Ng, di poco
  (0,96–0,98, cioè alla pari). Per `CP111` le medie del secondo blocco tolgono tutto lo spostamento
  dell'inflazione media dei ristoranti dal 2013, anche la parte spiegata dai fattori.
- Effetto minimo rilevabile di `CP111` (PCR, 2,8 × RMSE): circa 0,9 / 3,5 / 7,6 punti; il migliore a 36
  mesi è il benchmark (6,0).

### Opzione B: un set di medie + gradino 2013 (come nella v2.8)

- **A favore:** CV migliore: PCR e FarmTreat battono il benchmark a 12 mesi (0,78) e a 36 mesi (0,92);
  il test F non trova un cambio della **forma** stagionale per `CP111` (F = 1,53 al netto dei fattori), solo
  dell'inflazione media, che il gradino cattura togliendo solo la parte non spiegata dai fattori; 12
  parametri in meno.
- **Contro:** è una scelta presa **guardando `CP111`** (e la sua CV), contro la regola della v2.12; `CP111`
  e `TOTAL` avrebbero trattamenti diversi; Bai e Ng ha bisogno del primo passo per il gradino descritto
  sopra.
- Effetto minimo rilevabile di `CP111` (PCR, 2,8 × RMSE): circa 0,9 / 2,9 / 5,7 punti, contro 0,9 / 3,5 /
  7,6 con i due blocchi.

Per `TOTAL` non cambia nulla in nessuna delle due opzioni.

**Cosa va fatto dopo la decisione.** Con l'opzione A: niente (è già nei file). Con l'opzione B: cambiare
la destagionalizzazione di `CP111` nello script 07 (e di conseguenza in 08–11) e nei file `destag` della
Fase 1 usati nella Fase 3; aggiornare la robustezza "un set di medie" per `CP111`; scrivere nel paper che
la scelta è stata presa dopo la CV di `CP111`.
