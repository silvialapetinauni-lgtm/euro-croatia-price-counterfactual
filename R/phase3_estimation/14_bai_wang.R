# =====================================================================
# 14_bai_wang.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.1: Bai and Wang (2026) on the divisions, k = 2 (design
# document, Sec. 9.1, 9.2, 9.5, 9.8, 9.9; choices in docs/pre_registered_choices.md,
# sections 5 and 6, tag pre-registration-2026-10-28).
#
#   1. PCA on the controls (divisions, deseasonalised file, k = 2) over Jan 2005 - Dec 2025.
#   2. OLS of Croatia on (1, f_t) in the pre-period (up to Dec 2022): a(0), lambda(0)
#      (for CP111 also the January 2017 impulse).
#   3. OLS of Croatia on (1, f_t) in the post-period (Jan 2023 - Dec 2025): a(1), lambda(1).
#   4. tau*_t = [a(1) - a(0)] + [lambda(1) - lambda(0)]' f_t, month by month.
#   5. 95% interval (Proposition 1, App. A.2 of the paper):
#      V_t = c_t' (S0 + S1) c_t + dl' Var(f_t) dl, S_d Newey-West HAC sandwich
#      (Bartlett, L = floor(4 (T/100)^(2/9)), no degrees-of-freedom correction),
#      Var(f_t) = (1/N) Q^-1 S_t Q^-1 with Q from the estimated loadings.
#   6. Average effect over the 36 post-period months with its variance (our addition).
#   7. t test on a(1) - a(0) = 0 and classical Chow F test for a break in Jan 2023.
#   8. Decomposition of tau*_t: part from the intercept and part from the loadings.
#   9. Intercept-only version (our addition): a single regression 2005-2025
#      of y on (1, f_t, post dummy), HAC over 252 months.
#   Steps 1-9 on TOTAL, std version (main) and nostd (comparison).
#   Impact test (robustness for step 3.2, std only, TOTAL and CP111):
#      counterfactual y(0) = a(0) + lambda(0)' f in January 2023, effect
#      observed - predicted, t with the h = 1 RMSE of the Bai and Wang CV and
#      empirical p-value (1 + #{|e| >= |effect|}) / (n + 1) on its errors.
#   Robustness in the appendix: k = 1 (Ahn and Horenstein), point estimates only.
#   The cumulative effect at December 2023 or 2025 is NOT computed (FarmTreat only).
#
# Check with the fictitious date, BEFORE the estimates: with the end of the pre-period
# in December 2019 and the data treated as at origin 61 of the CV (controls
# deseasonalised and standardised over 2005-2022, PCA on those 216 months, Croatian
# means up to December 2019), the same functions must recover the 36 Bai and Wang
# pre forecasts of the CV and their a(0), lambda(0). If they do not match, the
# script stops.
#
# Input:  data/processed/controls_divisions/controls_divisions_deseas_{std,nostd}.rds
#         data/processed/croatia/hr_deseas_2blocks.rds
#         data/processed/support/calendar.rds
#         output/phase2_cv/cv_forecasts.rds, output/phase2_cv/cv_rmse.csv
#         for the check: *_raw_inflation.rds
# Output: output/phase3_estimation/bai_wang_monthly.csv     (tau*_t, intervals, decomposition)
#         output/phase3_estimation/bai_wang_summary.csv     (average effect, tests, intercept only, impact, k = 1)
#         output/phase3_estimation/bai_wang_coefficients.csv
#         output/phase3_estimation/checks_14_bai_wang.txt
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase3_estimation")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
z95 <- qnorm(0.975)

# --- Functions --------------------------------------------------------------------
# Newey and West (1994) lag, for each regression (pre_registered_choices.md, section 6.1)
lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))

# HAC sandwich of the OLS coefficients: (X'X)^-1 S (X'X)^-1, Bartlett kernel,
# no degrees-of-freedom correction
hac_vcov <- function(X, u, L = lag_nw(nrow(X))) {
  g <- X * u
  S <- crossprod(g)
  for (l in seq_len(L)) {
    G <- crossprod(g[-(1:l), , drop = FALSE], g[1:(nrow(g) - l), , drop = FALSE])
    S <- S + (1 - l / (L + 1)) * (G + t(G))
  }
  B <- solve(crossprod(X))
  B %*% S %*% B
}
# Long-run variance (Bartlett) of a zero-mean series
lrv_nw <- function(u, L = lag_nw(length(u))) {
  n <- length(u)
  v <- sum(u^2) / n
  for (l in seq_len(L)) v <- v + 2 * (1 - l / (L + 1)) * sum(u[-(1:l)] * u[1:(n - l)]) / n
  v
}

