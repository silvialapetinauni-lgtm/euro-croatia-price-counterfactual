# L'euro in Croazia e i prezzi al consumo: un controfattuale ad alta dimensione

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).

Autrici: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

Il memorandum completo del progetto è in [`docs/memorandum/memorandum_progetto.pdf`](docs/memorandum/memorandum_progetto.pdf).

## Domanda di ricerca

> Did euro adoption in Croatia (January 2023) raise consumer prices relative to a no-euro
> counterfactual, and which consumption categories drove the effect?

Sotto-domande:

1. **Effetto aggregato** sul livello dell'HICP totale croato (CP00).
2. **Eterogeneità** tra voci di spesa (servizi a prezzo basso e arrotondabile vs beni e prezzi regolati).
3. **Persistenza**: salto una tantum nel 2023 o inflazione più alta che persiste nel 2024–2025.

## Perché è un problema ad alta dimensione

Il controfattuale si stima da un pannello di sottoindici HICP degli altri paesi UE.
Con circa 40 gruppi ECOICOP per 25 paesi si ottengono N ≈ 1.000 serie di controllo
contro T0 ≈ 216 mesi pre-trattamento: N ≫ T0, quindi OLS sul pannello completo non esiste
e serve una riduzione di dimensione (fattori via PCA, lasso).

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
- **Pesi**: Eurostat `prc_hicp_iw` (per mille, annuali, ECOICOP v2).
- **Trattate**: Croazia (HR), CP00 + tutte le voci allo stesso livello ECOICOP dei controlli.
- **Controlli**: altri paesi UE allo stesso livello ECOICOP. Esclusi: Croazia, Bulgaria
  (euro dal 2026, possibili anticipazioni), aggregati (EU, EA, EEA).
  Robustezza: aggiunta di NO, IS, CH.

Dettagli su dove mettere i file in [`data/README.md`](data/README.md).

## Campioni

| Periodo | Date | Mesi |
|---|---|---|
| Pre-trattamento (stima) | gen 2005 – dic 2022 | T0 ≈ 216 |
| Post-trattamento | gen 2023 – dic 2025 | T1 = 36 |

## Metodi

1. **Bai e Wang (2026)** — metodo principale: fattori via PCA dai soli controlli, numero di fattori
   con Bai e Ng (2002, `kmax = 15`), caricamenti pre/post per ogni serie croata, effetto
   `τ̂_it = [λ̂_i(1) − λ̂_i(0)]' f̂_t`, intervalli di confidenza al 95%.
2. **FarmTreat (Fan, Masini e Medeiros, 2022)** — confronto: fattori + lasso sulle componenti
   idiosincratiche, `λ` scelto con cross-validation rolling.
3. **Benchmark a bassa dimensione** — OLS sulla stessa voce negli altri paesi (≈ 25 predittori).

Validazione: cross-validation rolling-origin solo sul pre-trattamento (finestra iniziale 120 mesi,
orizzonte 36, 61 origini). Placebo nel tempo e nello spazio, robustezze come da Sezione 8 del memorandum.

## Dove trovo cosa (guida rapida)

| Mi serve… | Dove |
|---|---|
| il memorandum (riferimento per tutte le scelte) | [`docs/memorandum/memorandum_progetto.pdf`](docs/memorandum/memorandum_progetto.pdf) |
| cambiare un parametro (paesi, date, `kmax`, CV) | [`R/config.R`](R/config.R) |
| riscaricare i dati da Eurostat | [`R/fase1_dati/01_download_hicp.R`](R/fase1_dati/01_download_hicp.R) → `data/raw/` |
| sapere se i dati vanno bene | [`docs/fase1_dati/verifica_dati.md`](docs/fase1_dati/verifica_dati.md) |
| diagnostiche sui fattori (forza, residui, stabilità, cambio di regime) | [`docs/fase1_dati/diagnostiche_fattori.md`](docs/fase1_dati/diagnostiche_fattori.md) |
| **i dati pronti per l'analisi** (variazioni, destagionalizzati, standardizzati) | [`data/processed/`](data/processed/) — elenco file in [`data/processed/README.md`](data/processed/README.md) |
| rigenerare i dati pronti | [`R/fase1_dati/03_trasforma_dati.R`](R/fase1_dati/03_trasforma_dati.R) |
| perché due blocchi croati, gennaio 2017, standardizzazione, gruppi vs divisioni | [`docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md`](docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md) e [`R/fase1_scelte_trasformazioni/`](R/fase1_scelte_trasformazioni/) |
| cosa c'è in ogni file di dati e in quale fase si usa | [`data/README.md`](data/README.md), [`data/raw/README.md`](data/raw/README.md), [`data/processed/README.md`](data/processed/README.md) e i README delle sottocartelle |
| tabelle e grafici prodotti | [`output/`](output/), una sottocartella per fase |
| tabella delle misure di politica croate | [`docs/fase1_dati/misure_politica_croate.md`](docs/fase1_dati/misure_politica_croate.md) |
| cosa è stato fatto nelle sessioni | [`docs/sessioni/`](docs/sessioni/) |
| il paper | [`paper/`](paper/) |

