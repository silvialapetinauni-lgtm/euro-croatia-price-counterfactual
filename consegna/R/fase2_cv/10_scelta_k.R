# =====================================================================
# 10_scelta_k.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.5 della scaletta: scelta del numero di fattori k per PCR e
# FarmTreat (gruppi). Regola approvata (memorandum v2.12, Sez. 5.6):
#   k = quello con l'RMSE sul livello piu' basso per TOTAL a h = 12, scelto
#   separatamente nella versione std e in quella nostd con la stessa regola.
#   CP111 usa lo stesso k e non entra nella scelta.
# Se PCR e FarmTreat danno k diversi lo script NON sceglie (k_scelto vuoto):
# e' una decisione di gruppo.
# Robustezze: k scelto - 1 e + 1 (in std: FarmTreat con k = 13 e 15).
#
# Input:  output/fase2_cv/rmse_cv.csv   (script 08)
# Output: output/fase2_cv/scelta_k.csv  (curve, k scelto e robustezze)
#         output/fase2_cv/figure/scelta_k_TOTAL.png
# Va lanciato dopo lo script 08 e prima dello script 09, che legge il k scelto.
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase2_cv")
fig_dir <- file.path(out_dir, "figure")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

h_scelta <- 12
metodi_k <- c("PCR", "FarmTreat")

r <- fread(file.path(out_dir, "rmse_cv.csv"))[metodo %in% metodi_k]
stopifnot(setequal(unique(r$k), 1:cv_k_max))

# --- Tabella larga: una riga per versione x metodo x k --------------------------
larga <- dcast(r, versione + metodo + k ~ paste0("rmse_", serie, "_h", h),
               value.var = "rmse")
rel   <- dcast(r[serie == "TOTAL"], versione + metodo + k ~ paste0("rel_TOTAL_h", h),
               value.var = "rmse_rel")
larga <- merge(larga, rel, by = c("versione", "metodo", "k"))

# --- Scelta: minimo dell'RMSE di TOTAL a h = 12 ---------------------------------
col_scelta <- paste0("rmse_TOTAL_h", h_scelta)
larga[, `:=`(minimo = min(get(col_scelta)), k_minimo = k[which.min(get(col_scelta))]),
      by = .(versione, metodo)]
larga[, distanza_dal_minimo_pct := 100 * (get(col_scelta) / minimo - 1)]
k_min <- unique(larga[, .(versione, metodo, k_minimo)])
k_uguale <- k_min[, .(uguale = uniqueN(k_minimo) == 1, k = k_minimo[1]), by = versione]
larga <- merge(larga, k_uguale[, .(versione, k_scelto = fifelse(uguale, k, NA_integer_))],
               by = "versione")
larga[, ruolo := fcase(!is.na(k_scelto) & k == k_scelto, "scelto",
                       !is.na(k_scelto) & abs(k - k_scelto) == 1, "robustezza",
                       default = "")]
larga[, minimo := NULL]
larga[, versione := factor(versione, c("std", "nostd"))]
larga[, metodo := factor(metodo, metodi_k)]
setorder(larga, versione, metodo, k)
setcolorder(larga, c("versione", "metodo", "k", "ruolo", "k_scelto", "k_minimo",
                     "distanza_dal_minimo_pct", "rmse_TOTAL_h1", "rmse_TOTAL_h12", "rmse_TOTAL_h36",
                     "rel_TOTAL_h1", "rel_TOTAL_h12", "rel_TOTAL_h36",
                     "rmse_CP111_h1", "rmse_CP111_h12", "rmse_CP111_h36"))
num_col <- names(larga)[sapply(larga, is.numeric) & !names(larga) %in% c("k", "k_scelto", "k_minimo")]
fwrite(copy(larga)[, (num_col) := lapply(.SD, round, 4), .SDcols = num_col],
       file.path(out_dir, "scelta_k.csv"))

# --- Figura: RMSE di TOTAL al variare di k ------------------------------------------
col_met <- c(PCR = "#1f5fa8", FarmTreat = "#c0392b")
png(file.path(fig_dir, "scelta_k_TOTAL.png"), width = 1600, height = 1500, res = 160)
par(mfrow = c(3, 2), mar = c(4, 4, 3, 1))
for (hh in c(12, 1, 36)) for (v in c("std", "nostd")) {
  d   <- larga[versione == v]
  col <- paste0("rmse_TOTAL_h", hh)
  plot(range(d$k), range(d[[col]]), type = "n", xlab = "k (number of factors)",
       ylab = "RMSE on the price level (pp)",
       main = paste0("TOTAL, h = ", hh, ", ", if (v == "std") "standardised" else "non-standardised"))
  for (m in metodi_k) lines(d[metodo == m, k], d[metodo == m][[col]], type = "o", pch = 16,
                            cex = 0.5, lwd = 1.5, col = col_met[m], lty = if (m == "PCR") 1 else 2)
  ks <- d$k_scelto[1]
  if (!is.na(ks)) abline(v = ks, col = "grey30", lty = 2)
  abline(v = 20, col = "grey70", lty = 3)
  if (hh == 12) legend("topright", c("PCR", "FarmTreat", if (!is.na(ks)) paste0("chosen k = ", ks), "old grid end (20)"),
         col = c(col_met, "grey30", "grey70"), lty = c(1, 2, 2, 3), pch = c(16, 16, NA, NA),
         lwd = 1.5, bty = "n", cex = 0.8)
}
invisible(dev.off())

# --- Sintesi ------------------------------------------------------------------------
cat("Scelta di k (minimo dell'RMSE di TOTAL a h = 12):\n")
print(dcast(k_min, versione ~ metodo, value.var = "k_minimo"), row.names = FALSE)
for (v in c("std", "nostd")) {
  if (k_uguale[versione == v, !uguale])
    cat("ATTENZIONE: versione", v, "- PCR e FarmTreat danno k diversi: nessuna scelta (decisione di gruppo)\n")
  if (k_uguale[versione == v, k] == cv_k_max)
    cat("ATTENZIONE: versione", v, "- il minimo e' sul bordo della griglia (cv_k_max =", cv_k_max, ")\n")
}
cat("k entro il 5% del minimo (TOTAL, h = 12):\n")
print(larga[distanza_dal_minimo_pct <= 5, .(k_vicini = paste(k, collapse = ", ")), by = .(versione, metodo)],
      row.names = FALSE)