# PCA of the controls with F'F / T = I (as in the CV): Z ~ F L', idiosyncratic residuals E
pca_bw <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  F  <- sv$u[, 1:k, drop = FALSE] * sqrt(nrow(Z))
  L  <- sv$v[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], k) / sqrt(nrow(Z))
  list(F = F, L = L, E = Z - F %*% t(L))
}

ols <- function(X, y) {
  b <- drop(solve(crossprod(X), crossprod(X, y)))
  list(b = b, u = drop(y - X %*% b))
}

# Regression of one regime: y on (1, f_t[, D]) over the months idx. Returns the
# coefficients (a, lambda) and their HAC, without the impulse if any.
regime <- function(F, y, idx, D = NULL) {
  X <- cbind(1, F[idx, , drop = FALSE])
  if (!is.null(D)) X <- cbind(X, D[idx, , drop = FALSE])
  r <- ols(X, y[idx])
  q <- ncol(F) + 1
  list(b = r$b[1:q], V = hac_vcov(X, r$u)[1:q, 1:q, drop = FALSE], u = r$u, n = length(idx),
       L = lag_nw(length(idx)), b_all = r$b)
}

# Counterfactual y(0) = a(0) + lambda(0)' f_t over the months idx
counterfactual <- function(F, r0, idx) drop(cbind(1, F[idx, , drop = FALSE]) %*% r0$b)

# Var(f_t) of Proposition 1 (App. A.2): (1/N) Q^-1 S_t Q^-1, for each month of idx
factor_var <- function(p, idx) {
  N  <- nrow(p$L)
  Qi <- solve(crossprod(p$L) / N)
  lapply(idx, function(t) Qi %*% (crossprod(p$L, p$L * p$E[t, ]^2) / N) %*% Qi / N)
}

# Full Bai and Wang on one series: steps 2-9
bai_wang <- function(p, y, pre, post, D = NULL) {
  F  <- p$F
  r0 <- regime(F, y, pre, D)
  r1 <- regime(F, y, post)
  db <- r1$b - r0$b
  C  <- cbind(1, F[post, , drop = FALSE])
  dl <- db[-1]
  Vf <- vapply(factor_var(p, post), function(V) drop(t(dl) %*% V %*% dl), numeric(1))
  Vr <- rowSums((C %*% (r0$V + r1$V)) * C)
  monthly <- data.table(
    t = post, observed = y[post], counterfactual_pre = counterfactual(F, r0, post),
    tau_star = drop(C %*% db), intercept_part = db[1],
    loadings_part = drop(F[post, , drop = FALSE] %*% dl), v_reg = Vr, v_f = Vf)
  monthly[, se := sqrt(v_reg + v_f)]
  monthly[, `:=`(ci_low = tau_star - z95 * se, ci_high = tau_star + z95 * se)]

  # average effect over the 36 months
  cb <- colMeans(C)
  avg <- list(estimate = sum(cb * db), v_reg = drop(t(cb) %*% (r0$V + r1$V) %*% cb),
              v_f = sum(Vf) / length(post)^2,
              # exact properties (pre_registered_choices.md, section 6.2)
              chk_i = abs(sum(cb * db) - mean(y[post] - counterfactual(F, r0, post))),
              chk_ii = abs(drop(t(cb) %*% r1$V %*% cb) - lrv_nw(r1$u, r1$L) / length(post)))

  # t test on a(1) - a(0)
  se_a <- sqrt(r0$V[1, 1] + r1$V[1, 1])

  # classical Chow F test for a break at the start of the post-period (y on (1, f_t), same months)
  idx <- c(pre, post)
  q   <- ncol(F) + 1
  rss_r <- sum(ols(cbind(1, F[idx, , drop = FALSE]), y[idx])$u^2)
  rss_u <- sum(r0$u^2) + sum(r1$u^2)
  df2 <- length(idx) - 2 * q
  Fch <- ((rss_r - rss_u) / q) / (rss_u / df2)

  # intercept only: y on (1, f_t, post dummy) over all months, common lambda
  dpost <- as.numeric(idx %in% post)
  Xs <- cbind(1, F[idx, , drop = FALSE], post = dpost)
  if (!is.null(D)) Xs <- cbind(Xs, D[idx, , drop = FALSE])
  rs <- ols(Xs, y[idx])
  Ls <- lag_nw(length(idx))
  Vs <- hac_vcov(Xs, rs$u, Ls)

  list(r0 = r0, r1 = r1, monthly = monthly, avg = avg,
       diff_a = list(estimate = db[1], se = se_a),
       chow = list(F = Fch, df1 = q, df2 = df2, p = pf(Fch, q, df2, lower.tail = FALSE)),
       intercept_only = list(estimate = unname(rs$b["post"]), se = sqrt(Vs["post", "post"]), L = Ls,
                             n = length(idx)))
}

