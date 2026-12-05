# =====================================================================
# 13_rho_diagnostics.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.0: diagnostics of the Bai and Ng rotation, BEFORE any
# estimate on Croatia (design document, Sec. 9.4; rule in
# docs/pre_registered_choices.md, section 2).
#
#   Tall PCA: controls only (divisions), January 2005 - December 2025.
#   Wide PCA: controls + Croatian series, January 2005 - December 2022 only,
#             with Croatia treated as in the CV (Bai and Ng choice 1:
#             standardised with the pre-period mean and sd in the std version,
#             only centred in nostd; for CP111 January 2017 is a missing cell).
#   k = 2. We report the canonical correlations rho_1 >= rho_2 between the two
#   tall and the two wide factors, over the pre months, and the (uncentred) R^2
#   of the rotation for each factor.
#   Rule (TOTAL only, std version): rho_2 >= 0.71 -> Bai and Ng in the main text;
#   otherwise in the appendix. CP111 and the nostd version: descriptive only.
#
# Consistency check: with a fictitious end of the pre-period in December 2019
# (and the tall block up to December 2022, like origin 61 of the CV) the same
# function must recover the correlations in output/phase2_cv/bai_ng_diagnostics.csv.
#
# FORBIDDEN in this step: counterfactuals, effects or any Croatian quantity
# after December 2022. The Croatian series are truncated to the pre-period right
# after reading; the function computes only the rotation, not the Croatian
# common component.
#
# Input:  data/processed/controls_divisions/controls_divisions_deseas_{std,nostd}.rds
#         data/processed/croatia/hr_deseas_2blocks.rds        (pre-period months only)
#         for the check: *_raw_inflation.rds and output/phase2_cv/bai_ng_diagnostics.csv
# Output: output/phase3_estimation/rho_diagnostics.csv
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase3_estimation")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

rho2_threshold <- 1 / sqrt(2)              # 0.71: rho_2^2 >= 0.5
k <- k_bai_wang                            # 2
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- Tall-wide rotation (diagnostics only) ------------------------------------------
# Same steps as the bai_ng function of R/phase2_cv/07_cv_forecasts.R up to the
# rotation; it does NOT compute the Croatian common component or the counterfactual.
#   Zt: controls of the tall block (already deseasonalised, centred and, in the
#       std version, standardised over the months of the tall block)
#   y:  deseasonalised Croatian series, pre-period months only (1..o)
pca_fl <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
}
rotation <- function(Zt, y, standardise, skip = integer(0)) {
  o   <- length(y)
  stopifnot(o <= nrow(Zt))
  N   <- ncol(Zt)
  sv  <- svd(Zt, nu = k, nv = k)
  Ft  <- sv$u[, 1:k, drop = FALSE] * sqrt(nrow(Zt))
  Lt  <- sv$v[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], k) / sqrt(nrow(Zt))
  obs <- setdiff(seq_len(o), skip)
  sc  <- if (standardise) sd(y[obs]) else 1
  yc  <- (y - mean(y[obs])) / sc
  w   <- pca_fl(cbind(Zt[obs, , drop = FALSE], yc[obs]), k)
  Lw  <- w$L[1:N, , drop = FALSE]
  B   <- solve(crossprod(Lw), crossprod(Lw, Lt))
  r2  <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
  cc  <- cancor(Ft[obs, , drop = FALSE], w$F)$cor
  data.table(rho1 = cc[1], rho2 = cc[2], r2_f1 = r2[1], r2_f2 = r2[2], pre_months = length(obs))
}

# --- 1. Actual estimate: tall 2005-2025, wide 2005-2022 ---------------------------------
ctrl <- list(std   = read_proc("controls_divisions", "controls_divisions_deseas_std.rds"),
             nostd = read_proc("controls_divisions", "controls_divisions_deseas_nostd.rds"))
dates_tall <- as.Date(ctrl$nostd$time)
stopifnot(identical(as.Date(ctrl$std$time), dates_tall), identical(names(ctrl$std), names(ctrl$nostd)),
          dates_tall[1] == sample_start, max(dates_tall) == sample_end, ncol(ctrl$nostd) - 1 == 325)
X_tall <- as.matrix(ctrl$nostd[, -1])
# controls centred (nostd) or standardised (std) over the tall block, as in the CV;
# the std version coincides with the controls_divisions_deseas_std file
Z_tall <- list(std = scale(X_tall), nostd = scale(X_tall, scale = FALSE))
stopifnot(max(abs(Z_tall$std - as.matrix(ctrl$std[, -1]))) < 1e-10)

# Croatian series: ONLY the pre-period months (up to December 2022), right after reading
hr <- read_proc("croatia", "hr_deseas_2blocks.rds")
hr <- hr[as.Date(time) <= last_pre]
stopifnot(nrow(hr) == 216, max(as.Date(hr$time)) == last_pre,
          identical(as.Date(hr$time), dates_tall[seq_len(nrow(hr))]))
