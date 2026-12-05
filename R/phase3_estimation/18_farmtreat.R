# =====================================================================
# 18_farmtreat.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.2: FarmTreat (Fan, Masini and Medeiros, 2022) on TOTAL
# (design document, Sec. 9.3 and 9.10; choices in docs/pre_registered_choices.md,
# sections 1, 5 and 8).
#
#   1. Factors from the controls at the GROUP level (deseasonalised file, 1,113 series),
#      PCA over Jan 2005 - Dec 2025; k = 14 (std, main) and k = 21 (nostd, comparison).
#   2. OLS of Croatia on (1, f_t) in the pre-period (up to Dec 2022).
#   3. Lasso of the Croatian residual on the idiosyncratic residuals of the controls,
#      in the pre-period, penalty from the BIC (at most n/4 series), as in the CV.
#   4. Counterfactual = (1, f_t)' b + theta' u_t; monthly effect = observed -
#      counterfactual; cumulative effect on the level = sum of the monthly
#      effects (like the errors on the level in the CV, script 08).
#   5. Block inference (pre_registered_choices.md, section 8): the pre-period residuals
#      (observed - counterfactual, Jan 2005 - Dec 2022) are cut into 181 blocks
#      of 36 consecutive months; for each h the distribution of the errors
#      (monthly and cumulative) over the 181 blocks gives the 95% band, and for
#      the cumulative effect also the p-value.
#   6. Impact test (Jan 2023, pre_registered_choices.md, sections 4 and 5): t = effect /
#      h = 1 RMSE of the FarmTreat CV, empirical p (1 + #{|e| >= |effect|})
#      / (n + 1). Std only. TOTAL (main test) and CP111 (for step 3.5).
#
# Check BEFORE the estimates: with the end of the pre-period in December 2019 and
# the data treated as at origin 61 of the CV, the same function must recover the
# 36 FarmTreat forecasts of the CV (k = 14 std, k = 21 nostd, TOTAL and
# CP111). If they do not match, the script stops.
#
# Input:  data/processed/controls_groups/controls_groups_deseas_{std,nostd}.rds
#         data/processed/croatia/hr_deseas_2blocks.rds
#         data/processed/support/calendar.rds
#         output/phase2_cv/cv_forecasts.rds, output/phase2_cv/cv_rmse.csv
#         for the check: *_raw_inflation.rds
# Output: output/phase3_estimation/farmtreat_monthly.csv   (monthly and cumulative path, with bands)
#         output/phase3_estimation/farmtreat_summary.csv   (impact, cumulative Dec 2023 / Dec 2025, average)
#         output/phase3_estimation/farmtreat_lasso.csv     (series chosen by the lasso)
#         output/phase3_estimation/figures/farmtreat_TOTAL.png
#         output/phase3_estimation/checks_18_farmtreat.txt
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "phase3_estimation")
dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
k_ft <- c(std = 14L, nostd = 21L)          # from the CV (step 2.5, pre_registered_choices.md section 1)

# --- FarmTreat --------------------------------------------------------------------
# Z: controls (rows = months, already deseasonalised and standardised or centred)
# y: deseasonalised Croatian series (used only over the pre-period months)
# D: impulse if any (CP111, January 2017), a column as long as Z
# Returns the counterfactual over all months of Z and the series chosen by the lasso.
farmtreat <- function(Z, y, pre, k, standardise, D = NULL) {
  n  <- nrow(Z)
  sv <- svd(Z, nu = k, nv = k)
  F  <- sv$u * sqrt(n)                                       # 1. factors, F'F/n = I
  U  <- Z - sv$u %*% (sv$d[1:k] * t(sv$v))                   #    idiosyncratic residuals
  X  <- cbind(1, F, D)
  b  <- lm.fit(X[pre, , drop = FALSE], y[pre])$coefficients  # 2. OLS over the pre-period
  r  <- y[pre] - drop(X[pre, , drop = FALSE] %*% b)
  fit <- glmnet(U[pre, , drop = FALSE], r, lambda.min.ratio = 0.01, nlambda = 100,
                standardize = standardise)                   # 3. lasso, penalty from the BIC
  m   <- length(pre)
  bic <- m * log((1 - fit$dev.ratio) * fit$nulldev / m) + fit$df * log(m)
  bic[fit$df > m / 4] <- Inf
  j   <- which.min(bic)
  th  <- fit$beta[, j]
  cf  <- drop(X %*% b) + drop(predict(fit, U, s = fit$lambda[j]))   # 4. counterfactual
  list(cf = cf, lambda = fit$lambda[j], theta = th[th != 0])
}

