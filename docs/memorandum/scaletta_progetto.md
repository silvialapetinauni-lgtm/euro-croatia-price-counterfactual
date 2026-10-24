---
title: "Scaletta del progetto, passo per passo"
subtitle: "L'euro in Croazia e i prezzi al consumo · fonte: MEMORANDUM v2.13 (Sezioni 5–15) · aggiornata al 24 ottobre 2026"
lang: it
---

> **Come leggere questo documento.** Ogni step ha quattro voci: *Cosa vuol dire* (in parole
> semplici), *Cosa si fa* (concretamente), *Dove* (file o sezione del memorandum), *Stato*.
> Stato: **FATTO** · **DA FARE** · **RIMANDATO** · **TOLTO**.
>
> **Dove siamo oggi (24 ottobre).** Fase 0 chiusa (v2.12 approvata, post non esteso), Fase 1a e
> Fase 1b fatte (la tabella delle misure croate è rimandata alla Fase 5, la verifica con
> Macroeconometria è stata tolta). **Prossimo passo: la cross-validation (Fase 2)**, affidata a
> Silvia e Giulia.

## Il progetto in 5 righe

- **Domanda principale:** l'euro (1° gennaio 2023) ha fatto salire il livello generale dei prezzi in
  Croazia (indice `TOTAL`)?
- **Domanda secondaria "leggera":** l'effetto è più forte in ristoranti e bar (`CP111`), dove i prezzi
  vengono arrotondati?
- **Idea:** si costruisce una "Croazia senza euro" (il controfattuale) usando i prezzi degli altri 25
  paesi UE. Effetto = Croazia vera − Croazia senza euro.