# --- Data -------------------------------------------------------------------------------
ctrl <- list(std   = read_proc("controls_divisions", "controls_divisions_deseas_std.rds"),
             nostd = read_proc("controls_divisions", "controls_divisions_deseas_nostd.rds"))
dates <- as.Date(ctrl$nostd$time)
hr    <- read_proc("croatia", "hr_deseas_2blocks.rds")
cal   <- read_proc("support", "calendar.rds")
stopifnot(identical(as.Date(ctrl$std$time), dates), identical(as.Date(hr$time), dates),
          identical(as.Date(cal$time), dates), dates[1] == sample_start, max(dates) == sample_end,
          ncol(ctrl$nostd) - 1 == 325, !anyNA(hr))
X_ctrl <- as.matrix(ctrl$nostd[, -1])
Z <- list(std = scale(X_ctrl), nostd = scale(X_ctrl, scale = FALSE))
stopifnot(max(abs(Z$std - as.matrix(ctrl$std[, -1]))) < 1e-10)

pre  <- which(dates <= last_pre)
post <- which(dates >= treatment_date & dates <= sample_end)
stopifnot(length(pre) == 216, length(post) == 36, dates[post[1]] == as.Date("2023-01-01"))
imp17 <- cbind(imp17 = as.numeric(cal$impulse_CP111_2017 == 1))
stopifnot(sum(imp17) == 1, dates[imp17[, 1] == 1] == as.Date("2017-01-01"))
y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
D_of <- list(TOTAL = NULL, CP111 = imp17)
k <- k_bai_wang
stopifnot(lag_nw(216) == 4, lag_nw(36) == 3, lag_nw(252) == 4)

fc_cv <- as.data.table(readRDS(file.path(path_output, "phase2_cv", "cv_forecasts.rds")))[method == "BaiWang_pre"]

sink(file.path(out_dir, "checks_14_bai_wang.txt"), split = TRUE)
cat("=== Checks of 14_bai_wang.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- 0. Check with the fictitious date: end of the pre-period in December 2019 ----------------
# Data treated as at origin 61 of the CV (see 13_rho_diagnostics.R); same
# functions pca_bw, regime, counterfactual as the actual estimate.
o_cv <- which(dates == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
raw <- read_proc("controls_divisions", "controls_divisions_raw_inflation.rds")
stopifnot(identical(names(raw), names(ctrl$nostd)), identical(as.Date(raw$time), dates))
month <- as.integer(format(dates, "%m"))
deseas_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  for (mm in 1:12) {
    sel <- month[1:e] == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
Xc <- deseas_ctrl(as.matrix(raw[, -1]), e_cv)
hr_r <- read_proc("croatia", "hr_raw_inflation.rds")
hr_r <- hr_r[as.Date(time) <= as.Date("2019-12-01")]      # only up to the fictitious end of the pre-period
stopifnot(nrow(hr_r) == o_cv)
year_r  <- as.integer(format(as.Date(hr_r$time), "%Y"))
month_r <- as.integer(format(as.Date(hr_r$time), "%m"))
hr_deseas_cv <- function(s) {
  y <- hr_r[[paste0("HR_", s)]]
  est <- if (s == "CP111") imp17[1:o_cv, 1] == 0 else rep(TRUE, length(y))
  block <- ifelse(year_r <= 2012, 1L, 2L)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- block == b & month_r == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  out
}
cat("0. Fictitious date (end of the pre-period in December 2019 = origin 61 of the CV): Bai and Wang pre\n")
c0 <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v) {
  pc <- pca_bw(scale(Xc, center = TRUE, scale = v == "std"), k)
  y  <- c(hr_deseas_cv(s), rep(NA_real_, cv_horizon))    # no Croatian data after the origin
  D  <- if (s == "CP111") imp17[1:e_cv, , drop = FALSE] else NULL
  r0 <- regime(pc$F, y, 1:o_cv, D)
  tf <- (o_cv + 1):e_cv
  cf <- counterfactual(pc$F, r0, tf)
  cv <- fc_cv[series == s & version == v & origin_date == as.Date("2019-12-01")][order(h)]
  stopifnot(nrow(cv) == cv_horizon, identical(as.Date(cv$month), dates[tf]))
  # a(0), lambda(0) of the CV: its 36 forecasts are exactly linear in (1, f_t)
  bcv <- ols(cbind(1, pc$F[tf, , drop = FALSE]), cv$forecast)
  data.table(series = s, version = v, diff_counterfactual = max(abs(cf - cv$forecast)),
             diff_coefficients = max(abs(r0$b - bcv$b)), cv_residual = max(abs(bcv$u)))
}))))
print(c0, row.names = FALSE, digits = 3)
ok0 <- all(c0$diff_counterfactual < 1e-10) && all(c0$diff_coefficients < 1e-10) && all(c0$cv_residual < 1e-10)
cat("   outcome:", if (ok0) "OK (matches the CV)" else "FAILED: the script stops", "\n\n")
if (!ok0) { sink(); stop("Check with the fictitious date failed: no estimates.") }

