# =====================================================================
# 17_benchmark_ols.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.4: low-dimensional OLS benchmark (design document,
# Sec. "Low-dimensional benchmark"; outline, Phase 3, step 3.4).
#
#   y_t = alpha + sum_c beta_c x_{c,t} [+ delta * impulse_jan2017] + u_t,  t = Jan 2005 - Dec 2022
#   - y: Croatian series deseasonalised with two blocks (hr_deseas_2blocks), percentage
#     points, never standardised.
#   - x: the same item in the 25 countries (benchmark_TOTAL_deseas, benchmark_CP111_deseas),
#     with an intercept; no lags, no constraints, no standardisation.
#   - CP111: January 2017 excluded from the mean of the Januaries (already in the file
#     hr_deseas_2blocks) and an impulse in the pre-period regression, which is 0 in
#     the forecast: exactly as in script 07 (design document: "January 2017 impulse
#     for CP111").
#   - Estimation over the 216 pre-period months; forecast of the 36 months Jan 2023 - Dec 2025.
#   - Month-by-month effect = actual Croatia - OLS forecast.
#   t statistics, p-values and cumulative effects are NOT computed (step 3.5).
#
# Same function as the CV: ols_fc is not rewritten, it is taken from the code of
# script 07 (it is defined inside the loop over the origins and uses o, y, D, Df,
# tf from its closure). The data and transformations for the fictitious date
# (hr_deseas, deseas_ctrl, X_bench) also come from script 07, running only the part
# that precedes the CV loop (like script 12).
#
# Checks, BEFORE the estimates (if one fails the script stops):
#   A. fictitious date: end of the pre-period in December 2019, data treated as at
#      origin 61 of the CV -> the 36 OLS_benchmark forecasts of cv_forecasts.rds, TOTAL and CP111;
#   B. the deseasonalised files used here = transformations of script 07 with the origin
#      in December 2022 (Croatia) and over the whole sample (benchmark);
#   C. golden rule: with the post-period Croatian data (raw and deseasonalised)
#      replaced by random numbers, forecast and coefficients do not change.
#
# Input:  data/processed/croatia/hr_deseas_2blocks.rds
#         data/processed/benchmark/benchmark_{TOTAL,CP111}_deseas.rds
#         data/processed/support/calendar.rds
#         output/phase2_cv/cv_forecasts.rds (check A)
#         R/phase2_cv/07_cv_forecasts.R (functions and raw data, without the loop)
# Output: output/phase3_estimation/benchmark_ols_monthly.csv
#         output/phase3_estimation/benchmark_ols_coefficients.csv
#         output/phase3_estimation/benchmark_ols_summary.csv
#         output/phase3_estimation/checks_17_benchmark_ols.txt
#         output/phase3_estimation/figures/benchmark_ols_TOTAL.png
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

# --- Data, functions and ols_fc of script 07 (without the CV loop) ------------------
# Everything in a separate environment, so as not to overwrite out_dir, read_p, etc.
script07 <- parse("R/phase2_cv/07_cv_forecasts.R", keep.source = FALSE)
is_def <- function(x, name) is.call(x) && identical(x[[1]], as.name("<-")) &&
  identical(x[[2]], as.name(name))
cv_start <- which(sapply(script07, is_def, name = "cv_version"))
stopifnot(length(cv_start) == 1)
s07 <- new.env()
for (x in script07[seq_len(cv_start - 1)]) eval(x, envir = s07)

# the definition of ols_fc, searched for in the body of cv_version
find_def <- function(x, name) {
  if (is_def(x, name)) return(list(x))
  if (is.call(x) || is.expression(x)) return(unlist(lapply(as.list(x), find_def, name = name),
                                                    recursive = FALSE))
  NULL
}
def_ols_fc <- find_def(script07[[cv_start]], "ols_fc")
stopifnot(length(def_ols_fc) == 1)
def_ols_fc <- def_ols_fc[[1]]
# ols_fc with its closure: o (last estimation month), y (months 1..o), D and Df
# (impulse in the estimation and in the forecast), tf (forecast months)
make_ols_fc <- function(o, y, D, Df, tf) {
  eval(def_ols_fc)
  ols_fc
}
# impulse as in script 07: only for CP111, it is 0 in the forecast
impulse <- function(s, o, e, tf) {
  D <- matrix(numeric(0), e, 0)
  if (s == "CP111" && any(s07$imp17[1:o])) D <- cbind(imp17 = as.numeric(s07$imp17[1:e]))
  Df <- D
  if (ncol(D) > 0) Df[tf, ] <- 0
  list(D = D, Df = Df)
}