# --- Data ---------------------------------------------------------------------------
ctrl_nostd <- read_proc("controls_groups", "controls_groups_deseas_nostd.rds")
ctrl_std   <- read_proc("controls_groups", "controls_groups_deseas_std.rds")
hr    <- read_proc("croatia", "hr_deseas_2blocks.rds")
cal   <- read_proc("support", "calendar.rds")
dates <- as.Date(ctrl_nostd$time)
stopifnot(identical(as.Date(ctrl_std$time), dates), identical(as.Date(hr$time), dates),
          identical(as.Date(cal$time), dates), dates[1] == sample_start, max(dates) == sample_end,
          ncol(ctrl_nostd) - 1 == 1113, !anyNA(hr))
X_ctrl <- as.matrix(ctrl_nostd[, -1])
Z <- list(std = scale(X_ctrl), nostd = scale(X_ctrl, scale = FALSE))
stopifnot(max(abs(Z$std - as.matrix(ctrl_std[, -1]))) < 1e-10)

pre  <- which(dates <= last_pre)
post <- which(dates >= treatment_date & dates <= sample_end)
T1   <- length(post)
stopifnot(length(pre) == 216, T1 == 36, dates[post[1]] == as.Date("2023-01-01"))
imp17 <- cbind(imp17 = as.numeric(cal$impulse_CP111_2017 == 1))
stopifnot(sum(imp17) == 1, dates[imp17[, 1] == 1] == as.Date("2017-01-01"))
y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
D_of <- list(TOTAL = NULL, CP111 = imp17)

fc_cv <- as.data.table(readRDS(file.path(path_output, "phase2_cv", "cv_forecasts.rds")))[
  method == "FarmTreat" & ((version == "std" & k == k_ft["std"]) | (version == "nostd" & k == k_ft["nostd"]))]

sink(file.path(out_dir, "checks_18_farmtreat.txt"), split = TRUE)
cat("=== Checks of 18_farmtreat.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- 0. Check with the fictitious date: end of the pre-period in December 2019 ----------------------
# As at origin 61 of the CV: controls deseasonalised (and standardised) over
# Jan 2005 - Dec 2022, PCA on those 216 months; Croatia deseasonalised with two
# blocks with the means up to December 2019 and no Croatian data afterwards.
o_cv <- which(dates == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
month <- as.integer(format(dates, "%m"))
raw <- as.matrix(read_proc("controls_groups", "controls_groups_raw_inflation.rds")[, -1])
stopifnot(identical(colnames(raw), colnames(X_ctrl)))
Xc <- raw[1:e_cv, ]
for (mm in 1:12) {
  sel <- month[1:e_cv] == mm
  Xc[sel, ] <- sweep(Xc[sel, , drop = FALSE], 2, colMeans(Xc[sel, , drop = FALSE]))
}
hr_r <- read_proc("croatia", "hr_raw_inflation.rds")[as.Date(time) <= as.Date("2019-12-01")]
stopifnot(nrow(hr_r) == o_cv)
block_r <- ifelse(as.integer(format(as.Date(hr_r$time), "%Y")) <= 2012, 1L, 2L)
hr_deseas_cv <- function(s) {
  y   <- hr_r[[paste0("HR_", s)]]
  est <- if (s == "CP111") imp17[1:o_cv, 1] == 0 else rep(TRUE, o_cv)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- block_r == b & month[1:o_cv] == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  c(out, rep(NA_real_, cv_horizon))                       # no Croatia after the origin
}
cat("0. Fictitious date (end of the pre-period in December 2019 = origin 61 of the CV)\n")
c0 <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(names(k_ft), function(v) {
  D  <- if (s == "CP111") imp17[1:e_cv, , drop = FALSE] else NULL
  ft <- farmtreat(scale(Xc, center = TRUE, scale = v == "std"), hr_deseas_cv(s), 1:o_cv,
                  k_ft[[v]], v == "std", D)
  cv <- fc_cv[series == s & version == v & origin_date == as.Date("2019-12-01")][order(h)]
  stopifnot(nrow(cv) == cv_horizon, identical(as.Date(cv$month), dates[(o_cv + 1):e_cv]))
  data.table(series = s, version = v, k = k_ft[[v]],
             max_diff = max(abs(ft$cf[(o_cv + 1):e_cv] - cv$forecast)))
}))))
print(c0, row.names = FALSE, digits = 3)
ok0 <- all(c0$max_diff < 1e-8)
cat("   outcome:", if (ok0) "OK (matches the CV)" else "FAILED: the script stops", "\n\n")
if (!ok0) { sink(); stop("Check with the fictitious date failed: no estimates.") }