# --- 1-9. Estimates on TOTAL, std and nostd -----------------------------------------------------
pca <- lapply(Z, pca_bw, k = k)
est <- lapply(c(std = "std", nostd = "nostd"), function(v) bai_wang(pca[[v]], y_hr$TOTAL, pre, post))

cat("1. Exact properties of the average effect (TOTAL)\n")
c1 <- rbindlist(lapply(names(est), function(v) data.table(
  version = v, i_mean_observed_minus_counterfactual = est[[v]]$avg$chk_i,
  ii_lrv_post_residuals = est[[v]]$avg$chk_ii)))
print(c1, row.names = FALSE, digits = 3)
ok1 <- all(c1[, -1] < 1e-10)
cat("   outcome:", if (ok1) "OK" else "FAILED", "\n\n")

cat("2. HAC lags: pre", lag_nw(length(pre)), "- post", lag_nw(length(post)),
    "- full sample", lag_nw(length(pre) + length(post)), "(expected 4, 3, 4)\n\n")

cat("3. Decomposition: tau* = intercept part + loadings part\n")
d3 <- max(sapply(est, function(s) s$monthly[, max(abs(tau_star - intercept_part - loadings_part))]))
cat("   maximum difference:", format(d3, digits = 3), "\n\n")
ok3 <- d3 < 1e-12

cat("4. Var(f_t): Q from the estimated loadings; with F'F/T = I, Q = diag(eigenvalues)/N\n")
d4 <- max(sapply(names(pca), function(v) {
  Lm <- pca[[v]]$L
  Q  <- crossprod(Lm) / nrow(Lm)
  max(abs(Q - diag(diag(Q))))
}))
cat("   maximum off-diagonal of Q:", format(d4, digits = 3), "\n\n")

# --- Impact test (std only, TOTAL and CP111) -------------------------------------------------
cv_rmse <- fread(file.path(path_output, "phase2_cv", "cv_rmse.csv"))[method == "BaiWang_pre" & version == "std" & h == 1]
impact <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) {
  r0 <- regime(pca$std$F, y_hr[[s]], pre, D_of[[s]])
  t1 <- post[1]
  y0 <- counterfactual(pca$std$F, r0, t1)
  eff <- y_hr[[s]][t1] - y0
  e <- fc_cv[series == s & version == "std" & h == 1]
  if (s == "CP111") e <- e[month != as.Date("2017-01-01")]     # without the window containing January 2017
  e <- e[, actual - forecast]
  rmse <- sqrt(mean(e^2))
  stopifnot(length(e) == if (s == "TOTAL") 61 else 60,
            abs(rmse - cv_rmse[series == s, rmse]) < 1e-5)
  data.table(series = s, observed = y_hr[[s]][t1], counterfactual = y0, effect = eff,
             cv_rmse_h1 = rmse, n_cv_errors = length(e), threshold = z95 * rmse, t = eff / rmse,
             p_empirical = (1 + sum(abs(e) >= abs(eff))) / (length(e) + 1))
}))

