# =====================================================================
# 16_figure_bai_ng.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.3: figure di Bai e Ng. NON rifa' nessuna stima: legge solo
# gli output di 15_bai_ng.R.
#
#   TOTAL, gennaio 2023 - dicembre 2025, una figura per versione (std, nostd):
#   - theta_t = osservato - controfattuale, ristima (principale) e tall-wide;
#   - nessun intervallo per i singoli mesi (varrebbe solo con rumore normale);
#   - linea orizzontale all'effetto medio sui 36 mesi (ristima) e banda grigia
#     per il suo IC al 95% (varianza di scelte_cv.md, sezione 7.2);
#   - linea tratteggiata a zero.
#   Stile delle figure del progetto (R base, 1600 px, res = 160, colori di
#   08_cv_errori.R). Lo step 3.1 non ha figure: non c'e' uno stile di Bai e Wang.
#
# Input:  output/fase3_stime/bai_ng_mensile.csv, output/fase3_stime/bai_ng_sintesi.csv
# Output: output/fase3_stime/figure/bai_ng_mensile_{std,nostd}.png
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

in_dir  <- file.path(path_output, "fase3_stime")
fig_dir <- file.path(in_dir, "figure")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

mensile <- fread(file.path(in_dir, "bai_ng_mensile.csv"))[serie == "TOTAL"]
sintesi <- fread(file.path(in_dir, "bai_ng_sintesi.csv"))[serie == "TOTAL" & quantita == "effetto_medio_36_mesi"]
mensile[, mese := as.Date(mese)]

colori    <- c(ristima = "#1f5fa8", tw = "#c0392b")
etichette <- c(ristima = "re-estimated (main)", tw = "tall-wide")
titoli    <- c(std = "standardised", nostd = "non-standardised")

for (v in c("std", "nostd")) {
  d  <- mensile[versione == v]
  em <- sintesi[versione == v & metodo == "ristima"]
  stopifnot(nrow(em) == 1,
            nrow(d) == 72, all(d[, .N, by = metodo]$N == 36),
            min(d$mese) == treatment_date, max(d$mese) == sample_end,
            # l'effetto medio della sintesi e' la media dei theta_t del csv mensile
            abs(d[metodo == "ristima", mean(theta)] - em$stima) < 1e-5)

  png(file.path(fig_dir, paste0("bai_ng_mensile_", v, ".png")), width = 1600, height = 800, res = 160)
  par(mar = c(4, 4, 3, 1))
  yr <- range(c(d$theta, em$ic_inf, em$ic_sup, 0))
  yr[2] <- yr[2] + 0.22 * diff(yr)                         # spazio per la legenda
  plot(range(d$mese), yr, type = "n", xlab = "month",
       ylab = "effect on monthly inflation (pp)",
       main = paste0("TOTAL, ", titoli[v], ": Bai-Ng effect by month (actual - counterfactual)"))
  rect(min(d$mese) - 15, em$ic_inf, max(d$mese) + 15, em$ic_sup, col = "grey85", border = NA)
  abline(h = em$stima, col = colori["ristima"], lwd = 1)
  abline(h = 0, lty = 2, col = "grey40")
  # ristima con i punti; tall-wide tratteggiato sopra, perche' le due linee quasi coincidono
  f <- d[metodo == "ristima"][order(mese)]
  lines(f$mese, f$theta, type = "o", pch = 16, cex = 0.6, col = colori["ristima"], lwd = 1.5)
  f <- d[metodo == "tw"][order(mese)]
  lines(f$mese, f$theta, lty = 2, col = colori["tw"], lwd = 1.5)
  legend("topleft", c(paste0("theta_t, ", etichette[c("ristima", "tw")]),
                      sprintf("36-month average (re-estimated): %.3f", em$stima),
                      sprintf("95%% CI of the average: [%.3f; %.3f]", em$ic_inf, em$ic_sup)),
         col = c(colori, colori["ristima"], "grey85"), lwd = c(1.5, 1.5, 1, 8), lty = c(1, 2, 1, 1),
         pch = c(16, NA, NA, NA), bty = "n", cex = 0.85, ncol = 2)
  invisible(dev.off())
  cat("Scritta", file.path(fig_dir, paste0("bai_ng_mensile_", v, ".png")), "\n")
}