Nella CV (Fase 2) si parte dai file `*_inflazione_grezza` (in `data/processed/croazia/` e `controlli_*/`) e si ricalcolano
medie stagionali e standardizzazione in ogni finestra; nelle stime (Fase 3) si usano i file
`*_destag_*`, `hr_destag_2blocchi` e `benchmark_*_destag`.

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
│   │   ├── 03_trasforma_dati.R        #   trasformazioni v2.11 -> data/processed/
│   │   └── 06_diagnostiche_fattori.R  #   diagnostiche sui fattori dei controlli (Sez. 8.7)
│   ├── fase1_scelte_trasformazioni/   # FASE 1: verifiche che hanno deciso le trasformazioni
│   │   ├── 04_confronto_livelli.R     #   gruppi vs divisioni ECOICOP
│   │   └── 05_cv_dummy_standardizzazione.R  # dummy croate e standardizzazione (CV)
│   ├── fase2_cv/                      # FASE 2: cross-validation rolling (da fare)
│   ├── fase3_stime/                   # FASE 3: Bai e Wang, FarmTreat, benchmark (da fare)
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
│   ├── memorandum/                    # memorandum del progetto
│   ├── fase1_dati/                    # report verifica dati, misure di politica croate
│   ├── fase1_scelte_trasformazioni/   # sintesi delle decisioni su stagionalità e standardizzazione
│   └── sessioni/                      # resoconti delle sessioni di lavoro
├── output/
│   ├── fase1_dati/                    # verifica_dati.csv
│   └── fase1_scelte_trasformazioni/
│       ├── livelli/                   # confronto gruppi vs divisioni
│       └── stagionalita_standardizzazione/  # tabelle CV, Canova-Hansen; figure/ con i grafici
└── paper/                             # paper finale (in inglese)
```

Convenzioni: tutti gli script si lanciano dalla cartella principale del repository; gli script
sono numerati in ordine di esecuzione su tutto il progetto (il prossimo è `07_`); ogni script
nuovo va nella cartella della sua fase e salva in `output/<fase>/`.

## Come iniziare

Requisiti: R ≥ 4.2 (Python 3 solo per le verifiche in `python/`).

```r
source("R/00_setup.R")                    # installa i pacchetti mancanti
source("R/fase1_dati/01_download_hicp.R") # indici, pesi e conteggi in data/raw/ (salta se già presenti)
source("R/fase1_dati/03_trasforma_dati.R")# dati pronti in data/processed/ (circa 20 secondi)
source("R/fase1_dati/02_verifica_dati.R") # verifica dei dati e rumore delle serie croate (usa data/processed/)
source("R/fase1_dati/06_diagnostiche_fattori.R") # diagnostiche sui fattori (circa 1 minuto)
```

## Piano di lavoro

| Fase | Cosa | Script | Stato |
|---|---|---|---|
| 0 | Approvazione del memorandum, mail al Prof. Barigozzi | — | da fare |
| 1 | Download, verifica dati, conteggi N e T0 | `R/fase1_dati/01`–`02` | fatto |
| 1 | Scelte su livello, stagionalità, dummy, standardizzazione | `R/fase1_scelte_trasformazioni/` | fatto |
| 1 | Trasformazioni (MEMORANDUM v2.11) | `R/fase1_dati/03` | fatto |
| 1 | Tabella delle misure di politica croate | `docs/fase1_dati/misure_politica_croate.md` | da fare |
| 2 | Cross-validation rolling e confronto fuori campione dei tre metodi | `R/fase2_cv/` | da fare |
| 3 | Stime principali (Bai e Wang, FarmTreat, effetti cumulati) | `R/fase3_stime/` | da fare |
| 4 | Placebo e robustezza | `R/fase4_robustezza/` | da fare |
| 5 | Scrittura del paper | `paper/` | da fare |

## Regole di lavoro

- Nessuna informazione post-trattamento (o post-origine, nella CV) entra in stima:
  medie stagionali, standardizzazione e fattori si calcolano solo sulla finestra di stima.
- I file in `data/raw/` non si modificano: ogni trasformazione passa da uno script.
- Un branch per attività, merge su `main` tramite pull request.
