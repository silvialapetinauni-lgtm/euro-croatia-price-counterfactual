# L'euro in Croazia e i prezzi al consumo: un controfattuale ad alta dimensione

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).

Autrici: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

Il memorandum del progetto (v2.14, 24 ottobre 2026) è in
[`docs/memorandum/memorandum_progetto.pdf`](docs/memorandum/memorandum_progetto.pdf) (sorgente LaTeX
accanto). La scaletta passo per passo, con lo stato di ogni step, è in
[`docs/memorandum/scaletta_progetto.pdf`](docs/memorandum/scaletta_progetto.pdf) (sorgente HTML accanto).

**Dove siamo (24 ottobre 2026):** Fase 0 e Fase 1 chiuse; Fase 2 in corso: step 2.1–2.3 fatti
(`R/fase2_cv/07_cv_previsioni.R`), restano Bai e Ng e gli step 2.4–2.7.

## Domanda di ricerca

> Did euro adoption in Croatia (January 2023) raise the general level of consumer prices relative to
> a no-euro counterfactual?

1. **Domanda principale:** effetto sul livello dell'HICP totale croato (`TOTAL`). Tutte le scelte
   (CV, numero di fattori, test principali) si fanno su `TOTAL`.
2. **Persistenza:** salto una tantum a gennaio 2023 ("gradino") o inflazione più alta che persiste
   nel 2024–2025 ("rampa").
3. **Domanda secondaria "leggera":** ristoranti e bar (`CP111`), dove l'arrotondamento dei prezzi è
   più probabile. Stessi metodi e stessa CV, nessuna analisi in più.

## Perché è un problema ad alta dimensione

Il controfattuale si stima da un pannello di sottoindici HICP degli altri 25 paesi UE: 1.113 serie
ai gruppi ECOICOP e 325 alle divisioni, contro T0 = 216 mesi pre-trattamento. Con N > T0 OLS sul
pannello completo non esiste e serve una riduzione di dimensione (fattori via PCA, lasso).

## Notazione (unica in tutto il progetto)

| Simbolo | Significato |
|---|---|
| `i = 1, …, n0` | serie croate (unità trattate) |
| `j = 1, …, N` | serie di controllo (= `p` delle slide) |
| `t = 1, …, T` | mesi |
| `T0` | ultimo mese pre-trattamento (dic 2022) (= `n` delle slide) |
| `T1 = T − T0` | mesi post-trattamento |

## Dati

- **Fonte**: Eurostat `prc_hicp_minr` — HICP, ECOICOP ver. 2, indici mensili, base 2025 = 100 (`I25`).
- **Non** mescolare con il vecchio `prc_hicp_midx` (ECOICOP v1, base 2015).
- **Trattate**: Croazia (HR), `TOTAL` e `CP111`.
- **Controlli**: altri 25 paesi UE; gruppi ECOICOP (1.113 serie) per PCR e FarmTreat, divisioni
  (325 serie) per Bai e Wang e Bai e Ng. Esclusi: Croazia, Bulgaria (euro dal 2026, possibili
  anticipazioni), aggregati (EU, EA, EEA). Norvegia e Svizzera: solo un limite citato nel testo.
- **Trasformazioni**: variazioni log mensili; stagionalità croata tolta con due blocchi di medie
  (2005–2012, 2013–2022, calcolate solo sul pre); controlli standardizzati (principale) e non
  standardizzati (confronto chiesto dal professore).

Dettagli su dove mettere i file in [`data/README.md`](data/README.md).

## Campioni

| Periodo | Date | Mesi |
|---|---|---|
| Pre-trattamento (stima) | gen 2005 – dic 2022 | T0 = 216 |
| Post-trattamento | gen 2023 – dic 2025 | T1 = 36 |

Il post non si estende a settembre 2026 (decisione del gruppo, 24 ottobre 2026).

## Metodi

1. **Bai e Wang (2026)** — metodo principale: fattori via PCA dalle divisioni dei controlli, k = 2;
   regressione della serie croata sui fattori prima e dopo l'euro; effetto sistematico
   `τ*_t = [a(1) − a(0)] + [λ(1) − λ(0)]' f_t` con intervalli analitici (errori HAC).
2. **FarmTreat (Fan, Masini e Medeiros, 2022)** — fattori dai gruppi (k = 14 dalla CV) + lasso sulle
   componenti idiosincratiche (penalità con il BIC); percorso dell'effetto mese per mese.
3. **Imputazione fattoriale di Bai e Ng (2021)** — divisioni, k = 2, versione tall-wide con e senza
   ristima; effetto medio con intervallo analitico.
4. **Benchmark a bassa dimensione** — OLS sulla stessa voce negli altri 25 paesi.