vat_month <- which(as.Date(hr$time) == as.Date("2017-01-01"))

estimate <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v)
  data.table(series = s, version = v,
             rotation(Z_tall[[v]], hr[[paste0("HR_", s)]], standardise = v == "std",
                      skip = if (s == "CP111") vat_month else integer(0)))))))
estimate[, `:=`(sample = "phase 3: tall 2005-2025, wide 2005-2022", tall_months = nrow(X_tall))]
estimate[, role := fifelse(series == "TOTAL" & version == "std", "rule", "descriptive")]
estimate[, rule_outcome := fifelse(role == "rule",
                                   fifelse(rho2 >= rho2_threshold, "rho2 >= 0.71: Bai and Ng in the main text",
                                           "rho2 < 0.71: Bai and Ng in the appendix"), "")]

# --- 2. Consistency check: fictitious end of the pre-period in December 2019 ----------------
# Like origin 61 of the CV: tall up to December 2022 (= origin + 36), controls
# deseasonalised and standardised over those months; Croatia with two blocks, the means
# computed up to December 2019 and truncated at December 2019.
o_cv <- which(dates_tall == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
raw <- read_proc("controls_divisions", "controls_divisions_raw_inflation.rds")
stopifnot(identical(names(raw), names(ctrl$nostd)), identical(as.Date(raw$time), dates_tall))
month_tall <- as.integer(format(dates_tall, "%m"))
deseas_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  m <- month_tall[1:e]
  for (mm in 1:12) {
    sel <- m == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
Xc <- deseas_ctrl(as.matrix(raw[, -1]), e_cv)
hr_r <- read_proc("croatia", "hr_raw_inflation.rds")
hr_r <- hr_r[as.Date(time) <= as.Date("2019-12-01")]       # only up to the fictitious end of the pre-period
stopifnot(nrow(hr_r) == o_cv)
year_r  <- as.integer(format(as.Date(hr_r$time), "%Y"))
month_r <- as.integer(format(as.Date(hr_r$time), "%m"))
vat_r   <- as.Date(hr_r$time) == as.Date("2017-01-01")
hr_deseas_cv <- function(s) {
  y <- hr_r[[paste0("HR_", s)]]
  est <- if (s == "CP111") !vat_r else rep(TRUE, length(y))
  block <- ifelse(year_r <= 2012, 1L, 2L)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- block == b & month_r == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  out
}
check <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v)
  data.table(series = s, version = v,
             rotation(scale(Xc, center = TRUE, scale = v == "std"), hr_deseas_cv(s), standardise = v == "std",
                      skip = if (s == "CP111") which(vat_r) else integer(0)))))))
cv <- fread(file.path(path_output, "phase2_cv", "bai_ng_diagnostics.csv"))[as.Date(origin_date) == as.Date("2019-12-01")]
cmp <- merge(check, cv[, .(series, version, cv_rho1 = cc1, cv_rho2 = cc2, cv_r2_f1 = r2_f1, cv_r2_f2 = r2_f2)],
             by = c("series", "version"))
cmp[, max_diff := pmax(abs(rho1 - cv_rho1), abs(rho2 - cv_rho2), abs(r2_f1 - cv_r2_f1), abs(r2_f2 - cv_r2_f2))]
ok_cv <- nrow(cmp) == 4 && all(cmp$max_diff < 1e-8)
check[, `:=`(sample = "check: tall 2005-2022, wide 2005-2019 (origin 61 of the CV)",
             tall_months = e_cv, role = "check", rule_outcome = "")]

# --- Save and summary ----------------------------------------------------------------------
res <- rbind(estimate, check)
setcolorder(res, c("sample", "series", "version", "role", "rho1", "rho2", "r2_f1", "r2_f2",
                   "tall_months", "pre_months", "rule_outcome"))
num <- c("rho1", "rho2", "r2_f1", "r2_f2")
fwrite(copy(res)[, (num) := lapply(.SD, round, 4), .SDcols = num], file.path(out_dir, "rho_diagnostics.csv"))

cat("Diagnostics of the Bai and Ng rotation (k = 2, divisions)\n\n")
print(estimate[, .(series, version, role, rho1 = round(rho1, 3), rho2 = round(rho2, 3),
                   r2_f1 = round(r2_f1, 3), r2_f2 = round(r2_f2, 3), rule_outcome)], row.names = FALSE)
cat("\nCheck with the end of the pre-period in December 2019 (= CV, origin 61): maximum difference",
    format(max(cmp$max_diff), digits = 3), "->", if (ok_cv) "OK" else "FAILED", "\n")
stopifnot(ok_cv)
