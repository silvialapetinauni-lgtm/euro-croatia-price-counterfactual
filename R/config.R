# Parametri condivisi del progetto (vedi docs/memorandum/memorandum_progetto.pdf).
# Ogni script fa source("R/config.R") invece di ridefinire questi valori.

# --- Percorsi ---------------------------------------------------------------
path_raw       <- "data/raw"
path_processed <- "data/processed"
path_output    <- "output"         # risultati: una sottocartella per fase

# --- Dati -------------------------------------------------------------------
dataset_hicp <- "prc_hicp_minr"  # ECOICOP v2, NON mescolare con prc_hicp_midx
unit_hicp    <- "I25"            # indice, 2025 = 100

treated_country <- "HR"

# Paesi UE nel donor pool (esclusi HR, trattata, e BG, euro dal 2026)
donor_countries <- c(
  "AT", "BE", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HU",
  "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"
)
# Robustezza: paesi non UE che pubblicano l'HICP
donor_countries_extra <- c("NO", "IS", "CH")

# Aggregati da escludere (duplicano informazione). Solo documentazione: il download
# (01) prende i singoli paesi, quindi la variabile non e' usata da nessuno script.
excluded_aggregates <- c("EU", "EU27_2020", "EA", "EA19", "EA20", "EEA")

# --- Campioni ---------------------------------------------------------------
sample_start    <- as.Date("2005-01-01")  # verificato nella Fase 1 (02_verifica_dati.R)
treatment_date  <- as.Date("2023-01-01")
last_pre        <- as.Date("2022-12-01")  # T0
sample_end      <- as.Date("2025-12-01")  # fine post, ingresso BG nell'euro
last_pre_anticipation <- as.Date("2022-06-01")  # robustezza anticipazione: non fatta
                                                # (Fase 4 ridotta, 7/11/2026), non usata

# --- Metodi -----------------------------------------------------------------
bai_ng_kmax <- 15

# Cross-validation rolling-origin (solo pre-trattamento)
cv_initial_window <- 120  # mesi
cv_horizon        <- 36   # mesi, = T1
cv_k_max          <- 40   # PCR e FarmTreat ai gruppi: k = 1..cv_k_max (k si sceglie con la CV).
                          # Era 20; portato a 40 nello step 2.5 perche' nella versione nostd il
                          # minimo era sul bordo. 40 = 120 / 3: nella finestra di stima piu' corta
                          # (120 mesi) restano circa 3 mesi per parametro della regressione croata.
k_bai_wang        <- 2    # Bai e Wang e Bai e Ng alle divisioni: k fisso (Bai e Ng, IC_p2)

# Placebo nel tempo: date del memorandum fino alla v2.16, usate solo nel controllo
# di disponibilita' dei mesi di 02_verifica_dati.R. Il placebo fatto e' uno solo,
# gennaio 2017 con 36 mesi di post (docs/scelte_cv.md, sezione 9; 21_placebo_tempo.R).
placebo_dates <- as.Date(c("2018-01-01", "2021-01-01"))
