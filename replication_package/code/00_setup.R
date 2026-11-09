# =============================================================================
# 00_setup.R
# Packages, common parameters and helper functions.
# Sourced at the top of every script in code/; not meant to be run on its own.
# =============================================================================

# --- Packages ------------------------------------------------------------------
# data.table: data handling; glmnet: lasso (FarmTreat). The hicp package, used
# only to download the data, is installed by the download step if needed.
packages <- c("data.table", "glmnet")
missing_packages <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing_packages) > 0)
  install.packages(missing_packages, repos = "https://cloud.r-project.org")
suppressPackageStartupMessages({
  library(data.table)
  library(glmnet)
})

# --- Paths (relative to the root of the replication package) -------------------------
path_raw       <- "data/raw"
path_processed <- "data/processed"
path_output    <- "output"

# --- Data ----------------------------------------------------------------------------
# Eurostat prc_hicp_minr: HICP, ECOICOP version 2, monthly index, 2025 = 100
treated_country <- "HR"
eu27 <- c("AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HR",
          "HU", "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK")
# Donor pool: EU countries except Croatia (treated) and Bulgaria (euro from 2026)
donor_countries <- setdiff(eu27, c("HR", "BG"))
extra_countries <- c("NO", "IS", "CH")   # downloaded only for the series counts

# --- Samples -------------------------------------------------------------------------
sample_start   <- as.Date("2005-01-01")
last_pre       <- as.Date("2022-12-01")   # pre-treatment: Jan 2005 - Dec 2022 (216 months)
treatment_date <- as.Date("2023-01-01")   # post-treatment: Jan 2023 - Dec 2025 (36 months)
sample_end     <- as.Date("2025-12-01")

# --- Methods -------------------------------------------------------------------------
cv_initial_window <- 120   # rolling CV: first estimation window, months
cv_horizon        <- 36    # rolling CV: forecast horizon, months (= length of the post period)
cv_k_max          <- 40    # PCR and FarmTreat: k = 1, ..., 40, chosen by the CV
k_divisions       <- 2     # Bai-Wang and Bai-Ng on the division panel: fixed k

# --- Helpers -------------------------------------------------------------------------
read_processed <- function(name) as.data.table(readRDS(file.path(path_processed, paste0(name, ".rds"))))

# Run one step (a step_... function) and report its duration.
run_step <- function(step) {
  name <- deparse(substitute(step))
  cat(sprintf("\n>>> %s\n", name))
  t0 <- Sys.time()
  step()
  while (sink.number() > 0) sink()
  cat(sprintf("<<< %s done (%s)\n", name, format(round(Sys.time() - t0, 1))))
  invisible(NULL)
}

# Body of a step defined in another script, as a list of expressions (not run).
# Used by steps that re-use the functions of an earlier step instead of copying them.
step_body <- function(file, name) {
  for (x in parse(file.path("code", file), keep.source = FALSE)) {
    if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name(name)))
      return(as.expression(as.list(x[[3]][[3]])[-1]))
  }
  stop("Step ", name, " not found in ", file, call. = FALSE)
}

for (p in c(path_raw, path_processed, path_output)) dir.create(p, showWarnings = FALSE, recursive = TRUE)
