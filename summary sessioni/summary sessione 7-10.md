# Summary sessione 7/10/2026

Progetto: *L'euro in Croazia e i prezzi al consumo: un controfattuale ad alta dimensione*
(Machine Learning for Economists, Prof. Barigozzi).

## 1. Cosa abbiamo fatto

### Setup del repository (PR #1, unita)
- Letto il memorandum del progetto e creata la struttura del repository: `R/`, `data/raw/`,
  `data/processed/`, `docs/`, `output/`, `paper/`.
- `README.md` con domanda di ricerca, notazione unica (i, j, t, n0, N, T0, T1), dati, campioni,
  metodi (Bai e Wang, FarmTreat, benchmark a bassa dimensione), cross-validation rolling,
  piano di lavoro (Fasi 0–5) e regole di lavoro.
- Memorandum salvato in `docs/memorandum_progetto.pdf`; modello vuoto per la tabella delle
  misure di politica croate in `docs/misure_politica_croate.md`.
- Parametri condivisi in `R/config.R` (paesi, date, `kmax = 15`, finestre della CV, date dei placebo)
  e funzioni di supporto in `R/utils.R`.

### Dati e script di download (PR #2, unita)
- Revisionato lo script `R/01_download_hicp.R` (pacchetto `hicp`, dataset Eurostat
  `prc_hicp_minr` e `prc_hicp_iw`). Opzioni del pacchetto verificate sul codice sorgente.
  Correzioni rispetto alla prima versione:
  - se il download di un paese fallisce, il file non viene salvato (prima un download
    incompleto veniva poi ricaricato senza accorgersene);
  - i codici a 8 cifre (sottoclassi nazionali) erano senza livello e producevano una riga
    vuota in `conteggi.csv`: ora sono classificati;
  - controllo delle righe duplicate, cache anche per i pesi, colonna rinominata
    `N_controlli_con_extra` (la Svizzera non è nello EEA).
- Caricati in `data/raw/` i dati scaricati: indici mensili (1996-01 – 2025-12, unità I25,
  UE27 + NO, IS, CH), pesi delle voci (2005–2025) e `conteggi.csv`.

### Verifica dei dati (PR #2, unita)
- Nuovo script `R/02_verifica_dati.R` e report `docs/verifica_dati.md`:
  **27 controlli su 27 superati, i dati sono adatti all'analisi del memorandum.**

