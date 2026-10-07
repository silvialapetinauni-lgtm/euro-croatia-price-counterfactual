# Funzioni di supporto condivise.

# Variazione mensile dei logaritmi x 100: Delta log P_t * 100
log_diff <- function(x) c(NA, diff(log(x)) * 100)

# Sottrae le medie per mese di calendario calcolate solo su `est_idx`
# (finestra di stima), per non usare informazione post-trattamento.
demean_by_month <- function(x, dates, est_idx) {
  m <- as.integer(format(dates, "%m"))
  means <- tapply(x[est_idx], m[est_idx], mean, na.rm = TRUE)
  x - means[as.character(m)]
}

# Standardizzazione con media e deviazione standard della sola finestra di stima.
standardize_window <- function(x, est_idx) {
  (x - mean(x[est_idx], na.rm = TRUE)) / sd(x[est_idx], na.rm = TRUE)
}
