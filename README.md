# L'euro in Croazia e i prezzi al consumo: un controfattuale ad alta dimensione

Progetto per il corso **Machine Learning for Economists** (Prof. M. Barigozzi, Università di Bologna).

Autrici: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

Il memorandum completo del progetto è in [`docs/memorandum_progetto.pdf`](docs/memorandum_progetto.pdf).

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

## Struttura del repository

```
.
├── R/                     # script di analisi, numerati in ordine di esecuzione
│   ├── 00_setup.R         # installazione/caricamento pacchetti
│   ├── 01_download_hicp.R # download indici e pesi da Eurostat + conteggi (Fase 1)
│   ├── 02_verifica_dati.R # controlli dei dati rispetto al memorandum (Fase 1)
│   ├── config.R           # parametri condivisi (date, esclusioni, kmax, CV)
│   └── utils.R            # funzioni di supporto (trasformazioni, ecc.)
├── data/
│   ├── raw/               # dati originali, mai modificati a mano
│   └── processed/         # dati puliti e trasformati prodotti dagli script
├── docs/                  # memorandum, note, tabella delle misure di politica croate
├── output/
│   ├── figures/
│   └── tables/
└── paper/                 # paper finale (in inglese)
```

## Come iniziare

Requisiti: R ≥ 4.2.

```r
source("R/00_setup.R")         # installa i pacchetti mancanti
source("R/01_download_hicp.R") # indici, pesi e conteggi in data/raw/
source("R/02_verifica_dati.R") # verifica dei dati, vedi docs/verifica_dati.md
```

Tutti gli script vanno lanciati dalla cartella principale del repository.

## Piano di lavoro

- [ ] **Fase 0** — Approvazione del memorandum e mail al Prof. Barigozzi
- [ ] **Fase 1** — Dati
  - [x] download, verifica inizio serie croate, conteggio di N e T0 ([verifica](docs/verifica_dati.md))
  - [ ] pulizia, trasformazioni, tabella delle misure di politica croate
- [ ] **Fase 2** — Cross-validation rolling e confronto fuori campione dei tre metodi
- [ ] **Fase 3** — Stime principali (Bai e Wang, FarmTreat, effetti cumulati)
- [ ] **Fase 4** — Placebo e robustezza
- [ ] **Fase 5** — Scrittura del paper

## Regole di lavoro

- Nessuna informazione post-trattamento (o post-origine, nella CV) entra in stima:
  medie stagionali, standardizzazione e fattori si calcolano solo sulla finestra di stima.
- I file in `data/raw/` non si modificano: ogni trasformazione passa da uno script.
- Un branch per attività, merge su `main` tramite pull request.