# OLS benchmark on one series: estimation over months 1..o, forecast of months tf.
# R: predictors (months 1..e), y: Croatian series (only months 1..o are used).
# Returns the ols_fc forecast and, for the report, coefficients and residuals
# of the same regression.
benchmark_ols <- function(s, R, y, o, tf) {
  e  <- nrow(R)
  im <- impulse(s, o, e, tf)
  op <- make_ols_fc(o, y[1:o], im$D, im$Df, tf)
  r  <- op(R)
  X  <- cbind(intercept = 1, R, im$D)[1:o, , drop = FALSE]
  b  <- lm.fit(X, y[1:o])$coefficients
  pred_b <- drop(cbind(1, R, im$Df)[tf, , drop = FALSE] %*% b)   # same forecast from the coefficients
  list(pred = r$pred, res = r$res, b = b, X = X, D = im$D, pred_b = pred_b)
}

series_hr <- c("TOTAL", "CP111")
out_dir <- file.path(path_output, "phase3_estimation")
fig_dir <- file.path(out_dir, "figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- Phase 3 data (deseasonalised files) ---------------------------------------------------
hr  <- read_proc("croatia", "hr_deseas_2blocks.rds")
ben <- list(TOTAL = read_proc("benchmark", "benchmark_TOTAL_deseas.rds"),
            CP111 = read_proc("benchmark", "benchmark_CP111_deseas.rds"))
cal <- read_proc("support", "calendar.rds")
dates <- as.Date(cal$time)
TT  <- length(dates)
T0  <- sum(dates <= last_pre)
tf  <- (T0 + 1):TT
X_b <- lapply(series_hr, function(s) as.matrix(ben[[s]][, paste0(donor_countries, "_", s), with = FALSE]))
names(X_b) <- series_hr
Y   <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
stopifnot(identical(as.Date(hr$time), dates), all(sapply(ben, function(d) identical(as.Date(d$time), dates))),
          T0 == 216, length(tf) == 36, dates[1] == sample_start, dates[T0] == last_pre,
          dates[tf[1]] == treatment_date, dates[TT] == sample_end,
          all(sapply(X_b, ncol) == 25), !anyNA(unlist(Y)), !anyNA(unlist(X_b)),
          identical(s07$dates, dates))

fc_cv <- as.data.table(readRDS(file.path(path_output, "phase2_cv", "cv_forecasts.rds")))[
  method == "OLS_benchmark"]

sink(file.path(out_dir, "checks_17_benchmark_ols.txt"), split = TRUE)
cat("=== Checks of 17_benchmark_ols.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")
halt <- function(msg) { sink(); stop(msg, call. = FALSE) }

# --- A. Fictitious date: end of the pre-period in December 2019 = origin 61 of the CV -------------
o_cv  <- which(dates == as.Date("2019-12-01"))
e_cv  <- o_cv + cv_horizon
tf_cv <- (o_cv + 1):e_cv
cat("A. Fictitious date (end of the pre-period in December 2019 = origin 61 of the CV): OLS_benchmark\n")
cA <- rbindlist(lapply(series_hr, function(s) {
  y  <- s07$hr_deseas(s, o_cv)
  y[-(1:o_cv)] <- NA_real_                                 # no Croatian data after the origin
  r  <- benchmark_ols(s, s07$deseas_ctrl(s07$X_bench[[s]], e_cv), y, o_cv, tf_cv)
  rbindlist(lapply(c("std", "nostd"), function(v) {
    cv <- fc_cv[series == s & version == v & origin == 61][order(h)]
    stopifnot(nrow(cv) == cv_horizon, identical(as.Date(cv$month), dates[tf_cv]))
    data.table(series = s, cv_version = v, impulse = ncol(r$D) > 0, estimation_months = nrow(r$X),
               diff_forecast = max(abs(r$pred - cv$forecast)))
  }))
}))
print(cA, row.names = FALSE, digits = 3)
okA <- all(cA$diff_forecast < 1e-10)
cat("   outcome:", if (okA) "OK (matches the CV)" else "FAILED: the script stops", "\n\n")
if (!okA) halt("Check A (fictitious date) failed: no estimates.")

# --- B. Deseasonalised files = transformations of script 07 ---------------------------------
cat("B. Phase 3 deseasonalised files = transformations of script 07\n")
cB <- rbindlist(lapply(series_hr, function(s) data.table(
  series = s,
  croatia_hr_deseas_origin_dec2022 = max(abs(s07$hr_deseas(s, T0) - Y[[s]])),
  benchmark_deseas_ctrl_2005_2025 = max(abs(s07$deseas_ctrl(s07$X_bench[[s]], TT) - X_b[[s]])))))
print(cB, row.names = FALSE, digits = 3)
okB <- all(cB[, -1] < 1e-10)
cat("   outcome:", if (okB) "OK" else "FAILED: the script stops", "\n\n")
if (!okB) halt("Check B failed: no estimates.")

# --- Estimates ---------------------------------------------------------------------------
est <- lapply(setNames(series_hr, series_hr), function(s) benchmark_ols(s, X_b[[s]], Y[[s]], T0, tf))

# --- C. Golden rule: random Croatian post-period ----------------------------------------------
cat("C. Golden rule: post-period Croatian data replaced by random numbers\n")
set.seed(20230101)
Y_hr_true <- s07$Y_hr
s07$Y_hr[tf, ] <- matrix(rnorm(length(tf) * ncol(s07$Y_hr), sd = 5), length(tf))
cC <- rbindlist(lapply(series_hr, function(s) {
  y_f <- Y[[s]]
  y_f[tf] <- rnorm(length(tf), sd = 5)                     # deseasonalised file with random post-period
  r1 <- benchmark_ols(s, X_b[[s]], y_f, T0, tf)
  y_g <- s07$hr_deseas(s, T0)                              # deseasonalisation recomputed from raw data with random post-period
  r2 <- benchmark_ols(s, X_b[[s]], y_g, T0, tf)
  data.table(series = s,
             diff_forecast_random_deseas = max(abs(r1$pred - est[[s]]$pred)),
             diff_coef_random_deseas = max(abs(r1$b - est[[s]]$b)),
             diff_pre_random_raw = max(abs(y_g[1:T0] - Y[[s]][1:T0])),
             diff_forecast_random_raw = max(abs(r2$pred - est[[s]]$pred)))
}))
s07$Y_hr <- Y_hr_true
print(cC, row.names = FALSE, digits = 3)
okC <- all(cC[, -1] == 0)
cat("   outcome:", if (okC) "OK (identical, difference 0)" else "FAILED: the script stops", "\n\n")
if (!okC) halt("Check C (golden rule) failed: no estimates saved.")

# --- D. Checks on the estimates -----------------------------------------------------------
cat("D. Estimates: full rank, no NA in the 36 post-period months, zero residual in January 2017 (CP111)\n")
i17 <- which(dates == as.Date("2017-01-01"))
cD <- rbindlist(lapply(series_hr, function(s) {
  r <- est[[s]]
  data.table(series = s, estimation_months = nrow(r$X), parameters = ncol(r$X), rank = qr(r$X)$rank,
             coef_NA = sum(is.na(r$b)), forecasts = length(r$pred), NA_post = sum(is.na(r$pred)),
             NA_effect = sum(is.na(Y[[s]][tf] - r$pred)),
             residual_jan2017 = r$res[i17],
             diff_pred_coef = max(abs(r$pred_b - r$pred)))
}))
print(cD, row.names = FALSE, digits = 3)
okD <- all(cD$estimation_months == T0, cD$rank == cD$parameters, cD$coef_NA == 0, cD$forecasts == 36,
           cD$NA_post == 0, cD$NA_effect == 0, abs(cD[series == "CP111", residual_jan2017]) < 1e-10,
           cD$diff_pred_coef < 1e-10)
cat("   outcome:", if (okD) "OK" else "FAILED: the script stops", "\n\n")
if (!okD) halt("Check D failed.")

# --- Pre-period summary ------------------------------------------------------------------
# R^2 and RMSE over the "observed" pre-period months: for CP111 without January 2017,
# which the impulse removes from the estimation (residual 0); for TOTAL all 216 months.
summary_tab <- rbindlist(lapply(series_hr, function(s) {
  r   <- est[[s]]
  obs <- if (ncol(r$D) > 0) setdiff(seq_len(T0), i17) else seq_len(T0)
  u   <- r$res[obs]
  yo  <- Y[[s]][obs]
  n   <- length(obs)
  p   <- ncol(r$X) - ncol(r$D)                             # intercept + 25 countries
  r2  <- 1 - sum(u^2) / sum((yo - mean(yo))^2)
  data.table(series = s, pre_months = T0, impulse_jan2017 = ncol(r$D) > 0, n_obs = n,
             n_parameters = ncol(r$X), r2_pre = r2, r2_adj_pre = 1 - (1 - r2) * (n - 1) / (n - p),
             rmse_pre = sqrt(mean(u^2)), sd_y_pre = sd(yo),
             post_months = length(tf), NA_post = sum(is.na(r$pred)))
}))
cat("Pre-period summary (R^2 and RMSE over the observed months; CP111 without January 2017)\n")
print(summary_tab, row.names = FALSE, digits = 4)
cat("\n")
sink()

# --- Save ------------------------------------------------------------------------------
monthly <- rbindlist(lapply(series_hr, function(s) data.table(
  series = s, month = dates[tf], croatia_actual = Y[[s]][tf], ols_forecast = est[[s]]$pred,
  effect = Y[[s]][tf] - est[[s]]$pred)))
stopifnot(nrow(monthly) == 72, !anyNA(monthly))
num <- c("croatia_actual", "ols_forecast", "effect")
fwrite(copy(monthly)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "benchmark_ols_monthly.csv"))