Validazione: cross-validation rolling-origin solo sul pre-trattamento (finestra iniziale 120 mesi,
orizzonte 36, 61 origini), errore sul livello dei prezzi a h = 1, 12, 36. Placebo nel tempo e nello
spazio; robustezze come da Sezione 11 del memorandum.

## Dove trovo cosa (guida rapida)

| Mi serve… | Dove |
|---|---|
| il memorandum (riferimento per tutte le scelte) | [`docs/memorandum/memorandum_progetto.pdf`](docs/memorandum/memorandum_progetto.pdf), sorgente [`memorandum_progetto.tex`](docs/memorandum/memorandum_progetto.tex) |
| a che punto siamo, step per step | [`docs/memorandum/scaletta_progetto.pdf`](docs/memorandum/scaletta_progetto.pdf) |
| cambiare un parametro (paesi, date, `kmax`, CV) | [`R/config.R`](R/config.R) |
| riscaricare i dati da Eurostat | [`R/fase1_dati/01_download_hicp.R`](R/fase1_dati/01_download_hicp.R) → `data/raw/` |
| sapere se i dati vanno bene (e quanto i fattori spiegano la Croazia) | [`docs/fase1_dati/verifica_dati.md`](docs/fase1_dati/verifica_dati.md) |
| diagnostiche sui fattori (forza, residui, stabilità, cambio di regime) | [`docs/fase1_dati/diagnostiche_fattori.md`](docs/fase1_dati/diagnostiche_fattori.md) |
| **i dati pronti per l'analisi** (variazioni, destagionalizzati, standardizzati) | [`data/processed/`](data/processed/) — elenco file in [`data/processed/README.md`](data/processed/README.md) |
| rigenerare i dati pronti | [`R/fase1_dati/03_trasforma_dati.R`](R/fase1_dati/03_trasforma_dati.R) |
| perché due blocchi croati, gennaio 2017, standardizzazione, gruppi vs divisioni | [`docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md`](docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md) e [`R/fase1_scelte_trasformazioni/`](R/fase1_scelte_trasformazioni/) |
| cosa c'è in ogni file di dati e in quale fase si usa | [`data/README.md`](data/README.md), [`data/raw/README.md`](data/raw/README.md), [`data/processed/README.md`](data/processed/README.md) e i README delle sottocartelle |
| tabelle e grafici prodotti | [`output/`](output/), una sottocartella per fase |
| tabella delle misure di politica croate (si compila nella Fase 5) | [`docs/fase1_dati/misure_politica_croate.md`](docs/fase1_dati/misure_politica_croate.md) |
| cosa è stato fatto nelle sessioni | [`docs/sessioni/`](docs/sessioni/) |
| il paper | [`paper/`](paper/) |

Nella CV (Fase 2) si parte dai file `*_inflazione_grezza` (in `data/processed/croazia/`,
`controlli_*/` e `benchmark/`) e si ricalcolano medie stagionali e standardizzazione in ogni
finestra; nelle stime (Fase 3) si usano i file `*_destag_*`, `hr_destag_2blocchi` e
`benchmark_*_destag`.

## Struttura del repository

La stessa divisione per fase si ripete in `R/`, `docs/` e `output/`: script, note e risultati
di una fase hanno lo stesso nome di cartella. Ogni cartella di script ha un `README.md` con
cosa fa ciascun file.

