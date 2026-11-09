# =========================================================================
# 00_setup.R
# L'euro in Croazia e i prezzi al consumo (Machine Learning for Economists)
#
# Letto all'inizio di ogni file di fase (source("00_setup.R")):
#   1. installa i pacchetti R che mancano;
#   2. definisce i parametri comuni a tutta l'analisi (date, paesi, k, CV);
#   3. definisce le funzioni di supporto;
#   4. crea le cartelle data/ e output/.
# Non va lanciato da solo.
# =========================================================================

# --- 1. Pacchetti -----------------------------------------------------------
# data.table: dati e tabelle; glmnet: lasso (FarmTreat); R.utils: lettura dei
# .csv.gz; hicp: download dei dati Eurostat (usato solo nel passo 01).
pacchetti <- c("data.table", "glmnet", "R.utils", "hicp")
mancanti <- pacchetti[!vapply(pacchetti, requireNamespace, logical(1), quietly = TRUE)]
if (length(mancanti) > 0) install.packages(mancanti, repos = "https://cloud.r-project.org")
suppressPackageStartupMessages({
  library(data.table)
  library(glmnet)
})

# --- 2. Parametri comuni ------------------------------------------------------
# Percorsi (relativi alla cartella principale della consegna)
path_raw       <- "data/raw"
path_processed <- "data/processed"
path_output    <- "output"         # risultati: una sottocartella per fase

# Dati: Eurostat prc_hicp_minr (HICP, ECOICOP v2), indice 2025 = 100
dataset_hicp <- "prc_hicp_minr"
unit_hicp    <- "I25"
treated_country <- "HR"

# Paesi di controllo: UE senza Croazia (trattata) e Bulgaria (euro dal 2026)
donor_countries <- c(
  "AT", "BE", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HU",
  "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"
)
donor_countries_extra <- c("NO", "IS", "CH")                     # solo nei conteggi
excluded_aggregates <- c("EU", "EU27_2020", "EA", "EA19", "EA20", "EEA")

# Campioni: pre gen 2005 - dic 2022 (216 mesi), post gen 2023 - dic 2025 (36 mesi)
sample_start    <- as.Date("2005-01-01")
treatment_date  <- as.Date("2023-01-01")
last_pre        <- as.Date("2022-12-01")
sample_end      <- as.Date("2025-12-01")
last_pre_anticipation <- as.Date("2022-06-01")

# Metodi
bai_ng_kmax <- 15                 # numero massimo di fattori nei criteri di Bai e Ng
cv_initial_window <- 120          # CV: prima finestra di stima, in mesi
cv_horizon        <- 36           # CV: orizzonte, = mesi del post
cv_k_max          <- 40           # PCR e FarmTreat: k = 1..40, scelto con la CV
k_bai_wang        <- 2            # Bai e Wang e Bai e Ng (divisioni): k fisso
placebo_dates <- as.Date(c("2018-01-01", "2021-01-01"))

# --- 3. Funzioni di supporto -------------------------------------------------------
# Variazione mensile dei logaritmi x 100
log_diff <- function(x) c(NA, diff(log(x)) * 100)

# Sottrae le medie per mese di calendario calcolate solo su est_idx
demean_by_month <- function(x, dates, est_idx) {
  m <- as.integer(format(dates, "%m"))
  means <- tapply(x[est_idx], m[est_idx], mean, na.rm = TRUE)
  x - means[as.character(m)]
}

# Standardizzazione con media e deviazione standard della sola finestra di stima
standardize_window <- function(x, est_idx) {
  (x - mean(x[est_idx], na.rm = TRUE)) / sd(x[est_idx], na.rm = TRUE)
}

# Esegue un passo (una funzione passo_XX_... di un file di fase) e ne riporta la durata.
esegui_passo <- function(passo) {
  nome <- deparse(substitute(passo))
  cat(sprintf("\n>>> %s\n", nome))
  t0 <- Sys.time()
  passo()
  while (sink.number() > 0) sink()               # chiude un eventuale registro rimasto aperto
  cat(sprintf("<<< %s fatto (%s)\n", nome, format(round(Sys.time() - t0, 1))))
  invisible(NULL)
}

# Istruzioni di un passo definito in un altro file di fase, senza eseguirle:
# alcuni passi riusano le funzioni di un passo precedente (per esempio FarmTreat
# nei placebo), invece di riscriverle.
corpo_passo <- function(file, nome) {
  for (x in parse(file, keep.source = FALSE)) {
    if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name(nome)))
      return(as.expression(as.list(x[[3]][[3]])[-1]))
  }
  stop("Passo ", nome, " non trovato in ", file, call. = FALSE)
}

# --- 4. Cartelle ----------------------------------------------------------------------
for (p in c(path_raw, path_processed, path_output)) dir.create(p, showWarnings = FALSE, recursive = TRUE)