| Controllo | Risultato |
|---|---|
| T0 / T1 | 216 / 36 mesi |
| Inizio serie croate | dicembre 1997 (l'inizio nel 2005 regge) |
| N controlli, livello gruppi | 1.113 (N/T0 = 5,2, disegno B del memorandum) |
| n0 gruppi croati | 46 su 50 (mancano CP013, CP022, CP103 con peso zero; CP082 parte nel 2011) |
| N controlli, livello classi | 2.711 (N/T0 = 12,6) |
| Donor pool | tutti i 25 paesi UE, da 41 a 48 gruppi completi |
| Benchmark a bassa dimensione | da 14 a 25 controlli per voce croata |
| Voci per l'eterogeneità | CP111, CP131, CP011, CP045 complete |
| Pesi croati | i 46 gruppi coprono il 100% della spesa 2023 |
| Origini della CV rolling | 61 |
| Numero di fattori (Bai e Ng, IC_p2) | 3 |

### Punti emersi da correggere nel memorandum
1. **Islanda**: nessun gruppo completo (HICP dal 2015). Il donor pool esteso è di fatto "+ Norvegia e Svizzera".
2. **Classi**: circa 108 per paese, non ≈ 90. Aggiornare la Tabella 1.
3. **Sottoclassi**: inutilizzabili, le serie croate partono a dicembre 2014.
4. **Placebo**: gennaio 2018 con 36 mesi di post arriva a dicembre 2020 e include il COVID
   (usare 24 mesi, fino a dicembre 2019); gennaio 2021 con dati solo pre-2023 ha 24 mesi di post, non 36.
5. **Pulizia**: valori ≤ 0 solo in Bulgaria (esclusa) e in 2 classi estoni; alcuni salti mensili
   molto grandi da controllare (es. DE CP082 dicembre 2014, HU CP063 aprile 2008).

## 2. Verifica aggiuntiva: quanto i fattori spiegano le serie croate

Questa verifica non era richiesta: l'ho fatta per capire meglio il dato sulla varianza spiegata.
Non è ancora nello script di verifica né in `docs/verifica_dati.md`.

### Cosa ho calcolato
- PCA sui gruppi di controllo nel periodo pre-trattamento (febbraio 2005 – dicembre 2022), con
  due trasformazioni: variazioni log mensili (senza medie stagionali) e variazioni log annuali.
  Serie standardizzate; prese le serie complete nel solo pre-trattamento (1.116 mensili, 1.115 annuali).
- Regressione di ogni serie croata sui primi 3 fattori (il numero scelto da Bai e Ng) e calcolo dell'R².
  È il primo passo di Bai e Wang: quanto bene i fattori ricostruiscono la Croazia prima dell'euro.

### Risultati

| | Variazioni mensili | Variazioni annuali |
|---|---|---|
| Varianza del pannello spiegata da 1 / 3 / 5 fattori | 7,3% / 13,1% / 17,6% | 25,3% / 45,0% / 55,4% |
| R² dell'HICP totale croato | 0,40 | 0,87 |
| R² dei gruppi croati (mediana; quartili) | 0,11 (0,06 – 0,16) | 0,45 (0,24 – 0,67) |
| Ristoranti e bar (CP111) | 0,45 | 0,76 |
| Cura della persona (CP131) | 0,32 | 0,84 |
| Alimentari (CP011) | 0,26 | 0,73 |
| Energia (CP045) | 0,12 | 0,53 |

### Come interpretarli
- Le variazioni mensili dei sottoindici sono molto rumorose (saldi, voli, tariffe regolate):
  oltre l'80% della loro varianza è idiosincratica. Sulle variazioni annuali il rumore si compensa
  ed emerge l'andamento comune dell'inflazione europea.
- La PCA resta valida: la teoria (Notes ML 201–300, slide 116) richiede che i fattori incidano su
  molte serie, non che spieghino gran parte della varianza. Con più di 1.000 serie il primo fattore
  pesa quanto circa 80 serie.
- Cautela sulle variazioni annuali: due osservazioni consecutive condividono 11 mesi su 12, quindi
  sono molto autocorrelate e l'R² è in parte gonfiato. Servono errori standard HAC.

### Come potrebbe influire sul progetto
1. **Precisione**: con le variazioni mensili il controfattuale delle singole voci croate è in gran
   parte rumore (R² mediano 0,11). Gli intervalli di confidenza per voce saranno larghi ed è
   probabile che molti effetti risultino non significativi anche se esistono. Questo pesa sulla
   sotto-domanda sull'eterogeneità.
2. **Aggregato e voci chiave**: vanno meglio. L'HICP totale (R² 0,40) e ristoranti e bar (0,45),
   la voce dove ci aspettiamo l'arrotondamento, sono le stime più informative.
3. **Scelta della trasformazione**: le variazioni annuali, previste solo come robustezza, potrebbero
   diventare un'analisi affiancata alla principale. La scelta si può fare con la cross-validation
   rolling, confrontando l'RMSE fuori campione delle due trasformazioni.
4. **Risultati da riportare**: puntare sull'effetto cumulato sul livello dei prezzi e sugli
   aggregati (totale, gruppi di voci), dove il rumore mensile pesa meno.
5. **FarmTreat**: diventa più importante come confronto, perché recupera informazione proprio
   dalla componente idiosincratica, che qui è la parte maggiore.
6. **Paper e orale**: riportare sia la varianza spiegata del pannello sia l'R² pre-trattamento delle
   serie croate. Risponde alla domanda prevedibile: "i vostri fattori spiegano davvero la Croazia?"

## 3. Prossimi passi
- Decidere insieme i punti da correggere nel memorandum (sezione 1) e quale trasformazione usare.
- Eventualmente aggiungere la verifica della sezione 2 a `R/02_verifica_dati.R` e a `docs/verifica_dati.md`.
- Fase 1, seconda parte: pulizia, trasformazioni (variazioni log, medie stagionali calcolate solo sul
  pre-trattamento), pannello dei gruppi in `data/processed/`, tabella delle misure di politica croate.
- Fase 2: cross-validation rolling e confronto fuori campione dei metodi.