```
.
├── R/
│   ├── 00_setup.R                     # installa e carica i pacchetti
│   ├── config.R                       # parametri condivisi (date, paesi, kmax, CV)
│   ├── utils.R                        # funzioni di supporto
│   ├── fase1_dati/                    # FASE 1: dati
│   │   ├── 01_download_hicp.R         #   download Eurostat + conteggi N, n0, T0
│   │   ├── 02_verifica_dati.R         #   controlli dei dati + rumore serie croate (dopo 03)
│   │   ├── 03_trasforma_dati.R        #   trasformazioni -> data/processed/
│   │   └── 06_diagnostiche_fattori.R  #   diagnostiche sui fattori dei controlli (Sez. 8.7)
│   ├── fase1_scelte_trasformazioni/   # FASE 1: verifiche che hanno deciso le trasformazioni
│   │   ├── 04_confronto_livelli.R     #   gruppi vs divisioni ECOICOP
│   │   └── 05_cv_dummy_standardizzazione.R  # dummy croate e standardizzazione (CV, base per la Fase 2)
│   ├── fase2_cv/                      # FASE 2: cross-validation rolling (in corso)
│   │   └── 07_cv_previsioni.R         #   previsioni CV: benchmark, Bai e Wang pre, PCR, FarmTreat (2.1-2.3)
│   ├── fase3_stime/                   # FASE 3: Bai e Wang, FarmTreat, Bai e Ng, benchmark (da fare)
│   └── fase4_robustezza/              # FASE 4: placebo e robustezza (da fare)
├── python/
│   └── fase1_scelte_trasformazioni/   # Canova-Hansen, shock, grafici standardizzazione
├── data/
│   ├── raw/                           # dati Eurostat originali: non si toccano
│   └── processed/                     # dati trasformati, pronti per CV e stime
│       ├── croazia/                   #   HR_TOTAL, HR_CP111 (grezze, destag. a 2 blocchi, medie)
│       ├── controlli_gruppi/          #   1.113 serie: grezze, destag nostd, destag std
│       ├── controlli_divisioni/       #   325 serie: idem
│       ├── benchmark/                 #   TOTAL e CP111 dei 25 paesi (TOTAL anche grezzo)
│       └── supporto/                  #   calendario, deviazioni standard, elenchi serie
├── docs/
│   ├── memorandum/                    # memorandum (PDF + LaTeX) e scaletta del progetto
│   ├── fase1_dati/                    # verifica dati, diagnostiche sui fattori, misure croate
│   ├── fase1_scelte_trasformazioni/   # sintesi delle decisioni su stagionalità e standardizzazione
│   ├── fase2_cv/                      # controlli delle previsioni della CV
│   └── sessioni/                      # resoconti delle sessioni di lavoro
├── output/
│   ├── fase1_dati/                    # verifica dati, rumore, numero di fattori, diagnostiche
│   ├── fase1_scelte_trasformazioni/
│   │   └── stagionalita_standardizzazione/  # tabelle CV, Canova-Hansen; figure/ con i grafici
│   └── fase2_cv/                      # previsioni della CV (previsioni_cv, lasso_selezione_cv)
└── paper/                             # paper finale (in inglese)
```

Convenzioni: tutti gli script si lanciano dalla cartella principale del repository; gli script
sono numerati in ordine di esecuzione su tutto il progetto (il prossimo è `08_`); ogni script
nuovo va nella cartella della sua fase e salva in `output/<fase>/`.

## Come iniziare

Requisiti: R ≥ 4.2 (Python 3 solo per le verifiche in `python/`).

```r
source("R/00_setup.R")                    # installa i pacchetti mancanti
source("R/fase1_dati/01_download_hicp.R") # indici, pesi e conteggi in data/raw/ (salta se già presenti)
source("R/fase1_dati/03_trasforma_dati.R")# dati pronti in data/processed/ (circa 20 secondi)
source("R/fase1_dati/02_verifica_dati.R") # verifica dei dati e rumore delle serie croate (usa data/processed/)
source("R/fase1_dati/06_diagnostiche_fattori.R") # diagnostiche sui fattori (circa 1 minuto)
source("R/fase2_cv/07_cv_previsioni.R")     # previsioni della CV rolling, 61 origini (circa 3 minuti)
```

## Piano di lavoro

| Fase | Cosa | Script | Stato |
|---|---|---|---|
| 0 | Approvazione del memorandum v2.12, mail al Prof. Barigozzi, decisione sul post esteso | — | fatto |
| 1 | Download, verifica dati, conteggi N e T0 | `R/fase1_dati/01`–`02` | fatto |
| 1 | Scelte su livello, stagionalità, dummy, standardizzazione | `R/fase1_scelte_trasformazioni/` | fatto |
| 1 | Trasformazioni e benchmark grezzo per i placebo | `R/fase1_dati/03` | fatto |
| 1 | Rumore delle serie croate, fonte e test sul 2013 | `R/fase1_dati/02` | fatto |
| 1 | Diagnostiche sui fattori | `R/fase1_dati/06` | fatto |
| 2 | Cross-validation rolling e confronto fuori campione dei metodi (Silvia e Giulia) | `R/fase2_cv/` | **in corso**: 2.1–2.3 fatti (`07`), poi Bai e Ng e 2.4–2.7 |
| 3 | Stime principali (Bai e Wang, FarmTreat, Bai e Ng, benchmark) | `R/fase3_stime/` | da fare |
| 4 | Placebo e robustezza | `R/fase4_robustezza/` | da fare |
| 5 | Scrittura del paper (con la tabella delle misure croate) | `paper/` | da fare |

## Regole di lavoro

- Nessuna informazione post-trattamento (o post-origine, nella CV) entra in stima:
  medie stagionali, standardizzazione e fattori si calcolano solo sulla finestra di stima.
- I file in `data/raw/` non si modificano: ogni trasformazione passa da uno script.
- Un branch per attività, merge su `main` tramite pull request.
- Ogni modifica al piano va riportata nel memorandum e nella scaletta (`docs/memorandum/`).
