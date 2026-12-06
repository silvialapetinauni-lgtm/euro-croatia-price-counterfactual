# =====================================================================
# 10_choose_k.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 2, step 2.5 of the outline: choice of the number of factors k for PCR and
# FarmTreat (groups). Approved rule (design document v2.12, Sec. 5.6):
#   k = the one with the lowest RMSE on the level for TOTAL at h = 12, chosen
#   separately in the std and in the nostd version with the same rule.
#   CP111 uses the same k and does not enter the choice.
# If PCR and FarmTreat give different k the script does NOT choose (k_chosen empty):
# it is a group decision.
# Robustness: chosen k - 1 and + 1 (in std: FarmTreat with k = 13 and 15).
#
# Input:  output/phase2_cv/cv_rmse.csv   (script 08)
# Output: output/phase2_cv/choose_k.csv  (curves, chosen k and robustness)
#         output/phase2_cv/figures/choose_k_TOTAL.png
# Run after script 08 and before script 09, which reads the chosen k.
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase2_cv")
fig_dir <- file.path(out_dir, "figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

h_choice  <- 12
k_methods <- c("PCR", "FarmTreat")

r <- fread(file.path(out_dir, "cv_rmse.csv"))[method %in% k_methods]
stopifnot(setequal(unique(r$k), 1:cv_k_max))

# --- Wide table: one row per version x method x k -------------------------------
wide <- dcast(r, version + method + k ~ paste0("rmse_", series, "_h", h),
              value.var = "rmse")
rel  <- dcast(r[series == "TOTAL"], version + method + k ~ paste0("rel_TOTAL_h", h),
              value.var = "rmse_rel")
wide <- merge(wide, rel, by = c("version", "method", "k"))

# --- Choice: minimum of the TOTAL RMSE at h = 12 --------------------------------
choice_col <- paste0("rmse_TOTAL_h", h_choice)
wide[, `:=`(minimum = min(get(choice_col)), k_min = k[which.min(get(choice_col))]),
     by = .(version, method)]
wide[, distance_from_min_pct := 100 * (get(choice_col) / minimum - 1)]
k_mins <- unique(wide[, .(version, method, k_min)])
k_same <- k_mins[, .(same = uniqueN(k_min) == 1, k = k_min[1]), by = version]
wide <- merge(wide, k_same[, .(version, k_chosen = fifelse(same, k, NA_integer_))],
              by = "version")
wide[, role := fcase(!is.na(k_chosen) & k == k_chosen, "chosen",
                     !is.na(k_chosen) & abs(k - k_chosen) == 1, "robustness",
                     default = "")]
wide[, minimum := NULL]
wide[, version := factor(version, c("std", "nostd"))]
wide[, method := factor(method, k_methods)]
setorder(wide, version, method, k)
setcolorder(wide, c("version", "method", "k", "role", "k_chosen", "k_min",
                    "distance_from_min_pct", "rmse_TOTAL_h1", "rmse_TOTAL_h12", "rmse_TOTAL_h36",
                    "rel_TOTAL_h1", "rel_TOTAL_h12", "rel_TOTAL_h36",
                    "rmse_CP111_h1", "rmse_CP111_h12", "rmse_CP111_h36"))
num_col <- names(wide)[sapply(wide, is.numeric) & !names(wide) %in% c("k", "k_chosen", "k_min")]
fwrite(copy(wide)[, (num_col) := lapply(.SD, round, 4), .SDcols = num_col],
       file.path(out_dir, "choose_k.csv"))

# --- Figure: TOTAL RMSE as k varies ---------------------------------------------------
col_met <- c(PCR = "#1f5fa8", FarmTreat = "#c0392b")
png(file.path(fig_dir, "choose_k_TOTAL.png"), width = 1600, height = 1500, res = 160)
par(mfrow = c(3, 2), mar = c(4, 4, 3, 1))
for (hh in c(12, 1, 36)) for (v in c("std", "nostd")) {
  d   <- wide[version == v]
  col <- paste0("rmse_TOTAL_h", hh)
  plot(range(d$k), range(d[[col]]), type = "n", xlab = "k (number of factors)",
       ylab = "RMSE on the price level (pp)",
       main = paste0("TOTAL, h = ", hh, ", ", if (v == "std") "standardised" else "non-standardised"))
  for (m in k_methods) lines(d[method == m, k], d[method == m][[col]], type = "o", pch = 16,
                             cex = 0.5, lwd = 1.5, col = col_met[m], lty = if (m == "PCR") 1 else 2)
  ks <- d$k_chosen[1]
  if (!is.na(ks)) abline(v = ks, col = "grey30", lty = 2)
  abline(v = 20, col = "grey70", lty = 3)
  if (hh == 12) legend("topright", c("PCR", "FarmTreat", if (!is.na(ks)) paste0("chosen k = ", ks), "old grid end (20)"),
         col = c(col_met, "grey30", "grey70"), lty = c(1, 2, 2, 3), pch = c(16, 16, NA, NA),
         lwd = 1.5, bty = "n", cex = 0.8)
}
invisible(dev.off())

# --- Summary --------------------------------------------------------------------------
cat("Choice of k (minimum of the TOTAL RMSE at h = 12):\n")
print(dcast(k_mins, version ~ method, value.var = "k_min"), row.names = FALSE)
for (v in c("std", "nostd")) {
  if (k_same[version == v, !same])
    cat("WARNING: version", v, "- PCR and FarmTreat give different k: no choice (group decision)\n")
  if (k_same[version == v, k] == cv_k_max)
    cat("WARNING: version", v, "- the minimum is on the edge of the grid (cv_k_max =", cv_k_max, ")\n")
}
cat("k within 5% of the minimum (TOTAL, h = 12):\n")
print(wide[distance_from_min_pct <= 5, .(nearby_k = paste(k, collapse = ", ")), by = .(version, method)],
      row.names = FALSE)