coef <- rbindlist(lapply(series_hr, function(s) {
  b <- est[[s]]$b
  data.table(series = s, coefficient = sub(paste0("_", s, "$"), "", names(b)), estimate = round(unname(b), 6))
}))
fwrite(coef, file.path(out_dir, "benchmark_ols_coefficients.csv"))

num <- c("r2_pre", "r2_adj_pre", "rmse_pre", "sd_y_pre")
fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "benchmark_ols_summary.csv"))

# --- Figure: TOTAL, actual Croatia against the OLS counterfactual ---------------------------------
# Project figure style (base R, 1600 px, res = 160, colours of 16_bai_ng_figures.R).
# From 2020: in the pre-period the benchmark line is the fitted value (in sample), in the
# post-period the counterfactual (out of sample).
s    <- "TOTAL"
from <- which(dates >= as.Date("2020-01-01"))
fit  <- rep(NA_real_, TT)
fit[1:T0] <- Y[[s]][1:T0] - est[[s]]$res
fit[tf]   <- est[[s]]$pred
png(file.path(fig_dir, "benchmark_ols_TOTAL.png"), width = 1600, height = 800, res = 160)
par(mar = c(4, 4, 3, 1))
yr <- range(c(Y[[s]][from], fit[from]))
yr[2] <- yr[2] + 0.18 * diff(yr)                           # room for the legend
plot(range(dates[from]), yr, type = "n", xlab = "month",
     ylab = "monthly inflation, seasonally adjusted (pp)",
     main = "TOTAL: Croatia vs. OLS benchmark counterfactual (25 countries)")
