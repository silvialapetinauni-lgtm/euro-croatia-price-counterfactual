# Installs (if missing) and loads the packages used in the project.

packages <- c(
  "hicp",      # download of the Eurostat data (ECOICOP v2)
  "data.table",
  "dplyr",
  "tidyr",
  "readr",
  "lubridate",
  "ggplot2",
  "glmnet",    # lasso for FarmTreat
  "R.utils",   # fread of the .csv.gz files (CV forecasts)
  "sandwich"   # HAC estimators for inference
)

missing <- packages[!packages %in% rownames(installed.packages())]
if (length(missing) > 0) install.packages(missing)

invisible(lapply(packages, library, character.only = TRUE))

source("R/config.R")

for (p in c(path_raw, path_processed, path_output)) {
  dir.create(p, showWarnings = FALSE, recursive = TRUE)
}