- **Problema:** le serie di controllo sono tantissime (1.113 gruppi, 325 divisioni) rispetto ai mesi
  (216 prima dell'euro): servono metodi di machine learning (fattori, lasso).
- **Tre metodi + un benchmark:** Bai e Wang (principale), FarmTreat, Bai e Ng, e un OLS semplice di
  confronto.

## Mappa delle fasi

| Fase | Cosa | Stato |
|---|---|---|
| 0 | Approvare il memorandum, comunicare col professore | **FATTO** |
| 1a | Scaricare e verificare i dati | **FATTO** |
| 1b | Preparare i dati + diagnostiche | **FATTO** (1b.6 rimandata alla Fase 5, 1b.7 tolta) |
| 2 | Cross-validation: quale metodo funziona meglio, quanti fattori | **DA FARE** ← prossimo passo |
| 3 | Stime finali dell'effetto dell'euro | DA FARE |
| 4 | Placebo e robustezza | DA FARE |
| 5 | Scrittura del paper | DA FARE |

**Regola d'oro (vale per tutto):** nessuna informazione dopo dicembre 2022 entra nelle stime della
parte croata, e nessuna scelta si fa guardando il periodo dopo l'euro.

# Fase 0 – Decisione e comunicazione

### 0.1 Approvare la v2.12
- **Cosa vuol dire:** tutte e quattro leggete il memorandum v2.12 e dite "ok" alle scelte nuove, prima
  di scrivere altro codice.
- **Cosa si è controllato:** (1) i test principali si fanno su `TOTAL`; (2) il numero di fattori k si
  sceglie guardando solo `TOTAL`; (3) Bai e Ng usa le divisioni con k = 2; (4) cosa fare se i metodi
  danno risultati diversi; (5) cosa va nel testo del paper e cosa in appendice.
- **Dove:** memorandum, note "Cosa cambia" a pagina 1 e Sezione 15.
- **Stato: FATTO.** Approvata dal gruppo; recepito nella v2.13 (tolte le diciture "da approvare").

### 0.2 Mail al Prof. Barigozzi
- **Cosa vuol dire:** informare il professore delle scelte della v2.11.
- **Stato: FATTO** (16 ottobre).

### 0.3 Caricare tre paper nel Project
- **Cosa vuol dire:** mettere nei file del Project (claude.ai) i PDF di Luciani (2014), Fan e Liao
  (2022), Pelger e Xiong (2022), che il memorandum cita. Non servono per il codice: servono a
  difendere le scelte nel paper e all'orale.
  - Luciani (2014): perché con tante serie simili (gruppi) i criteri danno troppi fattori, e quando
    il lasso sui residui di FarmTreat aiuta. <https://doi.org/10.1016/j.ijforecast.2013.05.001>
  - Fan e Liao (2022): il tetto di al massimo 5 fattori per Bai e Wang e Bai e Ng.
    <https://doi.org/10.1080/01621459.2020.1831927>
  - Pelger e Xiong (2022): la "correlazione generalizzata" usata nell'1b.4.
    <https://doi.org/10.1080/07350015.2021.1927744>
- **Stato:** Luciani **FATTO**; Fan e Liao e Pelger e Xiong **DA FARE** quando servono (solo per la
  discussione).

### 0.4 Post esteso fino a settembre 2026?
- **Cosa vuol dire:** allungare il periodo "dopo l'euro" da dicembre 2025 a settembre 2026.
- **Stato: DECISO, NON SI FA.** Il post resta gennaio 2023–dicembre 2025 (36 mesi). Tolto anche
  dalle robustezze (4.3).

# Fase 1a – Download e verifica dei dati

### 1a.1 Scaricare i dati
- **Cosa vuol dire:** prendere da Eurostat gli indici dei prezzi mensili (HICP, base 2025 = 100) di
  tutti i paesi e i pesi delle voci.
- **Dove:** `R/fase1_dati/01_download_hicp.R` → `data/raw/`.
- **Stato: FATTO.**

### 1a.2 Verificare i dati
- **Cosa vuol dire:** controllare che i dati siano quelli che il memorandum si aspetta (mesi, paesi,
  numero di serie).
- **Dove:** `R/fase1_dati/02_verifica_dati.R`; risultato in `docs/fase1_dati/verifica_dati.md`.
- **Stato: FATTO** (27 controlli su 27 superati).

# Fase 1b – Preparazione dei dati e diagnostiche

### 1b.1 Trasformare i dati
- **Cosa vuol dire:** passare dagli indici dei prezzi a dati pronti per i metodi.
- **Cosa si è fatto:** (1) variazioni mensili in punti percentuali; (2) tolta la stagionalità: per la
  Croazia con due blocchi di medie (2005–2012 e 2013–2022, calcolate solo prima dell'euro), per i
  controlli con un solo set su tutto il periodo; (3) controlli standardizzati (media 0, deviazione
  standard 1) e anche in versione non standardizzata; (4) file "grezzi" per la cross-validation;
  (5) calendario.
- **Dove:** `R/fase1_dati/03_trasforma_dati.R` → `data/processed/` (ogni cartella ha un README).
- **Stato: FATTO** (sul `main`).

### 1b.2 Aggiungere il file `benchmark_TOTAL_inflazione_grezza`
- **Cosa vuol dire:** il `TOTAL` dei 25 paesi non destagionalizzato, per i placebo tra paesi (Fase 4),
  dove ogni paese viene trattato "come se fosse la Croazia" e va destagionalizzato come la Croazia.
- **Cosa si è fatto:** aggiunto `data/processed/benchmark/benchmark_TOTAL_inflazione_grezza`
  (252 mesi) e un controllo nello script: destagionalizzato riproduce esattamente
  `benchmark_TOTAL_destag`. 17 controlli su 17 superati.
- **Stato: FATTO** (sul `main`, PR #9).

### 1b.3 Verifica sul rumore delle serie croate
- **Cosa vuol dire:** misurare quanto i fattori europei "spiegano" `TOTAL` e `CP111` prima dell'euro.
  Se spiegano poco, il controfattuale è impreciso.
- **Risultati principali:** i fattori spiegano circa metà dell'inflazione croata prima dell'euro
  (R² 0,53–0,59 nella versione standardizzata); senza standardizzare, con pochi fattori l'R² di
  `TOTAL` è circa 0. Bai e Ng sul campione 2005–2025 conferma k = 2 alle divisioni.
- **Dove:** `R/fase1_dati/02_verifica_dati.R` (va lanciato dopo `03`), `docs/fase1_dati/verifica_dati.md`,
  `output/fase1_dati/`; memorandum Sez. 6.
- **Stato: FATTO** (sul `main`, PR #10).

### 1b.4 Diagnostiche sui fattori (versione standardizzata e non)
- **Cosa vuol dire:** controllare che il modello a fattori sia sensato. Usano solo il pre o solo i
  controlli, quindi non "sbirciano" l'effetto.
- **Risultati principali:** (1) un fattore forte e pervasivo (34–45% delle serie, tutti i 25 paesi);
  alle divisioni il 2° è trasporti/energia (72%) e il 3° abbigliamento (50%); (2) residui correlati a
  blocchi ai gruppi (0,13 stessa divisione e paese contro 0,06 tra paesi), quasi assenti alle
  divisioni: conferma divisioni per Bai e Wang; (3) divisioni, k = 2: caricamenti 2021–2025 stabili
  come nel pre (0,95 contro 0,79), ma i due fattori si scambiano di posto; (4) il rapporto tra 1° e 2°
  autovalore sale nettamente dal 2022: più comunanza nel post, quindi cautela sulla scomposizione
  dell'effetto di Bai e Wang.
- **Dove:** `R/fase1_dati/06_diagnostiche_fattori.R`, `docs/fase1_dati/diagnostiche_fattori.md`,
  `output/fase1_dati/diagnostiche_fattori/`; memorandum Sez. 8.7.
- **Stato: FATTO** (sul `main`, PR #11).

### 1b.5 Fonte sull'ingresso nell'UE e la stagionalità
- **Cosa vuol dire:** un riferimento che giustifichi il "taglio" del 2013 nelle medie stagionali croate
  (ingresso nell'UE, luglio 2013).
- **Cosa si è fatto:** fonte istituzionale: Commissione europea, pagina sull'allargamento (Croazia
  membro dal 1° luglio 2013). Evidenza nei dati: test F un set contro due blocchi, al netto di 3 fattori
  europei, F = 6,07 per `TOTAL` con massimo esattamente nel 2013; per `CP111` nessun cambio della
  stagionalità (F = 1,53), solo dell'inflazione media. Grafico in `output/fase1_dati/figure/`.
- **Stato: FATTO** (sul `main`, PR #10).

### 1b.6 Tabella delle misure croate
- **Cosa vuol dire:** elenco breve dei tetti ai prezzi croati 2022–2023 (alimentari, energia), con
  periodo, voci coinvolte e fonte. Se un prezzo è bloccato per legge non può salire nemmeno se l'euro
  lo spingerebbe: l'effetto stimato potrebbe risultare più piccolo del vero. Non sono dati nuovi:
  nessuno script la usa. È contesto per la sezione sulle minacce all'identificazione (memorandum
  Sez. 13, punto 3).
- **Dove:** `docs/fase1_dati/misure_politica_croate.md`.
- **Stato: RIMANDATO** alla Fase 5, step 5.5.

### 1b.7 Verifica della stagionalità con Macroeconometria
- **Stato: TOLTO** (decisione del gruppo, 24 ottobre).

# Fase 2 – Cross-validation e scelte ← PROSSIMO PASSO

**A cosa serve:** prima di stimare l'effetto vero, si "finge" più volte che l'euro sia arrivato nel
passato (quando non c'era) e si guarda quale metodo prevede meglio la Croazia. Serve anche a
scegliere il numero di fattori. È la priorità n. 3 del memorandum. Dettagli: Sez. 10.

**Chi:** Silvia e Giulia, in sequenza, con un solo passaggio di consegne. Prima di iniziare vanno
concordati insieme il formato del file delle previsioni (una riga per origine × metodo × versione ×
mese previsto, per `TOTAL` e `CP111`) e i valori di k da produrre.

**Da dove partire:** il motore della CV esiste già in
`R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R` (61 origini, due versioni, PCR e
FarmTreat, errore sul livello a h = 1, 12, 36). Va portato in `R/fase2_cv/` (numerazione da `07_`),
leggendo i file `*_inflazione_grezza` e aggiungendo i metodi che mancano.

### 2.1 Costruire lo schema rolling
- **Cosa vuol dire:** 61 "finte adozioni dell'euro". Si stima su gennaio 2005–dicembre 2014 e si
  prevedono i 36 mesi dopo; poi si sposta tutto avanti di un mese, fino all'ultima finestra (stima
  fino a dicembre 2019, previsione 2020–2022).
- **Cosa si fa:** in ogni finestra ricalcolare da zero, dai file grezzi: medie stagionali croate a due
  blocchi, standardizzazione dei controlli, caricamenti, penalità del lasso. Non usare i file destag.
  Nelle prime finestre il secondo blocco stagionale ha solo 2–3 anni: è un limite già dichiarato nel
  memorandum (Sez. 10), non va cambiato.
- **Dove:** nuovo script in `R/fase2_cv/`.
- **Stato: DA FARE.**

### 2.2 Metodi da confrontare
- **Benchmark OLS:** `TOTAL` croato spiegato dal `TOTAL` dei 25 paesi (lo stesso per `CP111`).
- **Bai e Wang (parte "pre"):** fattori dalle divisioni, k = 2, regressione della Croazia sui fattori.
- **PCR e FarmTreat:** fattori dai gruppi, k scelto dalla CV; FarmTreat aggiunge un lasso sui residui.
- **Bai e Ng tall-wide:** divisioni, k = 2, con e senza "ristima".
- **Stato: DA FARE** (nel motore esistente ci sono solo PCR e FarmTreat).

### 2.3 Due versioni
- **Cosa vuol dire:** tutto si fa due volte: con controlli standardizzati (principale) e non
  standardizzati (confronto chiesto dal professore). Conviene un solo script con un'opzione
  `standardizza = TRUE/FALSE`, non due script.
- **Attenzione:** `prcomp` non standardizza da solo; `glmnet` sì (mettere `standardize = FALSE` nella
  versione non standardizzata). **La funzione `lasso_bic` dello script 05 non lo fa: va corretta.**
- **Controlli utili:** l'OLS benchmark deve dare la stessa previsione nelle due versioni; PCR e
  FarmTreat no (se coincidono, l'opzione non funziona).

### 2.4 Misurare gli errori
- **Cosa vuol dire:** per ogni finestra si confronta il livello dei prezzi previsto con quello vero dopo
  1, 12 e 36 mesi (h = 1, 12, 36).
- **Cosa si fa:** RMSE per metodo e orizzonte, e RMSE relativo al benchmark (sotto 1 = il metodo batte
  l'OLS). Una tabella per `TOTAL` e una per `CP111`, nelle due versioni. Salvare anche gli errori
  **finestra per finestra**: le ultime finestre prevedono il 2020–2022, il periodo in cui le
  diagnostiche dell'1b.4 vedono il cambio di regime.

### 2.5 Scegliere il numero di fattori
- **Cosa si fa:** per PCR e FarmTreat si sceglie il k con l'RMSE più basso di `TOTAL` a h = 12 (nella
  v2.8 era 14: controllare che resti 14). Lo stesso k si usa per `CP111`. Nella versione non
  standardizzata k si sceglie **con la stessa regola** (memorandum Sez. 5.6).

### 2.6 Altri risultati della CV
- quali serie seleziona il lasso;
- tabella dell'effetto minimo rilevabile (circa 2,8 × RMSE): l'effetto più piccolo che il metodo
  riesce a "vedere".

### 2.7 Fissare le scelte
- **Cosa si fa:** scrivere tutte le scelte finali con la data in `docs/scelte_cv.md` (partendo dalla
  tabella della Sez. 10.7 del memorandum). Da qui in poi non si cambiano. È la priorità n. 4.
- **Stato: DA FARE.**

# Fase 3 – Stime principali

**A cosa serve:** stimare l'effetto vero dell'euro. Prima su `TOTAL`, poi su `CP111` con gli stessi
script, usando i file destag. Dettagli: Sez. 9.

### 3.1 Bai e Wang (metodo principale; divisioni, k = 2)
1. PCA sui controlli → fattori.
2. Regressione della Croazia sui fattori prima dell'euro (per `CP111` con l'impulso di gennaio 2017).
3. Stessa regressione dopo l'euro.
4. Effetto mese per mese = differenza tra le due regressioni.
5. Intervalli di confidenza (errori HAC).
6. Test t sulla costante e test di Chow a gennaio 2023.
7. Scomposizione dell'effetto: quanto viene dalla costante e quanto dai fattori.
8. Versione con il solo cambio di costante.

### 3.2 FarmTreat (gruppi, k = 14)
1. Fattori dai gruppi e caricamento croato sul pre.
2. Lasso sui residui (penalità scelta col BIC).
3. Effetto mese per mese = Croazia vera − previsione.
4. Inferenza con blocchi di 36 mesi di residui del pre.

È il metodo che mostra il percorso mese per mese (es. il salto di gennaio 2023).

### 3.3 Bai e Ng (divisioni, k = 2)
1. Si mette la Croazia accanto ai controlli e si tratta il periodo dopo l'euro come "dato mancante".
2. PCA su tutti i mesi dei soli controlli; PCA sul solo pre con tutte le serie; rotazione per allinearle.
3. Si riempie il dato mancante = controfattuale; poi una "ristima".
4. Effetto medio con intervallo analitico.

### 3.4 Benchmark OLS
Stessa logica, con i 25 paesi come predittori.

### 3.5 Tre numeri di sintesi (per ogni metodo)
- impatto a gennaio 2023;
- effetto cumulato a dicembre 2023;
- effetto cumulato a dicembre 2025.

### 3.6 Gradino o rampa?
- **Cosa vuol dire:** l'euro ha alzato i prezzi una volta sola (gradino) o ha fatto crescere
  l'inflazione per anni (rampa)?
- **Cosa si fa:** guardare insieme il percorso mensile di FarmTreat, la costante di Bai e Wang e
  l'effetto medio di Bai e Ng (Sez. 9.10).

### 3.7 Confronti tra i metodi
I tre confronti a coppie della Sez. 9.5.

# Fase 4 – Placebo e robustezza

**A cosa serve:** verificare che l'effetto trovato non sia un caso. Dettagli: Sez. 11.

### 4.1 Placebo nel tempo
Si finge che l'euro sia arrivato a gennaio 2018 (post fino a dicembre 2019) e a gennaio 2021 (post
fino a dicembre 2022), con 24 mesi di post. L'effetto deve venire vicino a zero. Il placebo di
gennaio 2021 è importante: controlla il cambio di regime visto nell'1b.4.

### 4.2 Placebo nello spazio
- **Cosa vuol dire:** ognuno dei 25 paesi, a turno, viene trattato come se avesse adottato l'euro a
  gennaio 2023. Se la Croazia ha un effetto molto più grande degli altri, è un buon segno.
- **Cosa si fa:** su `TOTAL`; rapporto RMSE post / RMSE pre; p-value di tipo permutazione (minimo
  1/26, circa 0,04). Il paese "finto trattato" va destagionalizzato come la Croazia (solo sul pre, un
  blocco) e tolto dai controlli. Si parte dal file dello step 1b.2.

### 4.3 Robustezze (solo su `TOTAL`)
- numero di fattori ±1; Bai e Wang con k = 1; FarmTreat con k = 13 e 15;
- gruppi e divisioni scambiati;
- tutto senza standardizzazione;
- stagionalità con un solo set di medie; confine dei blocchi a luglio 2013;
- periodo pre che finisce a giugno 2022 (anticipazione);
- Bai e Wang con il solo cambio di costante;
- `TOTAL` senza i mesi da giugno a settembre;
- Bai e Ng ai gruppi (k = 3) e senza ristima.

(Il post esteso a settembre 2026 non c'è più: deciso di non farlo, step 0.4.)

### 4.4 Limiti da citare nel testo (senza stime)
Livello classi; Norvegia e Svizzera; COVID; tetti ai prezzi; trasformazioni annuale e trimestrale;
fattori semi-forti; caricamenti che cambiano nel tempo; modelli dinamici.

# Fase 5 – Scrittura del paper

### 5.1 Base
Paper in inglese, partendo da `paper_croazia.tex`.

### 5.2 Da aggiungere
Bai e Ng nei metodi; tabella dei tre metodi; sezione sulla standardizzazione; perché si usano gruppi e
divisioni; Ahn e Luciani nella letteratura; sezione sulla persistenza.

### 5.3 Testo o appendice? (Sez. 14)
- **Nel testo:** solo la specificazione principale (`TOTAL`, standardizzato, ogni metodo sul suo
  pannello): tabella della CV, effetto minimo rilevabile, grafico di FarmTreat, tabella dei tre
  numeri, un paragrafo su `CP111`, grafico dei placebo tra paesi.
- **In appendice:** tutto il resto (CV non standardizzata, pannelli scambiati, diagnostiche, placebo
  nel tempo, scomposizione di Bai e Wang, una tabella con tutte le robustezze).

### 5.4 Come scrivere un risultato "non significativo"
- **Giusto:** "con questi dati un effetto come quello stimato da Eurostat non si distingue dal rumore;
  escludiamo effetti più grandi di X punti".
- **Sbagliato:** "l'euro non ha avuto effetto sui prezzi".

### 5.5 Minacce all'identificazione e tabella delle misure croate
- **Cosa vuol dire:** nel paper si discutono gli altri shock croati di gennaio 2023 che potrebbero
  confondersi con l'euro: Schengen, turismo 2023, tetti ai prezzi (memorandum Sez. 13).
- **Cosa si fa:** compilare la tabella delle misure croate 2022–2023 (step 1b.6, rimandato qui) con
  periodo, voci coinvolte e fonte, e scrivere il paragrafo corrispondente.
- **Dove:** `docs/fase1_dati/misure_politica_croate.md`; memorandum Sez. 11.3 e 13.
- **Stato: DA FARE.**

# Priorità e divisione dei compiti

Ordine del memorandum (Sez. 15):

1. Approvare la v2.12 (0.1) — **fatto**.
2. Aggiungere `benchmark_TOTAL_inflazione_grezza` (1b.2) — **fatto**.
3. Rifare la cross-validation (Fase 2) — **prossimo passo**.
4. Fissare le scelte in `docs/scelte_cv.md` (2.7).
5. Solo dopo: stime, placebo, robustezze, scrittura.

Divisione dei compiti:

- **Memi:** Bai e Wang e la difesa del modello statico.
- **Sara:** diagnostiche sui fattori (1b.4, fatte).
- **Silvia e Giulia:** Fase 2, in sequenza, con un solo passaggio di consegne; chi scrive la CV fa
  anche Bai e Ng e il confronto standardizzato/non standardizzato.
- **Il resto:** da decidere insieme.