# --- 1-5. Estimate on TOTAL, std and nostd -------------------------------------------------------
# Blocks: the 216 pre-period residuals in 181 windows of 36 consecutive months (rows = blocks)
blocks <- function(v) t(sapply(seq_len(length(v) - T1 + 1), function(s) v[s:(s + T1 - 1)]))
q <- function(M, p) apply(M, 2, quantile, probs = p, names = FALSE)

est <- lapply(names(k_ft), function(v) {
  ft  <- farmtreat(Z[[v]], y_hr$TOTAL, pre, k_ft[[v]], v == "std")
  eff <- y_hr$TOTAL[post] - ft$cf[post]                     # monthly effect
  cum <- cumsum(eff)                                        # cumulative effect on the level
  B   <- blocks(y_hr$TOTAL[pre] - ft$cf[pre])               # 181 x 36, monthly pre-period errors
  Bc  <- t(apply(B, 1, cumsum))                             # 181 x 36, cumulative errors
  stopifnot(dim(B) == c(181, 36))
  list(ft = ft, monthly = data.table(
    series = "TOTAL", version = v, k = k_ft[[v]], month = dates[post], h = seq_len(T1),
    observed = y_hr$TOTAL[post], counterfactual = ft$cf[post], effect = eff,
    # 95% band: effect minus the 97.5% and 2.5% quantiles of the block errors
    band_low = eff - q(B, 0.975), band_high = eff - q(B, 0.025),
    cumulative = cum, cum_band_low = cum - q(Bc, 0.975), cum_band_high = cum - q(Bc, 0.025),
    # p-value: share of blocks with |cumulative error| >= |cumulative|, counting ours too
    cum_p_blocks = (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1)))
})
names(est) <- names(k_ft)
monthly <- rbindlist(lapply(est, `[[`, "monthly"))

