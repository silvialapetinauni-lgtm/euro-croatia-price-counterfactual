# Installa (se mancano) e carica i pacchetti usati nel progetto.

packages <- c(
  "hicp",      # download dei dati Eurostat (ECOICOP v2)
  "data.table",
  "dplyr",
  "tidyr",
  "readr",
  "lubridate",
  "ggplot2",
  "glmnet",    # lasso per FarmTreat
  "R.utils",   # fread dei .csv.gz (previsioni della CV)
  "sandwich"   # stimatori HAC per l'inferenza
)

missing <- packages[!packages %in% rownames(installed.packages())]
if (length(missing) > 0) install.packages(missing)

invisible(lapply(packages, library, character.only = TRUE))

source("R/config.R")
source("R/utils.R")

for (p in c(path_raw, path_processed, path_output)) {
  dir.create(p, showWarnings = FALSE, recursive = TRUE)
}
