# Scelte della cross-validation (Fase 2, step 2.7)

**Data:** 28 ottobre 2026
**Stato: approvate dal gruppo il 28 ottobre 2026, prima di guardare qualsiasi stima della Fase 3.**
(Bozza del 25 ottobre, PR #19.) Riprende la Tabella 28 del memorandum v2.14 (scelte approvate con la
v2.12 e la v2.13), aggiornata con i risultati della Fase 2 e con le decisioni del 28 ottobre: stagionalità
di `CP111` (sezione 3), regola per Bai e Ng nella Fase 3 (sezione 2), nuovo ruolo di `CP111` (sezione 4).

**Aggiornamento del 28 ottobre 2026** (dopo il merge della PR #19): tolto Bai e Ng con k = 1 dalla regola
della sezione 2 (motivazione: "Nessun metodo da cui si legge un risultato nel testo, né un suo sostituto, è usato nella Fase 3 senza essere stato valutato nella CV. Le robustezze in appendice non richiedono la CV: servono a verificare se segno e ordine di grandezza cambiano con una scelta, e non se ne interpreta la significatività né l'effetto minimo rilevabile.");
niente test di Diebold e Mariano: i metodi si confrontano solo con l'RMSE della CV.

**Aggiornamento del 28 ottobre 2026** (decisione del gruppo, prima di guardare qualsiasi stima della Fase 3):
l'impatto di `TOTAL` si testa esattamente come quello di `CP111`, per coerenza (sezione 5).

**Aggiornamento del 28 ottobre 2026** (decisione del gruppo, prima di guardare qualsiasi stima della Fase 3):
scelte di inferenza di Bai e Wang (sezione 6).

Riferimenti: script in `R/fase2_cv/` (07–12), report in `docs/fase2_cv/`, tabelle in
`output/fase2_cv/tabelle/`. Numeri sul livello dei prezzi, in punti percentuali; versione standardizzata
salvo dove indicato.

## 1. Scelte

Stato: **invariata** = come nella Tabella 28; **aggiornata** = stessa scelta, con i numeri della Fase 2;
**nuova** = nata nella Fase 2; **decisa il 28/10** = decisa dal gruppo il 28 ottobre 2026.

### Dati e trasformazioni

| Scelta | Motivo | Stato | Dove |
|---|---|---|---|
| Stagionalità croata di `TOTAL` a due blocchi (2005–12, 2013–22) | test F (6,07 al netto dei fattori, massimo nel 2013) e CV; ingresso nell'UE nel 2013 | invariata | memorandum Sez. "Trasformazioni e stagionalità" |
| **Stagionalità di `CP111` a due blocchi (opzione A)**, senza gradino | restiamo coerenti con `TOTAL` e con la regola approvata nella v2.12 ("nessuna scelta presa guardando `CP111`") | **decisa il 28/10** | sezione 3 |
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
| Bai e Ng con k = 1: **non usato** (era il sostituto di Bai e Ng con k = 2 nel caso ρ₂ < 0,71; tolto il 28/10) | Nessun metodo da cui si legge un risultato nel testo, né un suo sostituto, è usato nella Fase 3 senza essere stato valutato nella CV. Le robustezze in appendice non richiedono la CV: servono a verificare se segno e ordine di grandezza cambiano con una scelta, e non se ne interpreta la significatività né l'effetto minimo rilevabile. Nella CV Bai e Ng c'è solo con k = 2 | **decisa il 28/10** | — |
| Robustezze in appendice non valutate nella CV (Bai e Wang con k = 1, Bai e Ng ai gruppi con k = 3, pannelli incrociati): restano | si leggono solo segno e ordine di grandezza, senza significatività né effetto minimo rilevabile | **decisa il 28/10** | memorandum Sez. 11.2 |

Da sapere: in std k = 14 è un minimo stretto (k = 13: +20%, k = 15: +7% di RMSE a 12 mesi), ma tutta la
zona tra 14 e 22 batte nettamente il benchmark; in nostd la curva è piatta (k tra 10 e 26 entro il 5%).

### Bai e Ng

| Scelta | Motivo | Stato | Dove |
|---|---|---|---|
| Serie croata trattata come i controlli nella PCA del blocco wide (standardizzata con media e sd fino all'origine nella versione std, solo centrata nella nostd), poi riportata in punti percentuali | il paper tratta il pannello in modo uniforme | nuova | `07_cv_previsioni.R`, funzione `bai_ng` |
| Gennaio 2017 di `CP111` come cella mancante (fuori dal blocco wide, riempito nella ristima) | equivale all'impulso degli altri metodi | nuova | idem |
| Costante corretta perché il residuo croato nel pre abbia media zero | come l'intercetta di Bai e Wang | nuova | idem |
| Tall-wide con e senza ristima, entrambi nella CV | memorandum Sez. 9.4 | invariata | — |
| **Regola per la Fase 3: Bai e Ng (k = 2) nel testo solo se ρ₂ ≥ 0,71** | sezione 2 | **decisa il 28/10** | — |
| **Effetto minimo rilevabile di Bai e Ng: versione principale con l'RMSE su tutte le 61 origini.** Quella sulle origini fino a giugno 2018 solo come nota: il sottocampione cambia anche il periodo (anche il benchmark cambia), non solo la condizione sui fattori | — | nuova | `11_lasso_mde.R`, `controlli_11_lasso_mde.md` |
| **Bai e Wang e Bai e Ng si usano per l'effetto medio con il suo intervallo, non per il cumulato a dicembre 2025** | effetto minimo rilevabile del cumulato a 36 mesi di 10–12 punti per `TOTAL` | nuova | idem |
| Gradino 2013 in Bai e Ng (primo passo come in Bai e Wang, proposto per il confronto delle stagionalità) | serviva solo con l'opzione B | **non applicato** | `12_stagionalita_cp111.R` (solo documentazione) |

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
| `TOTAL` domanda principale, con l'analisi completa: percorso mensile, cumulato, effetto medio | interesse della domanda | invariata |
| Test principali su `TOTAL`: impatto a gennaio 2023 (FarmTreat, test della sezione 5; effetto minimo rilevabile 0,7 punti) ed effetto medio sui 36 mesi (Bai e Wang; Bai e Ng secondo la regola della sezione 2) | gerarchia fissata prima, contro i test multipli | invariata (Bai e Ng e test dell'impatto: decisi il 28/10) |
| **`CP111`: test secondario all'impatto** (gennaio 2023, h = 1); cumulato a 12 e 36 mesi solo descrittivo, in appendice | sezione 4 | **decisa il 28/10** (sostituisce "su `CP111` gli stessi test, come evidenza secondaria") |
| Confronto tra i metodi solo con l'RMSE della CV (relativo al benchmark); come controllo di stabilità, il sottocampione delle origini fino a giugno 2018. Niente test di Diebold e Mariano (tolti anche i p-value della v2.8 dal memorandum) | le 61 origini non sono indipendenti; piccole differenze non si leggono come vittorie | **decisa il 28/10** |
| Post fino a dicembre 2025, senza estensione | anni interi; H3 | invariata |
| Se i metodi divergono, più peso a FarmTreat e Bai e Ng | stesso bersaglio, non dipendono dai 36 mesi post | invariata; se ρ₂ < 0,71 Bai e Ng va in appendice (sezione 2) e nel testo restano Bai e Wang e FarmTreat |

## 2. Regola per Bai e Ng nella Fase 3 (decisa il 28 ottobre 2026)

**Prima di qualsiasi stima sulla Croazia** si calcolano le correlazioni canoniche tra i fattori della PCA
**tall** (solo i controlli europei delle divisioni, gennaio 2005 – dicembre 2025) e quelli della PCA
**wide** (controlli + Croazia, gennaio 2005 – dicembre 2022), sui mesi pre (2005–2022), con k = 2, come
nella diagnostica della CV (`output/fase2_cv/diagnostica_bai_ng.csv`).

**Soglia: ρ₂ ≥ 0,71** (= 1/√2), cioè ρ₂² ≥ 0,5.

**Motivazione.** ρ₂² è l'R² della direzione meno condivisa tra le due PCA: chiediamo che almeno metà
della sua variazione sia comune, in modo che la rotazione tra PCA tall e wide sia affidabile (Assunzione C
di Bai e Ng: fattori forti in ogni blocco). **È una regola decisionale fissata in anticipo, non un test
statistico.**

**Cosa dice la CV** (`TOTAL`, versione std, 61 origini; distanza tra Bai e Ng tall-wide e Bai e Wang pre,
sul livello a 36 mesi):
- quando i due blocchi vedono gli stessi fattori (origini fino a giugno 2018) ρ₂ vale in media 0,89;
  quando la rotazione fallisce (origini da novembre 2018) ρ₂ vale 0,05–0,30;
- **in tutte le 41 origini con ρ₂ ≥ 0,71, Bai e Ng resta entro 0,15 punti da Bai e Wang** (`CP111`: 37
  origini, entro 0,19);
- delle 20 origini con ρ₂ < 0,71, in 8 la distanza supera 0,5 punti (fino a 1,7; `CP111` fino a 6,9); le
  altre restano vicine a Bai e Wang (per esempio ottobre–dicembre 2016 e novembre 2017, con ρ₂ = 0,18–0,68).

La soglia quindi **non separa esattamente** i due gruppi di origini: è **prudente**. Nella CV non ha mai
accettato un caso in cui la rotazione fallisce, ma ne scarta alcuni in cui Bai e Ng sarebbe andato bene.

**Cosa si fa:**
- **ρ₂ ≥ 0,71:** Bai e Ng si usa come previsto, anche come ponte tra Bai e Wang e FarmTreat.
- **ρ₂ < 0,71:** Bai e Ng con k = 2 va in appendice; nel testo l'effetto medio si presenta con Bai e Wang
  e FarmTreat, senza altre versioni di Bai e Ng. (Bai e Ng con k = 1, previsto nella prima versione della
  regola come sostituto, è stato tolto il 28 ottobre: nella CV Bai e Ng c'è solo con k = 2, e nessun metodo
  da cui si legge un risultato nel testo, né un suo sostituto, è usato nella Fase 3 senza essere stato
  valutato nella CV.)
- **In ogni caso si riportano entrambe le correlazioni canoniche (ρ₁ e ρ₂)**, non solo l'esito della
  regola, e l'R² della rotazione per fattore.

La regola si applica alla specificazione principale (`TOTAL`, versione std); per `CP111` e per la versione
nostd ρ₁ e ρ₂ si riportano come descrittivi.

## 3. Stagionalità di `CP111`: due blocchi (decisa il 28 ottobre 2026)

**Scelta: opzione A, due blocchi (2005–2012, 2013–2022), senza gradino**, come per `TOTAL`.

**Motivazione: restiamo coerenti con `TOTAL` e con la regola approvata nella v2.12** ("nessuna scelta
presa guardando `CP111`"). Nessun file da cambiare: è già la stagionalità degli script 07–11 e dei file
`destag` della Fase 1.

**Documentazione in appendice.** Lo script `12_stagionalita_cp111.R` e la sua tabella
(`output/fase2_cv/tabelle/stagionalita_cp111.csv` e `.tex`) restano come documentazione: in appendice si
riporta la tabella della CV con le tre stagionalità, **senza stime della Fase 3 con il gradino**.

CV di `CP111` con le tre stagionalità, versione std, senza le finestre con gennaio 2017 (60 / 49 / 36
origini); benchmark in RMSE, altri metodi in RMSE relativo al benchmark della stessa stagionalità (sotto
1 = batte il benchmark):

| Stagionalità | Metodo | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|
| **due blocchi** (scelta) | benchmark OLS (RMSE) | 0,37 | 1,19 | 2,15 |
| | Bai e Wang pre | 0,92 | 0,97 | 1,82 |
| | PCR, k = 14 | 0,91 | 1,04 | 1,26 |
| | FarmTreat, k = 14 | 0,91 | 1,03 | 1,25 |
| | Bai e Ng tall-wide | 0,92 | 0,96 | 2,72 |
| | Bai e Ng con ristima | 0,92 | 0,98 | 2,49 |
| un set di medie | benchmark OLS (RMSE) | 0,37 | 1,21 | 2,07 |
| | Bai e Wang pre | 0,88 | 0,83 | 1,40 |
| | PCR, k = 14 | 0,87 | 0,92 | 1,11 |
| | FarmTreat, k = 14 | 0,88 | 0,92 | 1,11 |
| | Bai e Ng tall-wide | 0,89 | 0,82 | 2,51 |
| | Bai e Ng con ristima | 0,88 | 0,84 | 2,24 |
| un set + gradino 2013 (v2.8) | benchmark OLS (RMSE) | 0,37 | 1,31 | 2,19 |
| | Bai e Wang pre | 0,88 | 0,83 | 1,04 |
| | PCR, k = 14 | 0,86 | 0,78 | 0,92 |
| | FarmTreat, k = 14 | 0,86 | 0,78 | 0,92 |
| | Bai e Ng tall-wide | 0,88 | 0,82 | 2,04 |
| | Bai e Ng con ristima | 0,88 | 0,85 | 1,77 |

Note sulla tabella:
- I numeri del benchmark, di Bai e Wang e della PCR per "un set" e "un set + gradino" sono quelli della
  Tabella 25 del memorandum v2.14 (controllo dello script 12); "due blocchi" coincide con lo script 07.
- Bai e Ng con il gradino usa il primo passo descritto nello script 12 (coefficiente del gradino stimato
  come in Bai e Wang): serve solo a questa tabella ed è **non applicato** nelle stime.
- Bai e Ng resta peggiore di Bai e Wang a 36 mesi con tutte e tre le stagionalità: è il problema dei
  fattori del 2021–2022 (sezione 2), non della stagionalità.
- Versione nostd nel file `.csv` e nel `.tex`.

**Cosa si accetta con questa scelta (da dire nel paper).** Con i due blocchi, per `CP111` nessun metodo
batte il benchmark a 36 mesi, e a 12 mesi solo Bai e Wang e Bai e Ng, di poco (0,96–0,98, cioè alla
pari). Il test F non trova un cambio della forma stagionale per `CP111` (F = 1,53 al netto dei fattori) e
con un set + gradino la CV sarebbe migliore (PCR 0,78 a 12 mesi, 0,92 a 36); non lo usiamo perché sarebbe
una scelta presa guardando `CP111`. Per `CP111` a h = 1, l'unico orizzonte del suo test (sezione 4), le
tre stagionalità danno quasi lo stesso errore (FarmTreat: RMSE relativo 0,86–0,91).

## 4. `CP111`: test secondario all'impatto (deciso il 28 ottobre 2026)

**`TOTAL` resta l'analisi principale e completa** (percorso mensile, cumulato, effetto medio). **Per
`CP111` il risultato principale è solo l'impatto a gennaio 2023 (h = 1):**

1. **Controfattuale:** FarmTreat, k = 14, versione std, stimato fino a dicembre 2022.
2. **Effetto** = vero − previsto a gennaio 2023, in punti sul livello dei prezzi.
3. **Significatività, in due modi:**
   - **t = effetto / RMSE a h = 1 della CV di `CP111`**, soglia 1,96. Con FarmTreat l'RMSE a h = 1 è 0,334
     (60 origini), quindi è significativo un effetto di almeno 0,65 punti in valore assoluto;
   - **p-value empirico, a due code:** p = (1 + numero di errori della CV a h = 1 con |e| ≥ |effetto|) / 61.
     Gli errori sono i 60 della CV di `CP111` a h = 1 (FarmTreat, stessa specificazione, senza la finestra
     con gennaio 2017), contati in valore assoluto; l'effetto vero conta come uno dei 61 casi. Così il
     p-value non è mai 0: il minimo è 1/61 (circa 0,016).
4. **Robustezza:** stesso test con il benchmark OLS (RMSE a h = 1: 0,367, soglia 0,72) e con Bai e Wang
   pre (0,336, soglia 0,66), ciascuno con i propri 60 errori della CV.

**Come si legge il risultato (fissato ora, prima delle stime).**
- **0,65 punti** (FarmTreat; 0,72 con il benchmark, 0,66 con Bai e Wang) è la **soglia di
  significatività sull'effetto stimato**: |t| ≥ 1,96.
- **0,9 punti** è l'**effetto minimo rilevabile** (2,8 × RMSE con FarmTreat): riguarda l'effetto **vero** e
  descrive la potenza del test (un effetto vero di 0,9 punti si trova significativo l'80% delle volte).
  **Non è una soglia sul risultato.**
- **Se l'effetto stimato è significativo e positivo:** "aumento significativo dei prezzi dei ristoranti
  all'impatto".
- **Se l'effetto stimato è significativo e negativo:** "diminuzione significativa dei prezzi dei
  ristoranti all'impatto". Poiché il meccanismo atteso del cambio moneta (arrotondamenti, costi di cambio
  dei listini) predice aumenti, un effetto negativo va discusso come risultato inatteso, considerando prima
  altre spiegazioni (altri shock croati di gennaio 2023, problemi di misura), e non attribuito all'euro
  senza ulteriori verifiche.
- **Se non è significativo:** "escludiamo effetti dell'ordine di 0,9 punti o più, che avremmo visto con
  buona probabilità; effetti più piccoli restano possibili". **Mai "l'euro non ha avuto effetto".**

**Il cumulato di `CP111` a 12 e 36 mesi va in appendice, solo come descrittivo** (senza test).

**Nota: dal 1° gennaio 2023 la Croazia è entrata anche nell'area Schengen.** L'effetto stimato include
quindi tutto ciò che è successo alla Croazia in quel mese; l'euro è il candidato principale.

## 5. Test dell'impatto di `TOTAL` (deciso il 28 ottobre 2026)

Deciso dal gruppo il 28 ottobre 2026, prima di guardare qualsiasi stima della Fase 3: **l'impatto di
`TOTAL` si testa esattamente come quello di `CP111`** (sezione 4), per coerenza.

1. **Controfattuale:** FarmTreat, k = 14, versione std, stimato fino a dicembre 2022.
2. **Effetto** = osservato − previsto a gennaio 2023, in punti sul livello dei prezzi.
3. **Significatività, in due modi:**
   - **t = effetto / RMSE a h = 1 della CV di `TOTAL`** (FarmTreat), soglia |t| ≥ 1,96;
   - **p-value empirico, a due code:** p = (1 + numero di errori della CV a h = 1 con |e| ≥ |effetto|) / 62.
     Gli errori sono i 61 della CV di `TOTAL` a h = 1 (FarmTreat, stessa specificazione), contati in
     valore assoluto; l'effetto vero conta come uno dei 62 casi. Il minimo è 1/62 (circa 0,016). Il più
     grande dei 61 errori è 0,54 punti: oltre questo valore p è già il minimo.
4. **Robustezza:** stesso test con il benchmark OLS e con Bai e Wang pre, ciascuno con i propri 61 errori
   della CV.

**Soglie di significatività in punti** (1,96 × RMSE a h = 1 della CV, 61 origini, versione std):

| Metodo | RMSE a h = 1 | Soglia di significatività | Effetto minimo rilevabile (2,8 × RMSE) |
|---|---|---|---|
| **FarmTreat, k = 14** | 0,239 | **0,47** | 0,67 |
| Benchmark OLS | 0,263 | 0,51 | 0,74 |
| Bai e Wang pre, k = 2 | 0,232 | 0,46 | 0,65 |

**Come si legge il risultato (fissato ora, prima delle stime).**
- **Circa 0,47 punti** (FarmTreat; 0,51 con il benchmark, 0,46 con Bai e Wang) è la **soglia di
  significatività sull'effetto stimato**: |t| ≥ 1,96.
- **0,7 punti** è l'**effetto minimo rilevabile** (2,8 × RMSE con FarmTreat, potenza 80%): riguarda
  l'effetto **vero** e descrive la potenza del test. **Non è una soglia sul risultato.**
- **Se l'effetto stimato è significativo e positivo:** "aumento significativo del livello dei prezzi
  all'impatto".
- **Se l'effetto stimato è significativo e negativo:** "diminuzione significativa del livello dei prezzi
  all'impatto", da discutere come risultato inatteso, considerando prima altre spiegazioni (tetti ai
  prezzi, altri shock croati di gennaio 2023, problemi di misura).
- **Se non è significativo:** "escludiamo effetti dell'ordine di 0,7 punti o più all'impatto, che avremmo
  visto con buona probabilità; effetti più piccoli, come le stime Eurostat (0,04–0,18), restano
  compatibili con i dati". **Mai "l'euro non ha avuto effetto".**

**Ruolo delle altre inferenze su `TOTAL`.** Il test principale sull'impatto è questo. L'inferenza a
blocchi di FarmTreat (blocchi di 36 mesi di residui del pre) resta per il percorso mensile e il
cumulato; Bai e Wang e Bai e Ng (se ρ₂ ≥ 0,71, sezione 2) danno l'effetto medio sui 36 mesi con il suo
intervallo.

La nota su Schengen della sezione 4 vale anche qui: l'effetto di gennaio 2023 include tutto ciò che è
successo alla Croazia in quel mese; l'euro è il candidato principale.

## 6. Bai e Wang nella Fase 3 (deciso il 28 ottobre 2026)

Deciso dal gruppo il 28 ottobre 2026, prima di guardare qualsiasi stima della Fase 3. Specificazione già
fissata: divisioni dei controlli, k = 2, file `destag`, versione std (principale) e nostd (confronto); pre
fino a dicembre 2022, post gennaio 2023 – dicembre 2025 (36 mesi). Si segue Bai e Wang (2026), Sez. 5.1
e Appendice A.2. **Differenza rispetto al paper:** l'effetto medio sui 36 mesi (punto 2) e la versione con
sola costante (punto 4) sono **aggiunte nostre**, già previste dal memorandum (Sez. 9.2 e 9.5); il resto
è la procedura del paper.

Notazione: b(d) = (a(d), λ(d)')' per d = 0 (pre) e 1 (post), c_t = (1, f_t')', Δλ = λ(1) − λ(0),
τ*_t = c_t' [b(1) − b(0)].

1. **Errori HAC.** Newey e West, kernel di Bartlett, numero di lag L = floor(4 · (T/100)^(2/9)), calcolato
   su ogni regressione separatamente: **L = 4 nel pre** (T = 216), **L = 3 nel post** (T = 36), **L = 4
   sull'intero campione** (T = 252, solo per la versione con sola costante). Nessuna correzione per i gradi
   di libertà.

2. **Varianza** (paper, Appendice A.2, eq. A.18–A.21). V_t = V_t^reg + V_t^f.
   - **V_t^reg = c_t' (Σ₀ + Σ₁) c_t**, dove Σ_d è il sandwich HAC (X'X)⁻¹ S_d (X'X)⁻¹ dei coefficienti della
     regressione della Croazia su (1, f_t) nel pre (d = 0) e nel post (d = 1). Le due regressioni usano mesi
     diversi, quindi le varianze si sommano.
   - **V_t^f = Δλ' Var(f_t) Δλ**, con Var(f_t) = (1/n₁) Q_λ⁻¹ S_t Q_λ⁻¹, Q_λ = (1/n₁) Σ_k λ_k λ_k',
     S_t = (1/n₁) Σ_k λ_k λ_k' e_kt², dove k scorre le n₁ = 325 serie di controllo, λ_k sono i caricamenti
     stimati e e_kt i residui idiosincratici della PCA. **Q_λ si calcola dai caricamenti stimati, non dagli
     autovalori.**
   - Intervallo al 95% mese per mese: τ̂*_t ± 1,96 √V_t.
   - **Effetto medio sui 36 mesi (aggiunta nostra):** τ̄* = c̄' [b(1) − b(0)], con c̄ = (1, f̄_post')' e
     f̄_post la media dei fattori nel post. Varianza **c̄' (Σ₀ + Σ₁) c̄ + (1/36²) Σ_t V_t^f** (errori dei
     fattori trattati come indipendenti tra i mesi); il termine dei fattori si riporta anche a parte.
     Intervallo τ̄* ± 1,96 √Var. Due proprietà esatte, verificate nello script: (i) poiché i residui OLS del
     post hanno media zero, τ̄* è uguale alla media nel post di (osservato − a(0) − λ(0)' f_t); (ii)
     c̄' Σ₁ c̄ è la varianza di lungo periodo HAC dei residui del post divisa per 36.

3. **Test di Chow:** solo l'**F classico** per un break a gennaio 2023 nella regressione della Croazia su
   (1, f_t), come nel paper (applicazione alla California). Niente versione di Wald con HAC. Accanto si
   riporta il test t su a(1) − a(0) = 0, con errore standard √(Σ₀,aa + Σ₁,aa).

4. **Versione con sola costante (aggiunta nostra, robustezza per il post corto):** una sola regressione su
   gennaio 2005 – dicembre 2025 di y su (1, f_t, 1{t ≥ gennaio 2023}), con λ comune ai due periodi;
   l'effetto è il coefficiente della dummy, con errore HAC su 252 mesi (L = 4). È distinta dallo
   "spostamento di costante" della Sez. 5.3 del paper.

## 7. Bai e Ng nella Fase 3: versione principale e varianza dell'effetto medio (6 novembre 2026)

**Stato: approvata con il merge della PR #28, prima di qualsiasi stima di Bai e Ng sulla Croazia.** Le scelte delle sezioni 1–6 non cambiano. Presupposto: ρ₂ = 0,998 ≥ 0,71 (`TOTAL`, std;
`docs/fase3_stime/diagnostica_rho.md`), quindi Bai e Ng (k = 2, divisioni) va nel testo. Riferimenti: memorandum
Sez. 9.4, 9.5, 9.9; scaletta 3.3; Bai e Ng (2021), Sez. 3.1, 4.1 e 5.2. Nelle formule: T₀ = 216 mesi pre,
T₁ = 36 mesi post, T = 252. La formula del punto 2 è quella del memorandum (Sez. 9.4), ricontrollata sul
paper (Sez. 5.2) il 6 novembre 2026: è corretta.

### 7.1 Versione principale: tall-wide con ristima

- **Principale: tall-wide con ristima, una sola iterazione** (passo 5 della Sez. 9.4 del memorandum: si
  riempie la cella croata mancante con il tall-wide, si rifà una sola PCA sul pannello completo e si
  ricalcola la parte comune croata). È la versione che il paper raccomanda (Sez. 4.1).
- **Accanto, nella stessa tabella: tall-wide semplice.** Stessi output (effetto medio, intervallo,
  impatto come confronto), senza gerarchia di test: è un controllo, non un secondo test.
- Entrambe sono nella CV (`BaiNg_ristima`, `BaiNg_tw`), quindi la regola "nessun metodo nel testo senza
  la CV" è rispettata. Le tre scelte di implementazione della sezione 1 (Croazia trattata come i
  controlli, gennaio 2017 di `CP111` come cella mancante, costante con residuo pre a media zero) valgono
  per tutte e due.

**La ristima nella CV è mai stata peggiore? Sì, ma di poco.** RMSE sul livello
(`output/fase2_cv/errori_cv.csv`, righe `usata`), ristima − semplice:

| Serie | Versione | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|
| **`TOTAL`** | **std** | −0,001 (−0,3%) | **+0,008 (+0,7%)** | −0,098 (−2,3%) |
| `TOTAL` | nostd | −0,007 (−2,7%) | −0,005 (−0,5%) | **+0,028 (+0,5%)** |
| `CP111` | std | −0,000 (−0,0%) | **+0,020 (+1,7%)** | −0,476 (−8,2%) |
| `CP111` | nostd | −0,000 (−0,0%) | −0,001 (−0,0%) | **+0,004 (+0,1%)** |

- Su tutte le origini la ristima è peggiore in 4 celle su 12, **al massimo dell'1,7%** (0,03 punti);
  dove migliora, il guadagno è più grande (fino a −8,2% per `CP111` std a 36 mesi), ed è il caso in cui
  la rotazione falliva (origini da luglio 2018: `TOTAL` std a 36 mesi da 5,81 a 5,51).
- **Nelle origini fino a giugno 2018** (la rotazione funziona, ρ₂ alto, come nella stima vera) la ristima
  è peggiore quasi ovunque, ma sempre **entro l'1,9%** (al massimo +0,06 punti: `TOTAL` nostd a 36 mesi,
  3,22 contro 3,16; `TOTAL` std a 36 mesi 3,62 contro 3,58). Lì le due versioni sono di fatto uguali.
- Origine per origine (`TOTAL` std, a 36 mesi), l'errore assoluto della ristima è più grande in 39
  origini su 61: guadagna poco spesso, ma molto dove serve.
- Lettura (sezione 1: niente vittorie da differenze piccole): **la ristima non è mai stata peggiore in
  modo rilevante.** La scelta della principale segue il paper, non la CV; la CV dice solo che non la
  contraddice.

### 7.2 Varianza dell'effetto medio sui 36 mesi

**Stima.** θ̂ = (1/T₁) Σ_{t>T₀} θ̂_t, con θ̂_t = y_t − ŷ_t(0) (osservato meno controfattuale, punti
percentuali al mese).

**Formula del paper (Sez. 5.2; memorandum Sez. 9.4).** Normalità asintotica al tasso min(√T₀, √T₁), con

    V_θ ≈ (1/T₀) · F̄' (F'F/T)⁻¹ Φ (F'F/T)⁻¹ F̄  +  (1/T₁) · σ²_ε

- **primo termine: errore sul caricamento croato** (stimato sul pre, quindi con T₀ mesi), proiettato sui
  fattori medi del post F̄ = (1/T₁) Σ_{t>T₀} F_t;
- **secondo termine: rumore croato mediato sui 36 mesi**; σ²_ε è la varianza dell'errore idiosincratico
  croato;
- **Φ** è la varianza di lungo periodo di F_t ε_t nei mesi in cui si stima il caricamento:
  Φ = lim Var( T₀^(−1/2) Σ_{t≤T₀} F_t ε_t ) = lim (1/T₀) Σ_{t≤T₀} Σ_{s≤T₀} E(F_t F_s' ε_t ε_s)
  (la stessa Φ_i della distribuzione dei caricamenti in Bai, 2003). Con errori non correlati nel tempo
  si riduce a E(F_t F_t' ε_t²);
- l'errore di stima dei fattori nel post entra a un ordine più piccolo (si media su N₀ = 325 serie e sui
  36 mesi) e nella formula non c'è.

**Come la calcoliamo** (per ciascuna versione, ristima e semplice, con i suoi fattori, il suo caricamento
e i suoi residui; `TOTAL` std principale, nostd confronto):

1. **Base dei fattori:** quella del controfattuale di ciascuna versione. Tall-wide semplice: fattori del
   blocco tall F̃_t, con caricamento croato ruotato H̃_miss λ̃_wide,HR; ristima: fattori e caricamento della
   PCA sul pannello completo. Scale in punti percentuali (si moltiplica per la sd croata del pre nella
   versione std).
2. **Costante inclusa:** c_t = (1, F_t')' al posto di F_t, c̄ = (1, F̄')', perché la costante del
   controfattuale è stimata anch'essa sul pre (terza scelta di implementazione della sezione 1).
3. **Matrice dei momenti sul pre:** Q = (1/T₀) Σ_{t≤T₀} c_t c_t' (al posto di F'F/T: i fattori PCA sono
   normalizzati su tutti i 252 mesi, ma il caricamento croato si stima sui 216 del pre).
4. **Residui croati del pre:** ε̂_t = y_t − ŷ_t(0), t ≤ T₀ (con la costante della scelta 3 hanno media zero).
5. **Φ̂** = Newey–West di c_t ε̂_t sul pre: Γ̂_j = (1/T₀) Σ_t c_t ε̂_t ε̂_{t−j} c_{t−j}',
   Φ̂ = Γ̂₀ + Σ_{j=1..L} (1 − j/(L+1)) (Γ̂_j + Γ̂_j').
6. **σ²_ε sostituito da Ω̂_ε**, varianza di lungo periodo HAC di ε̂_t sul pre: stessa formula del punto 5
   con lo scalare ε̂_t al posto di c_t ε̂_t.
7. **Lag:** come in Bai e Wang (sezione 6): kernel di Bartlett, L = floor(4·(T/100)^(2/9)) con T = T₀ = 216,
   quindi **L = 4**; nessuna correzione per i gradi di libertà.
8. **V̂ = (1/T₀) c̄' Q⁻¹ Φ̂ Q⁻¹ c̄ + (1/T₁) Ω̂_ε**; intervallo al 95% θ̂ ± 1,96 √V̂; si riportano anche i due
   termini separati.

**Cosa è del paper e cosa è nostro.**

| Elemento | Origine |
|---|---|
| Stimatore θ̂ come media dei 36 θ̂_t, tasso min(√T₀, √T₁), struttura in due termini (caricamento + rumore), Φ, F̄, F'F/T | **paper** (Sez. 5.2) |
| Ristima con una sola iterazione come principale, tall-wide semplice accanto | **paper** (Sez. 4.1) |
| σ²_ε sostituito da una varianza di lungo periodo HAC (Ω̂_ε); Φ stimata con Newey–West | **nostro** (il paper assume errori debolmente dipendenti; memorandum Sez. 9.4) |
| Kernel di Bartlett, L = floor(4·(T/100)^(2/9)) = 4, niente correzione per i gradi di libertà | **nostro**, ripreso da Bai e Wang (sezione 6) |
| Costante inclusa in c_t (terzo coefficiente nel termine del caricamento) | **nostro**, conseguenza della scelta 3 della sezione 1 |
| Q calcolata sui mesi del pre invece di F'F/T su tutto il campione | **nostro** (interpretazione: il caricamento si stima sul pre) |
| Ω̂_ε stimata sui residui del pre (non sul post, dove ε_t non si separa da θ_t senza supporre θ_t costante) | **nostro** (implicitamente si assume la stazionarietà a blocchi del paper, Assunzione D) |
| Il paper stima σ²_e dai residui delle altre unità nello stesso mese (σ² = 1/(N−1) Σ_{i≠j} e_it², assumendo rumore uguale tra unità); noi usiamo i residui della sola Croazia nel pre, con HAC, perché il rumore croato può essere diverso da quello dei controlli e autocorrelato | **nostro** |
| Stessa formula applicata anche al tall-wide semplice | **nostro** (stessa asintotica: la ristima non cambia l'ordine degli errori) |

**Cosa non si fa** (già deciso nelle sezioni 1 e 4–5): niente cumulato a dicembre 2023 o 2025 con Bai e
Ng; niente intervalli mese per mese (valgono solo con rumore normale: sarebbero intervalli di
previsione); per `CP111` niente effetto medio (sezione 4).

## 8. Inferenza a blocchi di FarmTreat (31 ottobre 2026, approvata dal gruppo il 7 novembre 2026)

Dettaglio tecnico della riga del memorandum "inferenza con blocchi di 36 mesi di residui del pre (181
blocchi)" (Sez. 9.3), scritto con lo step 3.2 (Giulia). Non aggiunge scelte nuove: lunghezza dei blocchi e
uso dei residui del pre erano già fissati; il resto segue il paper (Fan, Masini e Medeiros, 2022) e il
p-value empirico delle sezioni 4 e 5. **Approvato dal gruppo il 7 novembre 2026.** Va detto che è stato
scritto insieme alla prima esecuzione dello script e approvato dopo aver visto le stime, non prima come le
sezioni 1–6; le parti che non vengono dal memorandum o dal paper (punti 3–5: quantili per le bande,
formula del p, p solo per il cumulato, effetto medio = cumulato / 36) non sono state cambiate dopo le stime.

1. **Residui:** v_t = osservato − controfattuale di FarmTreat nei 216 mesi del pre (gennaio 2005 –
   dicembre 2022), con lo stesso modello della stima (fattori, OLS e lasso stimati sul pre).
2. **Blocchi:** tutte le finestre di 36 mesi consecutivi del pre, sovrapposte: 216 − 36 + 1 = 181.
3. **Banda al 95%**, mese per mese (h = 1, …, 36): per il percorso mensile, effetto_h meno i quantili
   97,5% e 2,5% del residuo in posizione h nei 181 blocchi; per il cumulato, lo stesso con la somma dei
   primi h residui di ogni blocco.
4. **p-value a due code, solo per il cumulato** (il percorso mensile si legge dalle bande, senza test mese
   per mese): p = (1 + numero di blocchi con |residuo cumulato| ≥ |cumulato|) / 182, come il p-value
   empirico delle sezioni 4 e 5. Il minimo è 1/182 (circa 0,005). **Nel testo** un p al minimo si scrive
   "più grande di qualunque periodo di 36 mesi del pre", non "p = 0,005": i blocchi si sovrappongono e
   i periodi di 36 mesi che non si toccano sono solo 6.
5. **Effetto medio sui 36 mesi** = cumulato a dicembre 2025 / 36, con banda e p-value del cumulato.
6. **Uso:** percorso mensile, cumulato a dicembre 2023 e 2025, effetto medio. **Il test sull'impatto
   resta quello delle sezioni 4 e 5** (errori della CV), non quello a blocchi.

## 9. Placebo nel tempo (Fase 4, step 4.1; deciso il 7 novembre 2026, prima di qualsiasi stima del placebo)

Deciso dal gruppo il 7 novembre 2026 e scritto **prima** di stimare il placebo. Sostituisce i due placebo a
24 mesi del memorandum (gennaio 2018 e gennaio 2021): **un solo placebo, con 36 mesi di post** come il
risultato vero. Gennaio 2020 non si fa.

1. **Data finta:** gennaio 2017. Pre gennaio 2005 – dicembre 2016 (144 mesi), post finto gennaio 2017 –
   dicembre 2019 (36 mesi). **Nessun dato dopo dicembre 2019.**
2. **Dati:** trattati come all'origine di dicembre 2016 della CV (origine 25). La Croazia è a due blocchi,
   con le medie calcolate sui mesi fino a dicembre 2016 (il secondo blocco è 2013–2016) e applicate anche ai
   mesi del post finto. I controlli hanno 12 medie stagionali e standardizzazione su gennaio 2005 – dicembre
   2019, con la PCA sugli stessi 180 mesi. Solo `TOTAL`, versione std.
3. **Metodi e quantità:** gli stessi della Fase 3, con le stesse regole.
   - **Impatto a gennaio 2017:** FarmTreat (k = 14); robustezza con benchmark OLS e Bai e Wang (k = 2).
     t = effetto / RMSE a h = 1 della CV del metodo; p empirico = (1 + #{|e| ≥ |effetto|}) / (n + 1). Gli
     errori della CV a h = 1 sono **senza l'origine di dicembre 2016**, perché il suo errore è proprio il
     placebo: n = 60, denominatore 61.
   - **Cumulato di FarmTreat** a dicembre 2017 (12 mesi) e dicembre 2019 (36 mesi), con banda e p dai blocchi
     di 36 mesi di residui del pre finto (sezione 8): 144 − 36 + 1 = **109 blocchi**,
     p = (1 + #) / 110, minimo circa 0,009.
   - **Effetto medio sui 36 mesi:** Bai e Wang con l'IC HAC della sezione 6; FarmTreat = cumulato / 36, con
     i blocchi.
   - **Bai e Ng:** si applica la regola della sezione 2. ρ₂ tra la PCA tall (controlli 2005–2019) e la wide
     (controlli e Croazia 2005–2016) vale **0,683** (diagnostica della CV, origine 25, `TOTAL` std,
     `output/fase2_cv/diagnostica_bai_ng.csv`), cioè meno di 0,71. Quindi Bai e Ng è **solo descrittivo**:
     effetto medio e gennaio 2017 dalla CV, senza intervallo, e non entra nella lettura.
4. **Lettura**, quantità per quantità. "Nessun effetto trovato" vuol dire:
   - impatto: |t| < 1,96 e p ≥ 0,05;
   - cumulato: p dei blocchi ≥ 0,05;
   - effetto medio: IC al 95% che contiene lo zero.

   Accanto si riportano le stime vere della Fase 3, per confrontare l'ordine di grandezza. Un effetto
   significativo nel placebo si riporta così com'è: vuol dire che il metodo trova "effetti" in un periodo
   senza euro, e va scritto accanto al risultato vero corrispondente. **Non cambia nessuna stima né scelta
   della Fase 3.**
5. **Avvertenza, fissata ora:** gennaio 2017 non è un mese "vuoto" per la Croazia. L'IVA su ristoranti e bar
   sale dal 13% al 25% (è la ragione dell'impulso di `CP111`), e `TOTAL` la contiene con il peso di `CP111`.
   Un impatto positivo a gennaio 2017 va letto con questa avvertenza.

## 10. Placebo nello spazio (Fase 4, step 4.2; deciso il 7 novembre 2026, prima di qualsiasi stima del placebo)

Deciso dal gruppo il 7 novembre 2026 (opzione A) e scritto **prima** di stimare il placebo. È un
**controllo**, non un test principale.

1. **Paesi finti trattati:** i 14 paesi del pool nell'UE da prima del 2004: AT, BE, DE, DK, EL, ES, FI, FR,
   IE, IT, LU, NL, PT, SE. Gli 11 paesi entrati dal 2004 (CY, CZ, EE, HU, LT, LV, MT, PL, RO, SI, SK) non
   fanno da finti trattati, perché la loro serie andrebbe destagionalizzata a blocchi diversi a seconda
   dell'ingresso nell'UE. Restano però nei controlli.
2. **Serie trattata:** `TOTAL` del paese (`benchmark_TOTAL_inflazione_grezza`), destagionalizzata con **un
   solo set** di 12 medie calcolate sui mesi del pre (gennaio 2005 – dicembre 2022) e applicate anche al post.
3. **Controlli (opzione A):** lo stesso pannello della stima vera (gruppi, `destag_std`), **tolte tutte le
   serie del paese finto trattato**. La Croazia non entra mai tra i controlli. La standardizzazione è per
   serie, quindi togliere le colonne non cambia le altre.
4. **Metodo:** FarmTreat, k = 14, versione std, stimato fino a dicembre 2022, con la funzione di
   `18_farmtreat.R`; post gennaio 2023 – dicembre 2025. Solo `TOTAL`.
5. **Statistica letta:** rapporto RMSE post / RMSE pre (Abadie, Diamond e Hainmueller, 2010), con RMSE pre =
   radice della media dei residui al quadrato sui 216 mesi del pre e RMSE post = radice della media degli
   effetti mensili al quadrato sui 36 mesi del post. Per la Croazia è la stima della Fase 3.
6. **Lettura: posizione della Croazia tra i 15 casi** (14 placebo e la Croazia), in ordine decrescente del
   rapporto; p = (1 + numero di placebo con rapporto ≥ quello croato) / 15, con minimo 1/15 ≈ 0,067. **Non
   può scendere sotto 0,05**: si riporta come "posizione k su 15", non come significatività.
7. **Descrittivi, senza lettura:** impatto a gennaio 2023 e cumulato a dicembre 2025 di ogni paese, con una
   figura dei percorsi cumulati.
8. **Limite da dichiarare:** un paese grande (DE, FR, IT) trasmette i suoi shock agli altri paesi, quindi i
   controlli lo seguono meglio e il suo effetto placebo tende a essere più piccolo; per contrasto, la Croazia
   può sembrare più estrema. Non cambia la procedura.

## 11. Placebo nello spazio sull'impatto di `CP111` (7 novembre 2026, prima di stimarlo; usato dal 9 novembre 2026)

**Stato: usato nel paper (decisione del gruppo del 9 novembre 2026), come controllo del risultato su `CP111`,
non come test.** Fino al 9 novembre era "preparato, non usato": il gruppo aveva chiesto di averlo pronto, senza
deciderne l'uso. Va dichiarato, e nel paper è dichiarato (`paper/sezioni/fase4_placebo/fase4_placebo.tex`, Step 2b):
- la **regola** (punti 1–5 sotto) è stata scritta e committata **prima** di stimarlo (commit `2ee1fa9`, prima
  di `ea726b8`);
- la decisione di **farlo** è arrivata **dopo aver visto i risultati di `TOTAL`** (sezioni 9 e 10), anche se il
  memorandum lo prevedeva come facoltativo ("su `CP111` solo se il tempo lo permette");
- la decisione di **usarlo** è arrivata **dopo aver visto il suo risultato** (Croazia 1ª su 15).

Per questo non cambia nessuna stima né la lettura fissata nella sezione 4: il test sull'impatto di `CP111`
resta quello della CV (t = 8,44, p = 1/61). Il placebo dice solo che un salto di quella grandezza, rispetto
all'errore in campione, non compare negli altri 14 paesi.

1. **Paesi, controlli, metodo:** come nella sezione 10. I finti trattati sono i 14 paesi UE da prima del 2004;
   i controlli sono il pannello della stima vera senza le serie del paese, con la Croazia mai tra i controlli;
   il metodo è FarmTreat, k = 14, versione std, stima fino a dicembre 2022.
2. **Serie trattata:** `CP111` del paese (colonna `<paese>_CP111` di `controlli_gruppi_inflazione_grezza`),
   destagionalizzata con un set di 12 medie del pre. Per gli altri paesi non c'è nessun impulso: l'impulso di
   gennaio 2017 riguarda solo l'IVA croata. La Croazia è la stima della Fase 3, con il suo impulso.
3. **Statistica letta: l'impatto normalizzato**, |effetto a gennaio 2023| / RMSE pre, dove RMSE pre è la
   radice della media dei residui al quadrato sul pre. Per la Croazia il pre è senza gennaio 2017 (215 mesi),
   come nel benchmark OLS. Si normalizza perché la volatilità dei prezzi dei ristoranti è molto diversa tra
   paesi. Per `CP111` il risultato è solo l'impatto (sezione 4), quindi non si usa il rapporto tra RMSE post
   e pre.
4. **Lettura:** posizione della Croazia tra i 15 casi, in ordine decrescente della statistica; p = (1 + numero
   di placebo con statistica ≥ quella croata) / 15, con minimo 1/15 ≈ 0,067. Si riporta come "posizione k su
   15".
5. **Descrittivi:** l'impatto grezzo (non normalizzato) di ogni paese.