rect(treatment_date - 15, yr[1] - 1, max(dates) + 15, yr[2] + 1, col = "grey92", border = NA)
abline(h = 0, lty = 3, col = "grey60")
abline(v = treatment_date - 15, lty = 2, col = "grey40")
lines(dates[from], Y[[s]][from], type = "o", pch = 16, cex = 0.5, col = "#1f5fa8", lwd = 1.5)
pre_from <- from[from <= T0]
lines(dates[pre_from], fit[pre_from], col = "#c0392b", lwd = 1.2, lty = 3)
lines(dates[tf], fit[tf], col = "#c0392b", lwd = 1.8, lty = 2)
legend("topleft", c("Croatia, actual", "OLS benchmark: in-sample fit (pre)",
                    "OLS benchmark: counterfactual (post, Jan 2023 - Dec 2025)"),
       col = c("#1f5fa8", "#c0392b", "#c0392b"), lwd = c(1.5, 1.2, 1.8), lty = c(1, 3, 2),
       pch = c(16, NA, NA), bty = "n", cex = 0.85)
invisible(dev.off())

cat("Written benchmark_ols_{monthly,coefficients,summary}.csv, checks_17_benchmark_ols.txt,",
    "figures/benchmark_ols_TOTAL.png in", out_dir, "\n")
