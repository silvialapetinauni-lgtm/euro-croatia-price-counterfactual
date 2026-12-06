# =====================================================================
# 16_bai_ng_figures.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.3: Bai and Ng figures. It does NOT redo any estimate: it only
# reads the outputs of 15_bai_ng.R.
#
#   TOTAL, January 2023 - December 2025, one figure per version (std, nostd):
#   - theta_t = observed - counterfactual, re-estimated (main) and tall-wide;
#   - no interval for the single months (it would hold only with normal noise);
#   - horizontal line at the average effect over the 36 months (re-estimated) and
#     grey band for its 95% CI (variance of pre_registered_choices.md, section 7.2);
#   - dashed line at zero.
#   Project figure style (base R, 1600 px, res = 160, colours of
#   08_cv_errors.R). Step 3.1 has no figures: there is no Bai and Wang style.
#
# Input:  output/phase3_estimation/bai_ng_monthly.csv, output/phase3_estimation/bai_ng_summary.csv
# Output: output/phase3_estimation/figures/bai_ng_monthly_{std,nostd}.png
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

in_dir  <- file.path(path_output, "phase3_estimation")
fig_dir <- file.path(in_dir, "figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

monthly <- fread(file.path(in_dir, "bai_ng_monthly.csv"))[series == "TOTAL"]
summ    <- fread(file.path(in_dir, "bai_ng_summary.csv"))[series == "TOTAL" & quantity == "avg_effect_36_months"]
monthly[, month := as.Date(month)]

colours <- c(reest = "#1f5fa8", tw = "#c0392b")
labels  <- c(reest = "re-estimated (main)", tw = "tall-wide")
titles  <- c(std = "standardised", nostd = "non-standardised")

for (v in c("std", "nostd")) {
  d  <- monthly[version == v]
  em <- summ[version == v & method == "reest"]
  stopifnot(nrow(em) == 1,
            nrow(d) == 72, all(d[, .N, by = method]$N == 36),
            min(d$month) == treatment_date, max(d$month) == sample_end,
            # the average effect of the summary is the mean of the theta_t of the monthly csv
            abs(d[method == "reest", mean(theta)] - em$estimate) < 1e-5)

  png(file.path(fig_dir, paste0("bai_ng_monthly_", v, ".png")), width = 1600, height = 800, res = 160)
  par(mar = c(4, 4, 3, 1))
  yr <- range(c(d$theta, em$ci_low, em$ci_high, 0))
  yr[2] <- yr[2] + 0.22 * diff(yr)                         # room for the legend
  plot(range(d$month), yr, type = "n", xlab = "month",
       ylab = "effect on monthly inflation (pp)",
       main = paste0("TOTAL, ", titles[v], ": Bai-Ng effect by month (actual - counterfactual)"))
  rect(min(d$month) - 15, em$ci_low, max(d$month) + 15, em$ci_high, col = "grey85", border = NA)
  abline(h = em$estimate, col = colours["reest"], lwd = 1)
  abline(h = 0, lty = 2, col = "grey40")
  # re-estimated with points; tall-wide dashed on top, because the two lines almost coincide
  f <- d[method == "reest"][order(month)]
  lines(f$month, f$theta, type = "o", pch = 16, cex = 0.6, col = colours["reest"], lwd = 1.5)
  f <- d[method == "tw"][order(month)]
  lines(f$month, f$theta, lty = 2, col = colours["tw"], lwd = 1.5)
  legend("topleft", c(paste0("theta_t, ", labels[c("reest", "tw")]),
                      sprintf("36-month average (re-estimated): %.3f", em$estimate),
                      sprintf("95%% CI of the average: [%.3f; %.3f]", em$ci_low, em$ci_high)),
         col = c(colours, colours["reest"], "grey85"), lwd = c(1.5, 1.5, 1, 8), lty = c(1, 2, 1, 1),
         pch = c(16, NA, NA, NA), bty = "n", cex = 0.85, ncol = 2)
  invisible(dev.off())
  cat("Written", file.path(fig_dir, paste0("bai_ng_monthly_", v, ".png")), "\n")
}