# --- 6. Impact test, January 2023, std only ------------------------------------------------
cv_rmse <- fread(file.path(path_output, "phase2_cv", "cv_rmse.csv"))[method == "FarmTreat" & k == 14 & version == "std"]
impact <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) {
  ft  <- if (s == "TOTAL") est$std$ft else farmtreat(Z$std, y_hr$CP111, pre, k_ft[["std"]], TRUE, imp17)
  eff <- y_hr[[s]][post[1]] - ft$cf[post[1]]
  e   <- fc_cv[series == s & version == "std" & h == 1]
  if (s == "CP111") e <- e[month != as.Date("2017-01-01")]     # without the window containing January 2017
  e    <- e[, actual - forecast]
  rmse <- sqrt(mean(e^2))
  stopifnot(length(e) == if (s == "TOTAL") 61 else 60,
            abs(rmse - cv_rmse[series == s & h == 1, rmse]) < 1e-5)
  data.table(series = s, version = "std", quantity = "impact_jan2023", estimate = eff,
             band_low = NA_real_, band_high = NA_real_,
             observed = y_hr[[s]][post[1]], counterfactual = ft$cf[post[1]],
             cv_rmse_h1 = rmse, threshold = qnorm(0.975) * rmse, t = eff / rmse,
             p_value = (1 + sum(abs(e) >= abs(eff))) / (length(e) + 1), n_errors = length(e),
             p_method = "empirical on the CV")
}))
cat("1. h = 1 RMSE recomputed from the CV errors = cv_rmse.csv: OK (61 errors TOTAL, 60 CP111)\n\n")

# --- Summary: impact, cumulative at Dec 2023 and Dec 2025, average effect over 36 months --------------
cumulatives <- rbindlist(lapply(names(est), function(v) {
  m <- est[[v]]$monthly
  rbind(
    m[h %in% c(12, 36), .(series, version,
                          quantity = ifelse(h == 12, "cumulative_dec2023", "cumulative_dec2025"),
                          estimate = cumulative, band_low = cum_band_low, band_high = cum_band_high,
                          p_value = cum_p_blocks)],
    m[h == 36, .(series, version, quantity = "avg_effect_36_months", estimate = cumulative / T1,
                 band_low = cum_band_low / T1, band_high = cum_band_high / T1,
                 p_value = cum_p_blocks)])
}))
cumulatives[, `:=`(n_errors = 181L, p_method = "pre-period blocks")]
summary_tab <- rbind(impact, cumulatives, fill = TRUE)

lasso <- rbindlist(lapply(names(est), function(v) {
  th <- est[[v]]$ft$theta
  data.table(series = "TOTAL", version = v, k = k_ft[[v]], lambda = est[[v]]$ft$lambda,
             n_selected = length(th),
             selected_series = if (length(th)) names(th) else NA_character_,
             coefficient = if (length(th)) unname(th) else NA_real_)
}))
cat("2. Lasso on the actual pre-period (TOTAL)\n")
print(lasso, row.names = FALSE, digits = 3)
sink()

# --- Save ---------------------------------------------------------------------------------------
round_dt <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}
fwrite(round_dt(copy(monthly)),     file.path(out_dir, "farmtreat_monthly.csv"))
fwrite(round_dt(copy(summary_tab)), file.path(out_dir, "farmtreat_summary.csv"))
fwrite(round_dt(copy(lasso)),       file.path(out_dir, "farmtreat_lasso.csv"))

# --- Figure: monthly and cumulative path, TOTAL std ---------------------------------------------
m <- est$std$monthly
png(file.path(out_dir, "figures", "farmtreat_TOTAL.png"), width = 1800, height = 700, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1))
panel <- function(y, lo, hi, title, ylab) {
  plot(m$month, y, type = "n", ylim = range(lo, hi, 0), xlab = "", ylab = ylab, main = title)
  polygon(c(m$month, rev(m$month)), c(lo, rev(hi)), col = "#1f5fa833", border = NA)
  abline(h = 0, col = "grey40")
  lines(m$month, y, type = "o", pch = 16, cex = 0.6, lwd = 1.5, col = "#1f5fa8")
}
panel(m$effect, m$band_low, m$band_high, "FarmTreat, TOTAL: monthly effect",
      "observed - counterfactual (p.p.)")
panel(m$cumulative, m$cum_band_low, m$cum_band_high, "FarmTreat, TOTAL: cumulative effect (price level)",
      "percentage points")
invisible(dev.off())

cat("\nWritten farmtreat_monthly.csv, farmtreat_summary.csv, farmtreat_lasso.csv,",
    "figures/farmtreat_TOTAL.png in", out_dir, "\n")