# --- Robustness: k = 1, point estimates only -------------------------------------------
k1 <- rbindlist(lapply(c("std", "nostd"), function(v) {
  s1 <- bai_wang(pca_bw(Z[[v]], 1), y_hr$TOTAL, pre, post)
  data.table(version = v, avg_effect = s1$avg$estimate, diff_intercept = s1$diff_a$estimate)
}))

# --- Save ------------------------------------------------------------------------------------
monthly <- rbindlist(lapply(names(est), function(v)
  data.table(series = "TOTAL", version = v, k = k, month = dates[est[[v]]$monthly$t],
             est[[v]]$monthly[, -"t"])))
num <- setdiff(names(monthly), c("series", "version", "k", "month"))
fwrite(copy(monthly)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "bai_wang_monthly.csv"))

coef <- rbindlist(lapply(names(est), function(v) rbindlist(lapply(0:1, function(d) {
  r <- est[[v]][[paste0("r", d)]]
  data.table(series = "TOTAL", version = v, regime = c("pre", "post")[d + 1], months = r$n, hac_lag = r$L,
             coefficient = c("a", paste0("lambda_", seq_len(k))), estimate = r$b, se_hac = sqrt(diag(r$V)))
}))))
fwrite(copy(coef)[, `:=`(estimate = round(estimate, 6), se_hac = round(se_hac, 6))],
       file.path(out_dir, "bai_wang_coefficients.csv"))

row <- function(version, quantity, estimate, se = NA_real_, statistic = NA_real_, p = NA_real_,
                series = "TOTAL", note = "") {
  data.table(series = series, version = version, quantity = quantity, estimate = estimate, se = se,
             ci_low = estimate - z95 * se, ci_high = estimate + z95 * se, statistic = statistic,
             p_value = p, note = note)
}
summary_tab <- rbindlist(c(
  lapply(names(est), function(v) {
    s <- est[[v]]; m <- s$avg
    se_m <- sqrt(m$v_reg + m$v_f)
    rbind(
      row(v, "avg_effect_36_months", m$estimate, se_m, m$estimate / se_m, 2 * pnorm(-abs(m$estimate / se_m)),
          note = sprintf("var_reg = %.6g; var_f = %.6g", m$v_reg, m$v_f)),
      row(v, "diff_intercept_a1_minus_a0", s$diff_a$estimate, s$diff_a$se, s$diff_a$estimate / s$diff_a$se,
          2 * pnorm(-abs(s$diff_a$estimate / s$diff_a$se)), note = "t test"),
      row(v, "chow_F_jan2023", NA_real_, statistic = s$chow$F, p = s$chow$p,
          note = sprintf("classical F, df = (%d, %d)", s$chow$df1, s$chow$df2)),
      row(v, "intercept_only_post_dummy", s$intercept_only$estimate, s$intercept_only$se,
          s$intercept_only$estimate / s$intercept_only$se,
          2 * pnorm(-abs(s$intercept_only$estimate / s$intercept_only$se)),
          note = sprintf("single regression, %d months, HAC L = %d", s$intercept_only$n, s$intercept_only$L)))
  }),
  lapply(seq_len(nrow(impact)), function(i) with(impact[i], row(
    "std", "impact_jan2023", effect, statistic = t, p = p_empirical, series = series,
    note = sprintf("observed %.4f; counterfactual %.4f; CV RMSE h=1 %.4f (%d errors); threshold %.4f; empirical p",
                   observed, counterfactual, cv_rmse_h1, n_cv_errors, threshold)))),
  lapply(seq_len(nrow(k1)), function(i) with(k1[i], rbind(
    row(version, "k1_avg_effect_36_months", avg_effect, note = "robustness k = 1, point estimate only"),
    row(version, "k1_diff_intercept_a1_minus_a0", diff_intercept, note = "robustness k = 1, point estimate only"))))))
num <- c("estimate", "se", "ci_low", "ci_high", "statistic", "p_value")
fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "bai_wang_summary.csv"))

cat("Summary: 0 =", ok0, "| 1 =", ok1, "| 3 =", ok3, "\n")
sink()
stopifnot(ok1, ok3)
cat("\nWritten bai_wang_monthly.csv, bai_wang_summary.csv, bai_wang_coefficients.csv in", out_dir, "\n")
