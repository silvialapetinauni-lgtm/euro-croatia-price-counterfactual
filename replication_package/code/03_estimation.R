# =============================================================================
# 03_estimation.R
# Estimates on Croatia: Bai-Wang, Bai-Ng, benchmark OLS, FarmTreat, the three
# summary numbers and the step-or-ramp figure.
# Pre-treatment: Jan 2005 - Dec 2022 (216 months); post: Jan 2023 - Dec 2025 (36).
# Run from the root of the replication package:  Rscript code/03_estimation.R
# =============================================================================

source("code/00_setup.R")

# -----------------------------------------------------------------------------
# Rotation condition of Bai-Ng, computed before any estimate on Croatia.
# Tall PCA: controls only (division panel), Jan 2005 - Dec 2025. Wide PCA:
# controls and the Croatian series, Jan 2005 - Dec 2022 (Croatia treated as in
# the CV). k = 2. Canonical correlations rho_1 >= rho_2 between the two tall
# and the two wide factors on the pre-treatment months, and uncentred R2 of the
# rotation by factor. Rule fixed in advance: Bai-Ng is used in the main text
# only if rho_2 >= 1 / sqrt(2) (TOTAL, standardised version).
# Check: with the pre-treatment period ending in Dec 2019 (tall block up to Dec
# 2022, as the last CV origin) the same function reproduces the CV diagnostics.
# Output: output/estimation/rotation_diagnostics.csv
# -----------------------------------------------------------------------------
step_rotation <- function() {
  out_dir <- file.path(path_output, "estimation")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  threshold <- 1 / sqrt(2)
  k <- k_divisions

  pca_fl <- function(Z, k) {
    sv <- svd(Z, nu = k, nv = k)
    list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
  }
  rotation <- function(Zt, y, standardise, skip = integer(0)) {
    o   <- length(y)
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

  # Actual estimate: tall 2005-2025, wide 2005-2022 (Croatian data cut at Dec 2022)
  ctrl <- read_processed("controls_divisions_nostd")
  dates <- as.Date(ctrl$time)
  X_tall <- as.matrix(ctrl[, -1])
  Z_tall <- list(std = scale(X_tall), nostd = scale(X_tall, scale = FALSE))
  stopifnot(max(abs(Z_tall$std - as.matrix(read_processed("controls_divisions_std")[, -1]))) < 1e-10)
  hr <- read_processed("hr_deseasonalised")[as.Date(time) <= last_pre]
  stopifnot(nrow(hr) == 216)
  vat_month <- which(as.Date(hr$time) == as.Date("2017-01-01"))
  est <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v)
    data.table(series = s, version = v,
               rotation(Z_tall[[v]], hr[[paste0("HR_", s)]], v == "std",
                        if (s == "CP111") vat_month else integer(0)))))))
  est[, `:=`(sample = "tall 2005-2025, wide 2005-2022", tall_months = nrow(X_tall))]
  est[, role := fifelse(series == "TOTAL" & version == "std", "rule", "descriptive")]
  est[, outcome := fifelse(role == "rule", fifelse(rho2 >= threshold, "rho2 >= 0.71: Bai-Ng in the main text",
                                                   "rho2 < 0.71: Bai-Ng in the appendix"), "")]

  # Check at the last CV origin (Dec 2019)
  o_cv <- which(dates == as.Date("2019-12-01"))
  e_cv <- o_cv + cv_horizon
  month <- as.integer(format(dates, "%m"))
  Xc <- as.matrix(read_processed("controls_divisions_raw")[, -1])[1:e_cv, ]
  for (mm in 1:12) {
    sel <- month[1:e_cv] == mm
    Xc[sel, ] <- sweep(Xc[sel, , drop = FALSE], 2, colMeans(Xc[sel, , drop = FALSE]))
  }
  hr_raw <- read_processed("hr_inflation_raw")[as.Date(time) <= as.Date("2019-12-01")]
  year_r  <- as.integer(format(as.Date(hr_raw$time), "%Y"))
  month_r <- as.integer(format(as.Date(hr_raw$time), "%m"))
  vat_r   <- as.Date(hr_raw$time) == as.Date("2017-01-01")
  hr_deseason_cv <- function(s) {
    y <- hr_raw[[paste0("HR_", s)]]
    use <- if (s == "CP111") !vat_r else rep(TRUE, length(y))
    block <- ifelse(year_r <= 2012, 1L, 2L)
    out <- y
    for (b in 1:2) for (m in 1:12) {
      sel <- block == b & month_r == m
      out[sel] <- y[sel] - mean(y[sel & use])
    }
    out
  }
  chk <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v)
    data.table(series = s, version = v,
               rotation(scale(Xc, center = TRUE, scale = v == "std"), hr_deseason_cv(s), v == "std",
                        if (s == "CP111") which(vat_r) else integer(0)))))))
  cv <- fread(file.path(path_output, "cv", "cv_bai_ng_rotation.csv"))[as.Date(origin_date) == as.Date("2019-12-01")]
  cmp <- merge(chk, cv[, .(series, version, cv_rho1 = cc1, cv_rho2 = cc2, cv_r2_f1 = r2_f1, cv_r2_f2 = r2_f2)],
               by = c("series", "version"))
  max_diff <- cmp[, max(abs(c(rho1 - cv_rho1, rho2 - cv_rho2, r2_f1 - cv_r2_f1, r2_f2 - cv_r2_f2)))]
  chk[, `:=`(sample = "check: tall 2005-2022, wide 2005-2019 (last CV origin)", tall_months = e_cv,
             role = "check", outcome = "")]

  res <- rbind(est, chk)
  setcolorder(res, c("sample", "series", "version", "role", "rho1", "rho2", "r2_f1", "r2_f2",
                     "tall_months", "pre_months", "outcome"))
  num <- c("rho1", "rho2", "r2_f1", "r2_f2")
  fwrite(copy(res)[, (num) := lapply(.SD, round, 4), .SDcols = num], file.path(out_dir, "rotation_diagnostics.csv"))
  print(est[, .(series, version, role, rho1, rho2, r2_f1, r2_f2, outcome)], digits = 3)
  cat("Check against the CV (Dec 2019 origin): max difference", format(max_diff, digits = 3), "\n")
  stopifnot(nrow(cmp) == 4, max_diff < 1e-8)
}

# -----------------------------------------------------------------------------
# Bai and Wang (2026), division panel, k = 2.
#   1. PCA of the controls (division panel) on Jan 2005 - Dec 2025.
#   2. OLS of Croatia on (1, f_t) in the pre-treatment period: a(0), lambda(0)
#      (CP111 also with the January 2017 impulse).
#   3. OLS of Croatia on (1, f_t) in the post-treatment period: a(1), lambda(1).
#   4. Systematic effect tau*_t = [a(1) - a(0)] + [lambda(1) - lambda(0)]' f_t.
#   5. 95% interval month by month (Proposition 1 and Appendix A.2 of the
#      paper): V_t = c_t' (S0 + S1) c_t + dl' Var(f_t) dl, S_d HAC sandwich of
#      Newey and West (Bartlett, L = floor(4 (T/100)^(2/9)), no degrees-of-
#      freedom correction), Var(f_t) = (1/N) Q^-1 S_t Q^-1 with Q from the
#      estimated loadings.
#   6. Average effect over the 36 post months with its variance.
#   7. t test of a(1) - a(0) = 0 and classical Chow F test for a break in Jan 2023.
#   8. Decomposition of tau*_t into the constant part and the loadings part.
#   9. Constant-only version (robustness for the short post period): one
#      regression over 2005-2025 of y on (1, f_t, post dummy), HAC on 252 months.
# Steps 1-9 on TOTAL, standardised (main) and non-standardised (comparison).
# Impact test (robustness of the FarmTreat test, standardised, TOTAL and CP111):
# counterfactual a(0) + lambda(0)' f in Jan 2023; t with the CV RMSE at h = 1
# of Bai-Wang and empirical p-value (1 + #{|e| >= |effect|}) / (n + 1).
# Robustness: k = 1, point estimates only.
# Check, before the estimates: with the pre-treatment period ending in Dec 2019
# and the data treated as at the last CV origin, the same functions reproduce
# the 36 CV forecasts of Bai-Wang.
# Output: output/estimation/bai_wang_{monthly,summary,coefficients,impact_test}.csv,
#         checks_bai_wang.txt
# -----------------------------------------------------------------------------
step_bai_wang <- function() {
  out_dir <- file.path(path_output, "estimation")
  z95 <- qnorm(0.975)

  lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))
  # HAC sandwich (X'X)^-1 S (X'X)^-1, Bartlett kernel, no degrees-of-freedom correction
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
  # PCA of the controls with F'F / T = I: Z ~ F L', idiosyncratic residuals E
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
  # Regression in one regime: y on (1, f_t[, D]) on months idx; coefficients
  # (a, lambda) and their HAC variance, without the impulse
  regime <- function(F, y, idx, D = NULL) {
    X <- cbind(1, F[idx, , drop = FALSE])
    if (!is.null(D)) X <- cbind(X, D[idx, , drop = FALSE])
    r <- ols(X, y[idx])
    q <- ncol(F) + 1
    list(b = r$b[1:q], V = hac_vcov(X, r$u)[1:q, 1:q, drop = FALSE], u = r$u, n = length(idx),
         L = lag_nw(length(idx)), b_all = r$b)
  }
  counterfactual <- function(F, r0, idx) drop(cbind(1, F[idx, , drop = FALSE]) %*% r0$b)
  # Var(f_t) of Proposition 1: (1/N) Q^-1 S_t Q^-1, for each month in idx
  var_factors <- function(p, idx) {
    N  <- nrow(p$L)
    Qi <- solve(crossprod(p$L) / N)
    lapply(idx, function(t) Qi %*% (crossprod(p$L, p$L * p$E[t, ]^2) / N) %*% Qi / N)
  }
  bai_wang <- function(p, y, pre, post, D = NULL) {
    F  <- p$F
    r0 <- regime(F, y, pre, D)
    r1 <- regime(F, y, post)
    db <- r1$b - r0$b
    C  <- cbind(1, F[post, , drop = FALSE])
    dl <- db[-1]
    Vf <- vapply(var_factors(p, post), function(V) drop(t(dl) %*% V %*% dl), numeric(1))
    Vr <- rowSums((C %*% (r0$V + r1$V)) * C)
    monthly <- data.table(
      t = post, observed = y[post], counterfactual_pre = counterfactual(F, r0, post),
      tau_star = drop(C %*% db), constant_part = db[1],
      loadings_part = drop(F[post, , drop = FALSE] %*% dl), v_reg = Vr, v_f = Vf)
    monthly[, se := sqrt(v_reg + v_f)]
    monthly[, `:=`(ci_low = tau_star - z95 * se, ci_high = tau_star + z95 * se)]
    cb <- colMeans(C)
    avg <- list(estimate = sum(cb * db), v_reg = drop(t(cb) %*% (r0$V + r1$V) %*% cb),
                v_f = sum(Vf) / length(post)^2,
                check_i = abs(sum(cb * db) - mean(y[post] - counterfactual(F, r0, post))),
                check_ii = abs(drop(t(cb) %*% r1$V %*% cb) - lrv_nw(r1$u, r1$L) / length(post)))
    se_a <- sqrt(r0$V[1, 1] + r1$V[1, 1])
    idx <- c(pre, post)
    q   <- ncol(F) + 1
    rss_r <- sum(ols(cbind(1, F[idx, , drop = FALSE]), y[idx])$u^2)
    rss_u <- sum(r0$u^2) + sum(r1$u^2)
    df2 <- length(idx) - 2 * q
    Fch <- ((rss_r - rss_u) / q) / (rss_u / df2)
    dpost <- as.numeric(idx %in% post)
    Xs <- cbind(1, F[idx, , drop = FALSE], post = dpost)
    if (!is.null(D)) Xs <- cbind(Xs, D[idx, , drop = FALSE])
    rs <- ols(Xs, y[idx])
    Ls <- lag_nw(length(idx))
    Vs <- hac_vcov(Xs, rs$u, Ls)
    list(r0 = r0, r1 = r1, monthly = monthly, average = avg,
         diff_a = list(estimate = db[1], se = se_a),
         chow = list(F = Fch, df1 = q, df2 = df2, p = pf(Fch, q, df2, lower.tail = FALSE)),
         constant_only = list(estimate = unname(rs$b["post"]), se = sqrt(Vs["post", "post"]), L = Ls,
                              n = length(idx)))
  }

  ctrl <- list(std = read_processed("controls_divisions_std"), nostd = read_processed("controls_divisions_nostd"))
  dates <- as.Date(ctrl$nostd$time)
  hr  <- read_processed("hr_deseasonalised")
  cal <- read_processed("calendar")
  stopifnot(identical(as.Date(hr$time), dates), ncol(ctrl$nostd) - 1 == 325)
  X_ctrl <- as.matrix(ctrl$nostd[, -1])
  Z <- list(std = scale(X_ctrl), nostd = scale(X_ctrl, scale = FALSE))
  pre  <- which(dates <= last_pre)
  post <- which(dates >= treatment_date & dates <= sample_end)
  stopifnot(length(pre) == 216, length(post) == 36, lag_nw(216) == 4, lag_nw(36) == 3, lag_nw(252) == 4)
  vat17 <- cbind(vat17 = as.numeric(cal$impulse_CP111_2017 == 1))
  y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
  D_of <- list(TOTAL = NULL, CP111 = vat17)
  k <- k_divisions
  cv_fc <- as.data.table(readRDS(file.path(path_output, "cv", "cv_forecasts.rds")))[method == "BaiWang_pre"]

  sink(file.path(out_dir, "checks_bai_wang.txt"), split = TRUE)
  # 0. Pre-treatment period ending in Dec 2019, data as at the last CV origin
  o_cv <- which(dates == as.Date("2019-12-01"))
  e_cv <- o_cv + cv_horizon
  month <- as.integer(format(dates, "%m"))
  Xc <- as.matrix(read_processed("controls_divisions_raw")[, -1])[1:e_cv, ]
  for (mm in 1:12) {
    sel <- month[1:e_cv] == mm
    Xc[sel, ] <- sweep(Xc[sel, , drop = FALSE], 2, colMeans(Xc[sel, , drop = FALSE]))
  }
  hr_raw <- read_processed("hr_inflation_raw")[as.Date(time) <= as.Date("2019-12-01")]
  year_r  <- as.integer(format(as.Date(hr_raw$time), "%Y"))
  month_r <- as.integer(format(as.Date(hr_raw$time), "%m"))
  hr_deseason_cv <- function(s) {
    y <- hr_raw[[paste0("HR_", s)]]
    use <- if (s == "CP111") vat17[1:o_cv, 1] == 0 else rep(TRUE, length(y))
    block <- ifelse(year_r <= 2012, 1L, 2L)
    out <- y
    for (b in 1:2) for (m in 1:12) {
      sel <- block == b & month_r == m
      out[sel] <- y[sel] - mean(y[sel & use])
    }
    out
  }
  c0 <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v) {
    pc <- pca_bw(scale(Xc, center = TRUE, scale = v == "std"), k)
    y  <- c(hr_deseason_cv(s), rep(NA_real_, cv_horizon))
    D  <- if (s == "CP111") vat17[1:e_cv, , drop = FALSE] else NULL
    r0 <- regime(pc$F, y, 1:o_cv, D)
    tf <- (o_cv + 1):e_cv
    cf <- counterfactual(pc$F, r0, tf)
    cv <- cv_fc[series == s & version == v & origin_date == as.Date("2019-12-01")][order(h)]
    bcv <- ols(cbind(1, pc$F[tf, , drop = FALSE]), cv$forecast)
    data.table(series = s, version = v, diff_counterfactual = max(abs(cf - cv$forecast)),
               diff_coefficients = max(abs(r0$b - bcv$b)))
  }))))
  cat("0. Pre-treatment period ending in Dec 2019 = last CV origin\n")
  print(c0, digits = 3)
  ok0 <- all(c0$diff_counterfactual < 1e-10) && all(c0$diff_coefficients < 1e-10)
  if (!ok0) { sink(); stop("Check with the Dec 2019 end of the pre-treatment period failed.") }

  pca <- lapply(Z, pca_bw, k = k)
  est <- lapply(c(std = "std", nostd = "nostd"), function(v) bai_wang(pca[[v]], y_hr$TOTAL, pre, post))
  ok1 <- all(sapply(est, function(s) s$average$check_i < 1e-10 && s$average$check_ii < 1e-10))
  ok2 <- max(sapply(est, function(s) s$monthly[, max(abs(tau_star - constant_part - loadings_part))])) < 1e-12
  cat("1. Average effect = mean of observed - pre counterfactual; post term = long-run variance / 36:", ok1, "\n")
  cat("2. tau* = constant part + loadings part:", ok2, "\n")

  # Impact test, standardised, TOTAL and CP111
  rmse_cv <- fread(file.path(path_output, "cv", "cv_rmse.csv"))[method == "BaiWang_pre" & version == "std" & h == 1]
  impact <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) {
    r0 <- regime(pca$std$F, y_hr[[s]], pre, D_of[[s]])
    y0 <- counterfactual(pca$std$F, r0, post[1])
    eff <- y_hr[[s]][post[1]] - y0
    e <- cv_fc[series == s & version == "std" & h == 1]
    if (s == "CP111") e <- e[month != as.Date("2017-01-01")]
    e <- e[, actual - forecast]
    rmse <- sqrt(mean(e^2))
    stopifnot(length(e) == if (s == "TOTAL") 61 else 60, abs(rmse - rmse_cv[series == s, rmse]) < 1e-5)
    data.table(series = s, observed = y_hr[[s]][post[1]], counterfactual = y0, effect = eff,
               rmse_cv_h1 = rmse, n_cv_errors = length(e), threshold = z95 * rmse, t = eff / rmse,
               p_empirical = (1 + sum(abs(e) >= abs(eff))) / (length(e) + 1))
  }))
  k1 <- rbindlist(lapply(c("std", "nostd"), function(v) {
    s1 <- bai_wang(pca_bw(Z[[v]], 1), y_hr$TOTAL, pre, post)
    data.table(version = v, average_effect = s1$average$estimate, constant_shift = s1$diff_a$estimate)
  }))
  sink()
  stopifnot(ok1, ok2)

  monthly <- rbindlist(lapply(names(est), function(v)
    data.table(series = "TOTAL", version = v, k = k, month = dates[est[[v]]$monthly$t], est[[v]]$monthly[, -"t"])))
  num <- setdiff(names(monthly), c("series", "version", "k", "month"))
  fwrite(copy(monthly)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_wang_monthly.csv"))

  coef <- rbindlist(lapply(names(est), function(v) rbindlist(lapply(0:1, function(d) {
    r <- est[[v]][[paste0("r", d)]]
    data.table(series = "TOTAL", version = v, regime = c("pre", "post")[d + 1], months = r$n, hac_lags = r$L,
               coefficient = c("a", paste0("lambda_", seq_len(k))), estimate = r$b, se_hac = sqrt(diag(r$V)))
  }))))
  fwrite(copy(coef)[, `:=`(estimate = round(estimate, 6), se_hac = round(se_hac, 6))],
         file.path(out_dir, "bai_wang_coefficients.csv"))

  row <- function(version, quantity, estimate, se = NA_real_, statistic = NA_real_, p = NA_real_,
                  series = "TOTAL", note = "")
    data.table(series = series, version = version, quantity = quantity, estimate = estimate, se = se,
               ci_low = estimate - z95 * se, ci_high = estimate + z95 * se, statistic = statistic,
               p_value = p, note = note)
  summary_tab <- rbindlist(c(
    lapply(names(est), function(v) {
      s <- est[[v]]; m <- s$average
      se_m <- sqrt(m$v_reg + m$v_f)
      rbind(
        row(v, "average_effect_36m", m$estimate, se_m, m$estimate / se_m, 2 * pnorm(-abs(m$estimate / se_m)),
            note = sprintf("var_reg = %.6g; var_f = %.6g", m$v_reg, m$v_f)),
        row(v, "constant_shift_a1_minus_a0", s$diff_a$estimate, s$diff_a$se, s$diff_a$estimate / s$diff_a$se,
            2 * pnorm(-abs(s$diff_a$estimate / s$diff_a$se)), note = "t test"),
        row(v, "chow_F_jan2023", NA_real_, statistic = s$chow$F, p = s$chow$p,
            note = sprintf("classical F, df = (%d, %d)", s$chow$df1, s$chow$df2)),
        row(v, "constant_only_post_dummy", s$constant_only$estimate, s$constant_only$se,
            s$constant_only$estimate / s$constant_only$se,
            2 * pnorm(-abs(s$constant_only$estimate / s$constant_only$se)),
            note = sprintf("single regression, %d months, HAC L = %d", s$constant_only$n, s$constant_only$L)))
    }),
    lapply(seq_len(nrow(impact)), function(i) with(impact[i], row(
      "std", "impact_jan2023", effect, statistic = t, p = p_empirical, series = series,
      note = sprintf("observed %.4f; counterfactual %.4f; CV RMSE h=1 %.4f (%d errors); threshold %.4f; empirical p",
                     observed, counterfactual, rmse_cv_h1, n_cv_errors, threshold)))),
    lapply(seq_len(nrow(k1)), function(i) with(k1[i], rbind(
      row(version, "k1_average_effect_36m", average_effect, note = "robustness k = 1, point estimate only"),
      row(version, "k1_constant_shift_a1_minus_a0", constant_shift, note = "robustness k = 1, point estimate only"))))))
  num <- c("estimate", "se", "ci_low", "ci_high", "statistic", "p_value")
  fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_wang_summary.csv"))
  fwrite(impact, file.path(out_dir, "bai_wang_impact_test.csv"))
}

# -----------------------------------------------------------------------------
# Tables and figures of the Bai-Wang section of the paper, from the output of
# step_bai_wang (no estimation): LaTeX tables of the results for TOTAL
# (standardised and non-standardised) and of the impact test; figures of
# tau*_t with its 95% interval and of its decomposition.
# Output: output/estimation/bai_wang_paper/tab_total_{std,nostd}.tex,
#         tab_impact.tex, fig_bw_tau_{std,nostd}.png
# -----------------------------------------------------------------------------
step_bai_wang_paper <- function() {
  out_dir <- file.path(path_output, "estimation", "bai_wang_paper")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  s <- fread(file.path(path_output, "estimation", "bai_wang_summary.csv"))
  m <- fread(file.path(path_output, "estimation", "bai_wang_monthly.csv"))
  imp <- fread(file.path(path_output, "estimation", "bai_wang_impact_test.csv"))
  m[, month := as.Date(month)]
  stopifnot(nrow(m) == 72, nrow(s) == 14)

  num <- function(x, d = 3) {
    out <- formatC(x, format = "f", digits = d)
    out <- sub("^-", "\\\\ensuremath{-}", out)
    ifelse(is.na(x), "--", out)
  }
  pval <- function(p) ifelse(p < 0.001, "\\ensuremath{<}0.001", num(p, 3))
  ci <- function(lo, hi) sprintf("[%s, %s]", num(lo), num(hi))
  row <- function(...) paste(paste(..., sep = " & "), "\\\\")
  q <- function(v, name) {
    r <- s[version == v & quantity == name & series == "TOTAL"]
    stopifnot(nrow(r) == 1)
    r
  }

  tab_total <- function(v) {
    lab <- if (v == "std") "standardised" else "non-standardised"
    am <- q(v, "average_effect_36m"); da <- q(v, "constant_shift_a1_minus_a0")
    ch <- q(v, "chow_F_jan2023");     sc <- q(v, "constant_only_post_dummy")
    k1m <- q(v, "k1_average_effect_36m"); k1a <- q(v, "k1_constant_shift_a1_minus_a0")
    df <- as.integer(regmatches(ch$note, gregexpr("[0-9]+", ch$note))[[1]])
    c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
      "\\begin{tabular}{lccccc}", "\\toprule",
      row("", "Estimate", "s.e.", "95\\% CI", "Statistic", "$p$-value"), "\\midrule",
      row("Average effect over 36 months, $\\bar\\tau^*$", num(am$estimate), num(am$se),
          ci(am$ci_low, am$ci_high), sprintf("$z = %s$", num(am$statistic, 2)), pval(am$p_value)),
      row("Constant shift, $\\hat a(1) - \\hat a(0)$", num(da$estimate), num(da$se),
          ci(da$ci_low, da$ci_high), sprintf("$t = %s$", num(da$statistic, 2)), pval(da$p_value)),
      row(sprintf("Chow test, break in Jan.~2023, $F(%d, %d)$", df[1], df[2]), "--", "--", "--",
          sprintf("$F = %s$", num(ch$statistic, 2)), pval(ch$p_value)),
      row("Constant-only version, post dummy", num(sc$estimate), num(sc$se),
          ci(sc$ci_low, sc$ci_high), sprintf("$z = %s$", num(sc$statistic, 2)), pval(sc$p_value)),
      "\\midrule",
      row("$k = 1$: average effect over 36 months", num(k1m$estimate), "--", "--", "--", "--"),
      row("$k = 1$: constant shift, $\\hat a(1) - \\hat a(0)$", num(k1a$estimate), "--", "--", "--", "--"),
      "\\bottomrule", "\\end{tabular}",
      sprintf(paste0(
        "\\caption{Bai and Wang, \\texttt{TOTAL}, %s version: effects on monthly inflation ",
        "(percentage points per month), divisions panel, $k = 2$. Pre: Jan.~2005--Dec.~2022 (216 months); ",
        "post: Jan.~2023--Dec.~2025 (36 months). Standard errors: Newey--West (Bartlett) HAC, ",
        "$L = 4$ (pre), $3$ (post), $4$ (full sample, constant-only version); for $\\bar\\tau^*$ they include ",
        "the factor-estimation term. 95\\%% intervals and $p$-values from the normal distribution, except ",
        "the Chow test ($F$ distribution). Constant-only version: one regression over Jan.~2005--Dec.~2025 ",
        "of $y_t$ on $(1, \\hat f_t, \\mathbf{1}\\{t \\ge \\text{Jan.~2023}\\})$. ",
        "$k = 1$: robustness, point estimates only.}"), lab),
      sprintf("\\label{tab:bw-total-%s}", v), "\\end{table}")
  }
  tab_impact <- function() {
    rows <- vapply(c("TOTAL", "CP111"), function(sr) {
      r <- imp[series == sr]
      n <- r$n_cv_errors
      row(sprintf("\\texttt{%s}", sr), num(r$observed), num(r$counterfactual), num(r$effect),
          sprintf("%s (%d)", num(r$rmse_cv_h1), n), num(r$threshold), num(r$t, 2),
          sprintf("%s $= %d/%d$", num(r$p_empirical, 3), round(r$p_empirical * (n + 1)), n + 1))
    }, character(1))
    c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
      "\\begin{tabular}{lccccccc}", "\\toprule",
      row("Series", "Observed", "Counterfactual", "Effect", "RMSE$_{\\text{CV}}$ (errors)",
          "Threshold", "$t$", "Empirical $p$"), "\\midrule", rows,
      "\\bottomrule", "\\end{tabular}",
      paste0("\\caption{Impact test with Bai and Wang, January 2023, standardised version: robustness of ",
             "the main impact test, which uses FarmTreat. Counterfactual $\\hat a(0) + \\hat\\lambda(0)'\\hat f_t$ ",
             "(for \\texttt{CP111} the pre regression includes the January 2017 impulse); effect = observed ",
             "$-$ counterfactual, in percentage points. RMSE$_{\\text{CV}}$: root mean squared error at $h = 1$ of ",
             "the rolling cross-validation of Bai and Wang (\\texttt{CP111} without the window containing ",
             "January 2017). Threshold $= 1.96 \\times \\text{RMSE}_{\\text{CV}}$; $t$ = effect / ",
             "RMSE$_{\\text{CV}}$; empirical $p = (1 + \\#\\{|e| \\ge |\\text{effect}|\\}) / (n + 1)$ over the ",
             "$n$ cross-validation errors.}"),
      "\\label{tab:bw-impact}", "\\end{table}")
  }
  writeLines(tab_total("std"),   file.path(out_dir, "tab_total_std.tex"))
  writeLines(tab_total("nostd"), file.path(out_dir, "tab_total_nostd.tex"))
  writeLines(tab_impact(),       file.path(out_dir, "tab_impact.tex"))

  col_tau <- "#2a78d6"; col_band <- "#cde2fb"; col_const <- "#eb6834"
  ink <- "#3d3d3a"; muted <- "#8a8984"; grid_col <- "#e6e5e0"
  figure <- function(v) {
    x <- m[version == v][order(month)]
    png(file.path(out_dir, sprintf("fig_bw_tau_%s.png", v)), width = 7, height = 6.2, units = "in",
        res = 200, pointsize = 10)
    par(mfrow = c(2, 1), mar = c(3, 4.2, 2.4, 1), mgp = c(2.6, 0.6, 0), tcl = -0.25,
        col.axis = ink, col.lab = ink, fg = muted, las = 1)
    ticks <- seq(as.Date("2023-01-01"), as.Date("2025-10-01"), by = "3 months")
    x_axis <- function() axis(1, at = ticks, labels = format(ticks, "%b %Y"), cex.axis = 0.8)
    grid_lines <- function(yl) abline(h = pretty(yl), col = grid_col, lwd = 0.8)
    room <- function(yl) c(yl[1], yl[2] + 0.3 * diff(yl))
    yl <- room(range(x$ci_low, x$ci_high, 0))
    plot(x$month, x$tau_star, type = "n", ylim = yl, xaxt = "n", xlab = "", ylab = "pp per month", bty = "n")
    grid_lines(yl)
    polygon(c(x$month, rev(x$month)), c(x$ci_low, rev(x$ci_high)), col = col_band, border = NA)
    abline(h = 0, col = muted, lwd = 1)
    lines(x$month, x$tau_star, col = col_tau, lwd = 2)
    points(x$month, x$tau_star, col = col_tau, pch = 16, cex = 0.7)
    x_axis()
    title(main = "(a) Systematic effect with 95% interval", adj = 0, font.main = 1, cex.main = 1, col.main = ink)
    legend("topleft", c("systematic effect", "95% interval"), col = c(col_tau, col_band),
           lwd = c(2, 8), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)
    yl <- room(range(x$constant_part, x$loadings_part, 0))
    plot(x$month, x$loadings_part, type = "n", ylim = yl, xaxt = "n", xlab = "", ylab = "pp per month", bty = "n")
    grid_lines(yl)
    abline(h = 0, col = muted, lwd = 1)
    lines(x$month, x$constant_part, col = col_const, lwd = 2, lty = 2)
    lines(x$month, x$loadings_part, col = col_tau, lwd = 2)
    points(x$month, x$loadings_part, col = col_tau, pch = 16, cex = 0.7)
    x_axis()
    title(main = "(b) Decomposition: constant part and loadings part", adj = 0, font.main = 1, cex.main = 1,
          col.main = ink)
    legend("topleft", c("constant part", "loadings part"), col = c(col_const, col_tau),
           lwd = 2, lty = c(2, 1), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)
    invisible(dev.off())
  }
  figure("std")
  figure("nostd")
}

# -----------------------------------------------------------------------------
# Bai and Ng (2021), tall-wide imputation on the division panel, k = 2, with
# re-estimation (main, one iteration) and without.
#   Tall block: controls only, Jan 2005 - Dec 2025. Wide block: controls and
#   Croatia, Jan 2005 - Dec 2022. Croatia is treated like the controls in the
#   wide PCA (then brought back to percentage points); January 2017 of CP111 is
#   a missing cell; the constant makes the mean of the Croatian pre-treatment
#   residual zero.
#   TOTAL: theta_t = observed - counterfactual month by month; average effect
#   over the 36 months with 95% interval and p-value. Variance (Section 5.2 of
#   the paper, with a HAC long-run variance in place of sigma^2):
#     V = (1/T0) cbar' Q^-1 Phi Q^-1 cbar + (1/T1) Omega_eps,
#     c_t = (1, F_t')' in the basis of the counterfactual of each version,
#     Q = (1/T0) sum_pre c_t c_t', Phi = Newey-West of c_t eps_t on the
#     pre-treatment months, Omega_eps = HAC long-run variance of the Croatian
#     pre-treatment residuals; Bartlett, L = 4, no degrees-of-freedom correction.
#   January 2023 (TOTAL and CP111): descriptive comparison only, no test.
#   Robustness (appendix, point estimates only): group panel with k = 3;
#   projection variant on the group panel with k = 14 (= PCR).
# Checks before the estimates (the step stops if one fails):
#   A. pre-treatment period ending in Dec 2019: the CV forecasts of Bai-Ng
#      (tall-wide and re-estimated) are reproduced; the projection variant on
#      the groups with k = 14 reproduces the CV forecasts of PCR;
#   B. Croatian data after Dec 2022 replaced by random numbers: counterfactual
#      and variance unchanged;
#   C. projection variant (divisions, k = 2) = Bai-Wang pre-treatment counterfactual.
# Output: output/estimation/bai_ng_{monthly,summary,rotation}.csv, checks_bai_ng.txt
# -----------------------------------------------------------------------------
step_bai_ng <- function() {
  out_dir <- file.path(path_output, "estimation")
  z95 <- qnorm(0.975)
  tol <- 1e-10
  lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))
  # Newey-West (Bartlett) long-run variance of the rows of g
  lrv_mat <- function(g, L) {
    g <- as.matrix(g)
    n <- nrow(g)
    S <- crossprod(g) / n
    for (l in seq_len(L)) {
      G <- crossprod(g[-(1:l), , drop = FALSE], g[1:(n - l), , drop = FALSE]) / n
      S <- S + (1 - l / (L + 1)) * (G + t(G))
    }
    S
  }
  pca_fl <- function(Z, k) {
    sv <- svd(Z, nu = k, nv = k)
    list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
  }
  pca_tall <- function(Z, k) {
    sv <- svd(Z, nu = k, nv = k)
    list(Z = Z, u = sv$u, d = sv$d[1:k], v = sv$v)
  }
  # Tall-wide: same steps as in the CV; y on all months but only months 1..o are
  # used; also returns the basis (1, F_t) and the coefficients of each
  # counterfactual in percentage points, for the variance.
  bai_ng <- function(p, y, o, tf, standardise, k, skip = integer(0), D = NULL) {
    y  <- y[seq_len(o)]
    e  <- nrow(p$Z)
    N  <- ncol(p$Z)
    Ft <- p$u[, 1:k, drop = FALSE] * sqrt(e)
    Lt <- p$v[, 1:k, drop = FALSE] %*% diag(p$d[1:k], k) / sqrt(e)
    obs <- setdiff(seq_len(o), skip)
    mu  <- mean(y[obs])
    sc  <- if (standardise) sd(y[obs]) else 1
    yc  <- (y - mu) / sc
    w   <- pca_fl(cbind(p$Z[obs, , drop = FALSE], yc[obs]), k)
    Lw  <- w$L[1:N, , drop = FALSE]
    B   <- solve(crossprod(Lw), crossprod(Lw, Lt))
    l_tw <- drop(t(B) %*% w$L[N + 1, ])
    common <- drop(Ft %*% l_tw)
    a   <- mean(yc[obs] - common[obs])
    tw  <- mu + sc * (a + common[tf])
    y_full <- c(yc, a + common[(o + 1):e])
    y_full[skip] <- a + common[skip]
    f  <- pca_fl(cbind(p$Z, y_full - mean(y_full)), k)
    common2 <- drop(f$F %*% f$L[N + 1, ])
    a2 <- mean(yc[obs] - common2[obs])
    reest <- mu + sc * (a2 + common2[tf])
    X  <- cbind(1, Ft, D)
    b  <- lm.fit(X[seq_len(o), , drop = FALSE], y)$coefficients
    b[is.na(b)] <- 0
    projection <- drop(cbind(1, Ft[tf, , drop = FALSE]) %*% b[1:(k + 1)])
    r2 <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
    cc <- cancor(Ft[obs, , drop = FALSE], w$F)$cor
    list(tw = tw, reest = reest, projection = projection, obs = obs,
         basis = list(tw = cbind(1, Ft), reest = cbind(1, f$F)),
         coef = list(tw = c(mu + sc * a, sc * l_tw), reest = c(mu + sc * a2, sc * f$L[N + 1, ])),
         diag = c(rho1 = cc[1], rho2 = cc[2], setNames(r2, paste0("r2_f", seq_len(k)))))
  }
  average_effect <- function(C, coef, y, obs, post) {
    y0  <- drop(C %*% coef)
    eps <- y[obs] - y0[obs]
    Cp  <- C[obs, , drop = FALSE]
    T0 <- length(obs); T1 <- length(post)
    L   <- lag_nw(T0)
    Q   <- crossprod(Cp) / T0
    Phi <- lrv_mat(Cp * eps, L)
    Om  <- drop(lrv_mat(eps, L))
    cb  <- colMeans(C[post, , drop = FALSE])
    Qi  <- solve(Q)
    v_load  <- drop(t(cb) %*% Qi %*% Phi %*% Qi %*% cb) / T0
    v_noise <- Om / T1
    theta <- y[post] - y0[post]
    est <- mean(theta); se <- sqrt(v_load + v_noise)
    list(theta = theta, y0 = y0[post], estimate = est, se = se, v_loading = v_load, v_noise = v_noise,
         omega = Om, sigma2 = mean(eps^2), mean_eps = mean(eps), L = L, T0 = T0, T1 = T1,
         z = est / se, p = 2 * pnorm(-abs(est / se)))
  }

  read_panel <- function(panel) {
    d <- list(std = read_processed(paste0("controls_", panel, "_std")),
              nostd = read_processed(paste0("controls_", panel, "_nostd")))
    X <- as.matrix(d$nostd[, -1])
    Z <- list(std = scale(X), nostd = scale(X, scale = FALSE))
    stopifnot(max(abs(Z$std - as.matrix(d$std[, -1]))) < 1e-10)
    list(dates = as.Date(d$nostd$time), Z = Z)
  }
  div <- read_panel("divisions")
  grp <- read_panel("groups")
  dates <- div$dates
  hr  <- read_processed("hr_deseasonalised")
  cal <- read_processed("calendar")
  T0 <- sum(dates <= last_pre)
  post <- which(dates >= treatment_date & dates <= sample_end)
  stopifnot(T0 == 216, length(post) == 36)
  vat17 <- cbind(vat17 = as.numeric(cal$impulse_CP111_2017 == 1))
  vat_month <- which(vat17[, 1] == 1)
  y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
  skip_of <- list(TOTAL = integer(0), CP111 = vat_month)
  D_of <- list(TOTAL = NULL, CP111 = vat17)
  k <- k_divisions
  versions <- c(std = "std", nostd = "nostd")
  cv_fc <- as.data.table(readRDS(file.path(path_output, "cv", "cv_forecasts.rds")))
  cv_fc <- cv_fc[origin_date == as.Date("2019-12-01") & (method %in% c("BaiNg_tw", "BaiNg_reest") |
                                                         (method == "PCR" & k == 14))]

  sink(file.path(out_dir, "checks_bai_ng.txt"), split = TRUE)
  stop_here <- function(msg) { sink(); stop(msg, call. = FALSE) }

  # A. Pre-treatment period ending in Dec 2019 (= last CV origin)
  o_cv <- which(dates == as.Date("2019-12-01"))
  e_cv <- o_cv + cv_horizon
  tf_cv <- (o_cv + 1):e_cv
  month <- as.integer(format(dates, "%m"))
  deseason_ctrl <- function(X, e) {
    X <- X[1:e, , drop = FALSE]
    for (mm in 1:12) {
      sel <- month[1:e] == mm
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    X
  }
  Xc <- list(divisions = deseason_ctrl(as.matrix(read_processed("controls_divisions_raw")[, -1]), e_cv),
             groups    = deseason_ctrl(as.matrix(read_processed("controls_groups_raw")[, -1]), e_cv))
  hr_raw <- read_processed("hr_inflation_raw")[as.Date(time) <= as.Date("2019-12-01")]
  year_r  <- as.integer(format(as.Date(hr_raw$time), "%Y"))
  month_r <- as.integer(format(as.Date(hr_raw$time), "%m"))
  hr_deseason_cv <- function(s) {
    y <- hr_raw[[paste0("HR_", s)]]
    use <- if (s == "CP111") vat17[1:o_cv, 1] == 0 else rep(TRUE, length(y))
    block <- ifelse(year_r <= 2012, 1L, 2L)
    out <- y
    for (b in 1:2) for (m in 1:12) {
      sel <- block == b & month_r == m
      out[sel] <- y[sel] - mean(y[sel & use])
    }
    out
  }
  cA <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) {
    st <- v == "std"
    y  <- c(hr_deseason_cv(s), rep(NA_real_, cv_horizon))
    sk <- if (s == "CP111") vat_month else integer(0)
    D  <- if (s == "CP111") vat17[1:e_cv, , drop = FALSE] else NULL
    bn <- bai_ng(pca_tall(scale(Xc$divisions, scale = st), k), y, o_cv, tf_cv, st, k, sk, D)
    pg <- bai_ng(pca_tall(scale(Xc$groups, scale = st), 14), y, o_cv, tf_cv, st, 14, sk, D)
    cv <- function(m) cv_fc[series == s & version == v & method == m][order(h), forecast]
    data.table(series = s, version = v, diff_tw = max(abs(bn$tw - cv("BaiNg_tw"))),
               diff_reest = max(abs(bn$reest - cv("BaiNg_reest"))),
               diff_projection_groups14_pcr = max(abs(pg$projection - cv("PCR"))))
  }))))
  cat("A. Pre-treatment period ending in Dec 2019 = last CV origin\n")
  print(cA, digits = 3)
  if (!all(as.matrix(cA[, -(1:2)]) < tol)) stop_here("Check A failed: no estimate.")

  pt_div <- lapply(div$Z, pca_tall, k = k)
  estimate_bn <- function(s, v, y = y_hr[[s]], pt = pt_div[[v]], kk = k)
    bai_ng(pt, y, T0, post, v == "std", kk, skip_of[[s]], D_of[[s]])
  bn <- lapply(c(TOTAL = "TOTAL", CP111 = "CP111"), function(s) lapply(versions, function(v) estimate_bn(s, v)))

  # B. Croatian data after Dec 2022 replaced by random numbers
  set.seed(20261106)
  cB <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) {
    y_r <- y_hr[[s]]
    y_r[post] <- rnorm(length(post), 0, 10)
    b0 <- bn[[s]][[v]]; b1 <- estimate_bn(s, v, y = y_r)
    m0 <- average_effect(b0$basis$reest, b0$coef$reest, y_hr[[s]], b0$obs, post)
    m1 <- average_effect(b1$basis$reest, b1$coef$reest, y_r, b1$obs, post)
    data.table(series = s, version = v, diff_tw = max(abs(b0$tw - b1$tw)),
               diff_reest = max(abs(b0$reest - b1$reest)), diff_projection = max(abs(b0$projection - b1$projection)),
               diff_variance = abs(m0$se^2 - m1$se^2))
  }))))
  cat("B. Random Croatian data after Dec 2022\n")
  print(cB, digits = 3)
  if (!all(as.matrix(cB[, -(1:2)]) < tol)) stop_here("Check B failed: no estimate.")

  # C. Projection (divisions, k = 2) = Bai-Wang pre-treatment counterfactual
  bw_m <- fread(file.path(out_dir, "bai_wang_monthly.csv"))
  cC <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) {
    F <- pt_div[[v]]$u * sqrt(nrow(pt_div[[v]]$Z))
    X <- cbind(1, F, D_of[[s]])
    b <- solve(crossprod(X[1:T0, ]), crossprod(X[1:T0, ], y_hr[[s]][1:T0]))
    bw <- drop(cbind(1, F[post, ]) %*% b[1:(k + 1)])
    saved <- if (s == "TOTAL") max(abs(bn[[s]][[v]]$projection - bw_m[version == v][order(month)]$counterfactual_pre)) else NA_real_
    data.table(series = s, version = v, diff_exact = max(abs(bn[[s]][[v]]$projection - bw)), diff_saved = saved)
  }))))
  cat("C. Projection variant = Bai-Wang pre-treatment counterfactual\n")
  print(cC, digits = 3)
  if (!(all(cC$diff_exact < tol) && all(cC$diff_saved < 1e-6, na.rm = TRUE))) stop_here("Check C failed.")

  rot <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v)
    data.table(panel = "divisions", k = k, series = s, version = v, t(bn[[s]][[v]]$diag))))))
  mT <- lapply(versions, function(v) {
    b <- bn$TOTAL[[v]]
    lapply(c(reest = "reest", tw = "tw"), function(m) average_effect(b$basis[[m]], b$coef[[m]], y_hr$TOTAL, b$obs, post))
  })

  # Robustness: group panel
  pt_g3  <- lapply(grp$Z, pca_tall, k = 3)
  pt_g14 <- lapply(grp$Z, pca_tall, k = 14)
  rob <- rbindlist(lapply(versions, function(v) {
    g3  <- estimate_bn("TOTAL", v, pt = pt_g3[[v]], kk = 3)
    g14 <- estimate_bn("TOTAL", v, pt = pt_g14[[v]], kk = 14)
    F <- pt_g14[[v]]$u * sqrt(nrow(pt_g14[[v]]$Z))
    X <- cbind(1, F)
    pcr <- drop(X[post, ] %*% solve(crossprod(X[1:T0, ]), crossprod(X[1:T0, ], y_hr$TOTAL[1:T0])))
    rbind(
      data.table(version = v, quantity = "groups_k3_average_effect_reest", estimate = mean(y_hr$TOTAL[post] - g3$reest)),
      data.table(version = v, quantity = "groups_k3_average_effect_tw", estimate = mean(y_hr$TOTAL[post] - g3$tw)),
      data.table(version = v, quantity = "groups_k14_average_effect_projection", estimate = mean(y_hr$TOTAL[post] - g14$projection)),
      data.table(version = v, quantity = "groups_k14_average_effect_pcr", estimate = mean(y_hr$TOTAL[post] - pcr)),
      data.table(version = v, quantity = "groups_k14_max_diff_projection_pcr", estimate = max(abs(g14$projection - pcr))),
      data.table(version = v, quantity = paste0("groups_k3_", names(g3$diag)), estimate = unname(g3$diag)))
  }))
  cat("D. Projection on the groups (k = 14) = PCR:", max(rob[grepl("max_diff", quantity), estimate]) < tol, "\n")
  sink()

  methods <- c(reest = "reest", tw = "tw")
  monthly <- rbindlist(lapply(versions, function(v) rbindlist(lapply(methods, function(m)
    data.table(series = "TOTAL", version = v, method = m, month = dates[post], observed = y_hr$TOTAL[post],
               counterfactual = mT[[v]][[m]]$y0, theta = mT[[v]][[m]]$theta)))))
  num <- c("observed", "counterfactual", "theta")
  fwrite(copy(monthly)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_ng_monthly.csv"))

  row <- function(series, version, method, quantity, estimate, se = NA_real_, statistic = NA_real_,
                  p = NA_real_, note = "")
    data.table(series = series, version = version, method = method, quantity = quantity, estimate = estimate,
               se = se, ci_low = estimate - z95 * se, ci_high = estimate + z95 * se, statistic = statistic,
               p_value = p, note = note)
  summary_tab <- rbindlist(c(
    lapply(versions, function(v) rbindlist(lapply(methods, function(m) {
      r <- mT[[v]][[m]]
      rbind(row("TOTAL", v, m, "average_effect_36m", r$estimate, r$se, r$z, r$p,
                note = sprintf("var_loading = %.6g; var_noise = %.6g; Omega = %.6g; sigma2 pre = %.6g; L = %d; T0 = %d; T1 = %d",
                               r$v_loading, r$v_noise, r$omega, r$sigma2, r$L, r$T0, r$T1)),
            row("TOTAL", v, m, "var_loading", r$v_loading),
            row("TOTAL", v, m, "var_noise", r$v_noise))
    }))),
    lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v)
      rbindlist(lapply(c(methods, projection = "projection"), function(m) {
        b <- bn[[s]][[v]]; y0 <- b[[m]][1]
        row(s, v, m, "jan2023_observed_minus_counterfactual", y_hr[[s]][post[1]] - y0,
            note = sprintf("descriptive, no test; observed %.4f; counterfactual %.4f", y_hr[[s]][post[1]], y0))
      }))))),
    list(rob[, row("TOTAL", version, "appendix", quantity, estimate, note = "robustness: point estimate only")])))
  num <- c("estimate", "se", "ci_low", "ci_high", "statistic", "p_value")
  fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_ng_summary.csv"))

  rot_g3 <- rbindlist(lapply(versions, function(v) {
    r <- rob[version == v & grepl("^groups_k3_(rho|r2)", quantity)]
    data.table(panel = "groups", k = 3, series = "TOTAL", version = v,
               t(setNames(r$estimate, sub("groups_k3_", "", r$quantity))))
  }))
  rot_all <- rbind(rot, rot_g3, fill = TRUE)
  fwrite(rot_all[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)],
         file.path(out_dir, "bai_ng_rotation.csv"))
}

# -----------------------------------------------------------------------------
# Low-dimensional benchmark: OLS of the Croatian series on the same item in the
# 25 donor countries, with a constant (no lags, no constraints, no
# standardisation), on the 216 pre-treatment months; for CP111 also the January
# 2017 impulse (zero in the forecast). Effect = actual - OLS forecast.
# Check: with the pre-treatment period ending in Dec 2019, the forecasts of the
# last CV origin are reproduced.
# Output: output/estimation/benchmark_ols_{monthly,coefficients,summary}.csv,
#         figures/benchmark_ols_TOTAL.png
# -----------------------------------------------------------------------------
step_benchmark_ols <- function() {
  out_dir <- file.path(path_output, "estimation")
  dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
  hr_series <- c("TOTAL", "CP111")
  hr  <- read_processed("hr_deseasonalised")
  ben <- list(TOTAL = read_processed("benchmark_TOTAL_deseasonalised"),
              CP111 = read_processed("benchmark_CP111_deseasonalised"))
  cal <- read_processed("calendar")
  dates <- as.Date(cal$time)
  TT <- length(dates)
  T0 <- sum(dates <= last_pre)
  tf <- (T0 + 1):TT
  X_b <- lapply(setNames(hr_series, hr_series), function(s)
    as.matrix(ben[[s]][, paste0(donor_countries, "_", s), with = FALSE]))
  Y <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
  vat17 <- cal$impulse_CP111_2017 == 1
  stopifnot(T0 == 216, length(tf) == 36, all(sapply(X_b, ncol) == 25))

  benchmark_ols <- function(s, R, y, o, tf) {
    e  <- nrow(R)
    D  <- matrix(numeric(0), e, 0)
    if (s == "CP111" && any(vat17[1:o])) D <- cbind(vat17 = as.numeric(vat17[1:e]))
    Df <- D
    if (ncol(D) > 0) Df[tf, ] <- 0
    X  <- cbind(constant = 1, R, D)
    b  <- lm.fit(X[1:o, , drop = FALSE], y[1:o])$coefficients
    b[is.na(b)] <- 0
    list(pred = drop(cbind(1, R, Df)[tf, , drop = FALSE] %*% b), res = y[1:o] - drop(X[1:o, , drop = FALSE] %*% b),
         b = b, X = X[1:o, , drop = FALSE], D = D)
  }

  # Check at the last CV origin (data and transformations as in the CV)
  code_cv <- step_body("02_cross_validation.R", "step_cv_forecasts")
  start_cv <- which(sapply(code_cv, function(x)
    is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("cv_version"))))
  cv_env <- new.env()
  for (x in code_cv[seq_len(start_cv - 1)]) eval(x, envir = cv_env)
  o_cv <- which(dates == as.Date("2019-12-01"))
  e_cv <- o_cv + cv_horizon
  cv_fc <- as.data.table(readRDS(file.path(path_output, "cv", "cv_forecasts.rds")))[method == "OLS_benchmark" & origin == 61]
  chk <- rbindlist(lapply(hr_series, function(s) {
    y <- cv_env$hr_deseason(s, o_cv)
    y[-(1:o_cv)] <- NA_real_
    r <- benchmark_ols(s, cv_env$deseason_ctrl(cv_env$X_bench[[s]], e_cv), y, o_cv, (o_cv + 1):e_cv)
    data.table(series = s, diff = max(abs(r$pred - cv_fc[series == s & version == "std"][order(h), forecast])))
  }))
  print(chk, digits = 3)
  stopifnot(all(chk$diff < 1e-10))

  est <- lapply(setNames(hr_series, hr_series), function(s) benchmark_ols(s, X_b[[s]], Y[[s]], T0, tf))
  i17 <- which(dates == as.Date("2017-01-01"))
  summary_tab <- rbindlist(lapply(hr_series, function(s) {
    r   <- est[[s]]
    obs <- if (ncol(r$D) > 0) setdiff(seq_len(T0), i17) else seq_len(T0)
    u   <- r$res[obs]
    yo  <- Y[[s]][obs]
    n   <- length(obs)
    p   <- ncol(r$X) - ncol(r$D)
    r2  <- 1 - sum(u^2) / sum((yo - mean(yo))^2)
    data.table(series = s, pre_months = T0, impulse_jan2017 = ncol(r$D) > 0, n_obs = n,
               n_parameters = ncol(r$X), r2_pre = r2, r2_adj_pre = 1 - (1 - r2) * (n - 1) / (n - p),
               rmse_pre = sqrt(mean(u^2)), sd_y_pre = sd(yo), post_months = length(tf),
               na_post = sum(is.na(r$pred)))
  }))

  monthly <- rbindlist(lapply(hr_series, function(s) data.table(
    series = s, month = dates[tf], croatia_actual = Y[[s]][tf], ols_forecast = est[[s]]$pred,
    effect = Y[[s]][tf] - est[[s]]$pred)))
  stopifnot(nrow(monthly) == 72, !anyNA(monthly))
  num <- c("croatia_actual", "ols_forecast", "effect")
  fwrite(copy(monthly)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "benchmark_ols_monthly.csv"))
  coef <- rbindlist(lapply(hr_series, function(s) {
    b <- est[[s]]$b
    data.table(series = s, coefficient = sub(paste0("_", s, "$"), "", names(b)), estimate = round(unname(b), 6))
  }))
  fwrite(coef, file.path(out_dir, "benchmark_ols_coefficients.csv"))
  num <- c("r2_pre", "r2_adj_pre", "rmse_pre", "sd_y_pre")
  fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "benchmark_ols_summary.csv"))

  s   <- "TOTAL"
  idx <- which(dates >= as.Date("2020-01-01"))
  fit <- rep(NA_real_, TT)
  fit[1:T0] <- Y[[s]][1:T0] - est[[s]]$res
  fit[tf]   <- est[[s]]$pred
  png(file.path(out_dir, "figures", "benchmark_ols_TOTAL.png"), width = 1600, height = 800, res = 160)
  par(mar = c(4, 4, 3, 1))
  yr <- range(c(Y[[s]][idx], fit[idx]))
  yr[2] <- yr[2] + 0.18 * diff(yr)
  plot(range(dates[idx]), yr, type = "n", xlab = "month", ylab = "monthly inflation, seasonally adjusted (pp)",
       main = "TOTAL: Croatia vs. OLS benchmark counterfactual (25 countries)")
  rect(treatment_date - 15, yr[1] - 1, max(dates) + 15, yr[2] + 1, col = "grey92", border = NA)
  abline(h = 0, lty = 3, col = "grey60")
  abline(v = treatment_date - 15, lty = 2, col = "grey40")
  lines(dates[idx], Y[[s]][idx], type = "o", pch = 16, cex = 0.5, col = "#1f5fa8", lwd = 1.5)
  pre_idx <- idx[idx <= T0]
  lines(dates[pre_idx], fit[pre_idx], col = "#c0392b", lwd = 1.2, lty = 3)
  lines(dates[tf], fit[tf], col = "#c0392b", lwd = 1.8, lty = 2)
  legend("topleft", c("Croatia, actual", "OLS benchmark: in-sample fit (pre)",
                      "OLS benchmark: counterfactual (post, Jan 2023 - Dec 2025)"),
         col = c("#1f5fa8", "#c0392b", "#c0392b"), lwd = c(1.5, 1.2, 1.8), lty = c(1, 3, 2),
         pch = c(16, NA, NA), bty = "n", cex = 0.85)
  invisible(dev.off())
}

# -----------------------------------------------------------------------------
# FarmTreat (Fan, Masini and Medeiros, 2022).
#   1. Factors from the controls of the group panel (1,113 series), PCA on
#      Jan 2005 - Dec 2025; k chosen by the CV (14 standardised, 21 not).
#   2. OLS of Croatia on (1, f_t) in the pre-treatment period.
#   3. Lasso of the Croatian residual on the idiosyncratic residuals of the
#      controls, pre-treatment, penalty by BIC (at most n/4 series).
#   4. Counterfactual = (1, f_t)' b + theta' u_t; monthly effect = observed -
#      counterfactual; cumulated effect on the price level = sum of the
#      monthly effects.
#   5. Block inference: the 216 pre-treatment residuals are cut into 181
#      blocks of 36 consecutive months; for each h the distribution of the
#      block errors (monthly and cumulated) gives the 95% band and, for the
#      cumulated effect, the p-value.
#   6. Impact test (Jan 2023, standardised): t = effect / CV RMSE at h = 1,
#      empirical p = (1 + #{|e| >= |effect|}) / (n + 1); TOTAL and CP111.
#   CP111 (appendix): monthly and cumulated path, descriptive only.
# Check before the estimates: with the pre-treatment period ending in Dec 2019
# the same function reproduces the 36 CV forecasts of FarmTreat.
# Output: output/estimation/farmtreat_{monthly,summary,lasso,cp111_path}.csv,
#         figures/farmtreat_TOTAL.png
# -----------------------------------------------------------------------------
step_farmtreat <- function() {
  out_dir <- file.path(path_output, "estimation")
  k_cv <- unique(fread(file.path(path_output, "cv", "k_choice.csv"))[, .(version, k_chosen)])
  k_ft <- setNames(as.integer(k_cv$k_chosen), k_cv$version)[c("std", "nostd")]

  farmtreat <- function(Z, y, pre, k, standardise, D = NULL) {
    n  <- nrow(Z)
    sv <- svd(Z, nu = k, nv = k)
    F  <- sv$u * sqrt(n)                                       # factors, F'F/n = I
    U  <- Z - sv$u %*% (sv$d[1:k] * t(sv$v))                   # idiosyncratic residuals
    X  <- cbind(1, F, D)
    b  <- lm.fit(X[pre, , drop = FALSE], y[pre])$coefficients
    r  <- y[pre] - drop(X[pre, , drop = FALSE] %*% b)
    fit <- glmnet(U[pre, , drop = FALSE], r, lambda.min.ratio = 0.01, nlambda = 100, standardize = standardise)
    m   <- length(pre)
    bic <- m * log((1 - fit$dev.ratio) * fit$nulldev / m) + fit$df * log(m)
    bic[fit$df > m / 4] <- Inf
    j   <- which.min(bic)
    th  <- fit$beta[, j]
    cf  <- drop(X %*% b) + drop(predict(fit, U, s = fit$lambda[j]))
    list(cf = cf, lambda = fit$lambda[j], theta = th[th != 0])
  }
  # Blocks: the pre-treatment residuals in windows of T1 consecutive months (rows = blocks)
  blocks <- function(v) t(sapply(seq_len(length(v) - T1 + 1), function(s) v[s:(s + T1 - 1)]))
  q <- function(M, p) apply(M, 2, quantile, probs = p, names = FALSE)

  ctrl_nostd <- read_processed("controls_groups_nostd")
  ctrl_std   <- read_processed("controls_groups_std")
  hr   <- read_processed("hr_deseasonalised")
  cal  <- read_processed("calendar")
  dates <- as.Date(ctrl_nostd$time)
  X_ctrl <- as.matrix(ctrl_nostd[, -1])
  Z <- list(std = scale(X_ctrl), nostd = scale(X_ctrl, scale = FALSE))
  stopifnot(max(abs(Z$std - as.matrix(ctrl_std[, -1]))) < 1e-10, ncol(X_ctrl) == 1113)
  pre  <- which(dates <= last_pre)
  post <- which(dates >= treatment_date & dates <= sample_end)
  T1   <- length(post)
  stopifnot(length(pre) == 216, T1 == 36)
  vat17 <- cbind(vat17 = as.numeric(cal$impulse_CP111_2017 == 1))
  y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
  cv_fc <- as.data.table(readRDS(file.path(path_output, "cv", "cv_forecasts.rds")))[
    method == "FarmTreat" & ((version == "std" & k == k_ft["std"]) | (version == "nostd" & k == k_ft["nostd"]))]

  sink(file.path(out_dir, "checks_farmtreat.txt"), split = TRUE)
  o_cv <- which(dates == as.Date("2019-12-01"))
  e_cv <- o_cv + cv_horizon
  month <- as.integer(format(dates, "%m"))
  Xc <- as.matrix(read_processed("controls_groups_raw")[, -1])[1:e_cv, ]
  for (mm in 1:12) {
    sel <- month[1:e_cv] == mm
    Xc[sel, ] <- sweep(Xc[sel, , drop = FALSE], 2, colMeans(Xc[sel, , drop = FALSE]))
  }
  hr_raw <- read_processed("hr_inflation_raw")[as.Date(time) <= as.Date("2019-12-01")]
  block_r <- ifelse(as.integer(format(as.Date(hr_raw$time), "%Y")) <= 2012, 1L, 2L)
  hr_deseason_cv <- function(s) {
    y   <- hr_raw[[paste0("HR_", s)]]
    use <- if (s == "CP111") vat17[1:o_cv, 1] == 0 else rep(TRUE, o_cv)
    out <- y
    for (b in 1:2) for (m in 1:12) {
      sel <- block_r == b & month[1:o_cv] == m
      out[sel] <- y[sel] - mean(y[sel & use])
    }
    c(out, rep(NA_real_, cv_horizon))
  }
  c0 <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(names(k_ft), function(v) {
    D  <- if (s == "CP111") vat17[1:e_cv, , drop = FALSE] else NULL
    ft <- farmtreat(scale(Xc, center = TRUE, scale = v == "std"), hr_deseason_cv(s), 1:o_cv, k_ft[[v]], v == "std", D)
    cv <- cv_fc[series == s & version == v & origin_date == as.Date("2019-12-01")][order(h)]
    data.table(series = s, version = v, k = k_ft[[v]], max_diff = max(abs(ft$cf[(o_cv + 1):e_cv] - cv$forecast)))
  }))))
  cat("0. Pre-treatment period ending in Dec 2019 = last CV origin\n")
  print(c0, digits = 3)
  if (!all(c0$max_diff < 1e-8)) { sink(); stop("Check with the Dec 2019 end of the pre-treatment period failed.") }

  est <- lapply(names(k_ft), function(v) {
    ft  <- farmtreat(Z[[v]], y_hr$TOTAL, pre, k_ft[[v]], v == "std")
    eff <- y_hr$TOTAL[post] - ft$cf[post]
    cum <- cumsum(eff)
    B   <- blocks(y_hr$TOTAL[pre] - ft$cf[pre])
    Bc  <- t(apply(B, 1, cumsum))
    stopifnot(dim(B) == c(181, 36))
    list(ft = ft, monthly = data.table(
      series = "TOTAL", version = v, k = k_ft[[v]], month = dates[post], h = seq_len(T1),
      observed = y_hr$TOTAL[post], counterfactual = ft$cf[post], effect = eff,
      band_low = eff - q(B, 0.975), band_high = eff - q(B, 0.025),
      cumulated = cum, cum_band_low = cum - q(Bc, 0.975), cum_band_high = cum - q(Bc, 0.025),
      cum_p_blocks = (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1)))
  })
  names(est) <- names(k_ft)
  monthly <- rbindlist(lapply(est, `[[`, "monthly"))

  rmse_cv <- fread(file.path(path_output, "cv", "cv_rmse.csv"))[method == "FarmTreat" & k == k_ft[["std"]] & version == "std"]
  ft_cp <- farmtreat(Z$std, y_hr$CP111, pre, k_ft[["std"]], TRUE, vat17)
  impact <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) {
    ft  <- if (s == "TOTAL") est$std$ft else ft_cp
    eff <- y_hr[[s]][post[1]] - ft$cf[post[1]]
    e   <- cv_fc[series == s & version == "std" & h == 1]
    if (s == "CP111") e <- e[month != as.Date("2017-01-01")]
    e    <- e[, actual - forecast]
    rmse <- sqrt(mean(e^2))
    stopifnot(length(e) == if (s == "TOTAL") 61 else 60, abs(rmse - rmse_cv[series == s & h == 1, rmse]) < 1e-5)
    data.table(series = s, version = "std", quantity = "impact_jan2023", estimate = eff,
               band_low = NA_real_, band_high = NA_real_, observed = y_hr[[s]][post[1]],
               counterfactual = ft$cf[post[1]], rmse_cv_h1 = rmse, threshold = qnorm(0.975) * rmse,
               t = eff / rmse, p_value = (1 + sum(abs(e) >= abs(eff))) / (length(e) + 1), n_errors = length(e),
               p_method = "empirical on the CV")
  }))
  cumulated <- rbindlist(lapply(names(est), function(v) {
    m <- est[[v]]$monthly
    rbind(
      m[h %in% c(12, 36), .(series, version, quantity = ifelse(h == 12, "cumulated_dec2023", "cumulated_dec2025"),
                            estimate = cumulated, band_low = cum_band_low, band_high = cum_band_high,
                            p_value = cum_p_blocks)],
      m[h == 36, .(series, version, quantity = "average_effect_36m", estimate = cumulated / T1,
                   band_low = cum_band_low / T1, band_high = cum_band_high / T1, p_value = cum_p_blocks)])
  }))
  cumulated[, `:=`(n_errors = 181L, p_method = "pre-treatment blocks")]
  summary_tab <- rbind(impact, cumulated, fill = TRUE)

  lasso <- rbindlist(lapply(names(est), function(v) {
    th <- est[[v]]$ft$theta
    data.table(series = "TOTAL", version = v, k = k_ft[[v]], lambda = est[[v]]$ft$lambda, n_selected = length(th),
               selected_series = if (length(th)) names(th) else NA_character_,
               coefficient = if (length(th)) unname(th) else NA_real_)
  }))
  print(lasso, digits = 3)
  sink()

  eff_cp <- y_hr$CP111[post] - ft_cp$cf[post]
  cp111_path <- data.table(series = "CP111", version = "std", k = k_ft[["std"]], month = dates[post],
                           h = seq_len(T1), effect = eff_cp, cumulated = cumsum(eff_cp))

  round6 <- function(d) {
    num <- names(d)[sapply(d, is.double)]
    d[, (num) := lapply(.SD, round, 6), .SDcols = num]
  }
  fwrite(round6(copy(monthly)),     file.path(out_dir, "farmtreat_monthly.csv"))
  fwrite(round6(copy(summary_tab)), file.path(out_dir, "farmtreat_summary.csv"))
  fwrite(round6(copy(lasso)),       file.path(out_dir, "farmtreat_lasso.csv"))
  fwrite(round6(copy(cp111_path)),  file.path(out_dir, "farmtreat_cp111_path.csv"))

  m <- est$std$monthly
  png(file.path(out_dir, "figures", "farmtreat_TOTAL.png"), width = 1800, height = 700, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1))
  panel <- function(y, lo, hi, title_text, ylab) {
    plot(m$month, y, type = "n", ylim = range(lo, hi, 0), xlab = "", ylab = ylab, main = title_text)
    polygon(c(m$month, rev(m$month)), c(lo, rev(hi)), col = "#1f5fa833", border = NA)
    abline(h = 0, col = "grey40")
    lines(m$month, y, type = "o", pch = 16, cex = 0.6, lwd = 1.5, col = "#1f5fa8")
  }
  panel(m$effect, m$band_low, m$band_high, "FarmTreat, TOTAL: monthly effect", "observed - counterfactual (p.p.)")
  panel(m$cumulated, m$cum_band_low, m$cum_band_high, "FarmTreat, TOTAL: cumulative effect (price level)",
        "percentage points")
  invisible(dev.off())
}

# -----------------------------------------------------------------------------
# The three summary numbers (standardised version, percentage points of the
# price level), read from the output of the previous steps (no new estimate):
#   TOTAL - impact in Jan 2023: FarmTreat (main), with t and empirical p from
#           the CV errors at h = 1; robustness: benchmark OLS and Bai-Wang, each
#           with its own errors; comparison: Bai-Ng (effect only, no test, used
#           because rho_2 >= 0.71);
#         - cumulated effect in Dec 2023 and Dec 2025: FarmTreat, with band and
#           p-value from the pre-treatment blocks;
#         - average effect over 36 months: Bai-Wang and Bai-Ng, with intervals.
#   CP111 - impact in Jan 2023 as for TOTAL (60 CV errors, without the window
#           containing January 2017); cumulated path descriptive only.
# Output: output/estimation/main_results.csv, cumulated_paths.csv, checks_main_results.txt
# -----------------------------------------------------------------------------
step_main_results <- function() {
  out_dir <- file.path(path_output, "estimation")
  cv_dir  <- file.path(path_output, "cv")
  read_out <- function(f) fread(file.path(out_dir, f))
  z975 <- qnorm(0.975)
  k_ft <- fread(file.path(cv_dir, "k_choice.csv"))[version == "std", k_chosen][1]
  jan23 <- as.Date("2023-01-01")

  errors  <- fread(file.path(cv_dir, "cv_errors.csv"))
  rmse_cv <- fread(file.path(cv_dir, "cv_rmse.csv"))
  ft_m <- read_out("farmtreat_monthly.csv")
  ft_s <- read_out("farmtreat_summary.csv")
  ft_cp <- read_out("farmtreat_cp111_path.csv")
  bw_s <- read_out("bai_wang_summary.csv")
  bn_s <- read_out("bai_ng_summary.csv")
  ols_m <- read_out("benchmark_ols_monthly.csv")
  rho  <- read_out("rotation_diagnostics.csv")
  ft_m[, month := as.Date(month)]
  ols_m[, month := as.Date(month)]

  sink(file.path(out_dir, "checks_main_results.txt"), split = TRUE)
  stop_here <- function(msg) { sink(); stop(msg, call. = FALSE) }
  test_methods <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre")
  err_h1 <- errors[h == 1 & version == "std" & method %in% test_methods & (method != "FarmTreat" | k == k_ft)]
  excluded <- err_h1[used == FALSE]
  err_h1 <- err_h1[used == TRUE]
  cv <- err_h1[, .(n_cv_errors = .N, rmse_cv_h1 = sqrt(mean(level_error^2))), by = .(series, method)]
  cv <- merge(cv, rmse_cv[h == 1 & version == "std" & method %in% test_methods & (method != "FarmTreat" | k == k_ft),
                          .(series, method, rmse_file = rmse)], by = c("series", "method"))
  cv[, threshold := z975 * rmse_cv_h1]
  ok1 <- nrow(cv) == 6 && all(cv[series == "TOTAL", n_cv_errors] == 61) && all(cv[series == "CP111", n_cv_errors] == 60) &&
    nrow(excluded) == 3 && all(as.Date(excluded$month_h) == as.Date("2017-01-01"))
  ok2 <- all(abs(cv$rmse_cv_h1 - cv$rmse_file) < 1e-5)
  cat("1. CV errors at h = 1: 61 for TOTAL, 60 for CP111:", ok1, "| RMSE = cv_rmse.csv:", ok2, "\n")
  if (!(ok1 && ok2)) stop_here("CV errors different from expected.")

  rho2 <- rho[role == "rule" & series == "TOTAL" & version == "std", rho2]
  use_bn <- rho2 >= 0.71

  eff_imp <- rbind(
    data.table(series = "TOTAL", method = "FarmTreat", effect = ft_m[series == "TOTAL" & version == "std" & h == 1, effect]),
    data.table(series = "CP111", method = "FarmTreat",
               effect = ft_s[series == "CP111" & version == "std" & quantity == "impact_jan2023", estimate]),
    ols_m[month == jan23, .(series, method = "OLS_benchmark", effect)],
    bw_s[version == "std" & quantity == "impact_jan2023", .(series, method = "BaiWang_pre", effect = estimate)])
  if (nrow(eff_imp) != 6 || anyNA(eff_imp$effect)) stop_here("Missing impact effects.")
  imp <- merge(eff_imp, cv, by = c("series", "method"))
  imp[, t := effect / rmse_cv_h1]
  imp[, p_value := mapply(function(s, m, d) {
    e <- err_h1[series == s & method == m, level_error]
    (1 + sum(abs(e) >= abs(d))) / (length(e) + 1)
  }, series, method, effect)]
  saved <- rbind(ft_s[version == "std" & quantity == "impact_jan2023", .(series, method = "FarmTreat", t, p_value)],
                 bw_s[version == "std" & quantity == "impact_jan2023", .(series, method = "BaiWang_pre", t = statistic, p_value)])
  c4 <- merge(imp[, .(series, method, t, p_value)], saved, by = c("series", "method"), suffixes = c("", "_saved"))
  ok4 <- nrow(c4) == 4 && all(abs(c4$t - c4$t_saved) < 1e-5) && all(abs(c4$p_value - c4$p_value_saved) < 1e-5)
  cat("2. t and p equal to those of the FarmTreat and Bai-Wang steps:", ok4, "\n")
  if (!ok4) stop_here("t or p different from the saved ones.")

  role_of <- c(FarmTreat = "main", OLS_benchmark = "robustness", BaiWang_pre = "robustness")
  imp[, `:=`(outcome = "impact_jan2023", role = role_of[method], p_method = "empirical on the CV",
             band_low = NA_real_, band_high = NA_real_,
             significant_t = ifelse(abs(t) >= z975, "yes", "no"), significant_p = ifelse(p_value < 0.05, "yes", "no"),
             note = paste0(n_cv_errors, " CV errors at h = 1; p = (1 + #{|e| >= |effect|}) / ", n_cv_errors + 1))]
  bn_imp <- data.table(series = "TOTAL", method = c("BaiNg_reest", "BaiNg_tw"), outcome = "impact_jan2023",
                       role = "comparison (descriptive)")
  if (use_bn) {
    bn_j <- bn_s[series == "TOTAL" & version == "std" & quantity == "jan2023_observed_minus_counterfactual"]
    bn_imp[, effect := bn_j$estimate[match(sub("BaiNg_", "", method), bn_j$method)]]
    bn_imp[, note := paste0("rho2 = ", format(rho2, nsmall = 4), " >= 0.71; effect only, no test")]
  } else {
    bn_imp[, `:=`(effect = NA_real_, note = paste0("rho2 = ", format(rho2, nsmall = 4), " < 0.71: Bai-Ng in the appendix"))]
  }

  tot <- ft_m[series == "TOTAL" & version == "std"][order(h)]
  cum <- tot[h %in% c(12, 36), .(series, method = "FarmTreat",
                                  outcome = ifelse(h == 12, "cumulated_dec2023", "cumulated_dec2025"),
                                  role = "main", effect = cumulated, band_low = cum_band_low,
                                  band_high = cum_band_high, p_value = cum_p_blocks, p_method = "pre-treatment blocks")]
  ok5 <- max(abs(cumsum(tot$effect) - tot$cumulated)) < 1e-4
  cat("3. FarmTreat cumulated effect = sum of the monthly effects:", ok5, "\n")
  if (!ok5) stop_here("Inconsistent FarmTreat cumulated effect.")
  cum[, `:=`(significant_p = ifelse(p_value < 0.05, "yes", "no"),
             note = "95% band and p-value from the 181 blocks of 36 pre-treatment residuals")]

  avg <- rbind(
    bw_s[series == "TOTAL" & version == "std" & quantity == "average_effect_36m",
         .(series, method = "BaiWang_pre", effect = estimate, band_low = ci_low, band_high = ci_high, p_value,
           p_method = "HAC", note = "95% CI; not used for the cumulated effect")],
    if (use_bn) bn_s[series == "TOTAL" & version == "std" & quantity == "average_effect_36m" & method %in% c("reest", "tw"),
                     .(series, method = paste0("BaiNg_", method), effect = estimate, band_low = ci_low,
                       band_high = ci_high, p_value, p_method = "Bai-Ng variance with HAC long-run variance",
                       note = "95% CI; not used for the cumulated effect")])
  avg[, `:=`(outcome = "average_effect_36m", role = ifelse(method == "BaiNg_tw", "comparison", "average effect"),
             significant_p = ifelse(p_value < 0.05, "yes", "no"))]

  cols <- c("series", "outcome", "method", "role", "effect", "rmse_cv_h1", "threshold", "t", "n_cv_errors",
            "p_value", "p_method", "band_low", "band_high", "significant_t", "significant_p", "note")
  results <- rbind(imp, bn_imp, cum, avg, fill = TRUE)[, ..cols]
  results <- results[order(match(series, c("TOTAL", "CP111")),
                           match(outcome, c("impact_jan2023", "cumulated_dec2023", "cumulated_dec2025", "average_effect_36m")),
                           match(method, c("FarmTreat", "OLS_benchmark", "BaiWang_pre", "BaiNg_reest", "BaiNg_tw")))]

  ok7 <- nrow(ft_cp) == 36 && abs(ft_cp$effect[1] - ft_s[series == "CP111" & quantity == "impact_jan2023", estimate]) < 1e-6
  cat("4. CP111 path: January 2023 = FarmTreat impact:", ok7, "\n")
  if (!ok7) stop_here("CP111 path inconsistent with the impact.")
  paths <- rbind(
    tot[, .(series, method = "FarmTreat", use = "main text (block bands)", month, h, effect, cumulated,
            cum_band_low, cum_band_high, cum_p_blocks)],
    ft_cp[, .(series, method = "FarmTreat", use = "appendix, descriptive only", month = as.Date(month), h, effect,
              cumulated, cum_band_low = NA_real_, cum_band_high = NA_real_, cum_p_blocks = NA_real_)])
  sink()

  round6 <- function(d) {
    num <- names(d)[sapply(d, is.double)]
    d[, (num) := lapply(.SD, round, 6), .SDcols = num]
  }
  fwrite(round6(copy(results)), file.path(out_dir, "main_results.csv"))
  fwrite(round6(copy(paths)),   file.path(out_dir, "cumulated_paths.csv"))
}

# -----------------------------------------------------------------------------
# Step or ramp? Figure of the paper, from numbers already produced (no new
# estimate). TOTAL, standardised version, Jan 2023 - Dec 2025:
#   A. observed Croatian monthly inflation and the counterfactuals of the four
#      methods (FarmTreat, Bai-Ng re-estimated, Bai-Wang pre, benchmark OLS);
#   B. cumulated effect on the price level: FarmTreat with the 95% band of the
#      pre-treatment blocks; Bai-Ng (theta), Bai-Wang (tau*) and OLS as
#      descriptive lines without bands.
# Output: output/estimation/figures/step_or_ramp_TOTAL.png
# -----------------------------------------------------------------------------
step_step_or_ramp <- function() {
  out_dir <- file.path(path_output, "estimation")
  read_out <- function(f) fread(file.path(out_dir, f))
  ft  <- read_out("farmtreat_monthly.csv")[series == "TOTAL" & version == "std"][order(h)]
  bn  <- read_out("bai_ng_monthly.csv")[series == "TOTAL" & version == "std" & method == "reest"][order(month)]
  bw  <- read_out("bai_wang_monthly.csv")[series == "TOTAL" & version == "std"][order(month)]
  ols <- read_out("benchmark_ols_monthly.csv")[series == "TOTAL"][order(month)]
  months <- as.Date(ft$month)
  for (d in list(bn, bw, ols)) stopifnot(length(months) == 36, identical(as.Date(d$month), months))
  stopifnot(max(abs(ft$observed - bn$observed)) < 1e-6, max(abs(cumsum(ft$effect) - ft$cumulated)) < 1e-4)

  counterfactuals <- list("FarmTreat" = ft$counterfactual, "Bai and Ng" = bn$counterfactual,
                          "Bai and Wang" = bw$counterfactual_pre, "Benchmark OLS" = ols$ols_forecast)
  effects <- list("FarmTreat" = ft$effect, "Bai and Ng" = bn$theta, "Bai and Wang" = bw$tau_star,
                  "Benchmark OLS" = ols$effect)
  col <- c("FarmTreat" = "#2a78d6", "Bai and Ng" = "#eb6834", "Bai and Wang" = "#1baf7a", "Benchmark OLS" = "#eda100")
  lty <- c("FarmTreat" = 1, "Bai and Ng" = 2, "Bai and Wang" = 4, "Benchmark OLS" = 3)
  ink <- "#0b0b0b"; ink2 <- "#52514e"; grid_col <- "#e4e3df"; surface <- "#fcfcfb"
  years <- as.Date(c("2023-01-01", "2024-01-01", "2025-01-01", "2026-01-01"))
  panel <- function(yl, title_text, ylab) {
    plot(range(months), yl, type = "n", xaxt = "n", yaxt = "n", xlab = "", ylab = "", bty = "n")
    rect(par("usr")[1], par("usr")[3], par("usr")[2], par("usr")[4], col = surface, border = NA)
    abline(h = pretty(yl), col = grid_col, lwd = 0.8)
    abline(h = 0, col = ink2, lwd = 0.8)
    axis(1, at = years, labels = format(years, "%Y"), col = ink2, col.axis = ink2)
    axis(2, las = 1, col = ink2, col.axis = ink2)
    title(ylab = ylab, col.lab = ink2)
    title(main = title_text, adj = 0, font.main = 1, cex.main = 1.05, col.main = ink)
  }

  png(file.path(out_dir, "figures", "step_or_ramp_TOTAL.png"), width = 13, height = 4.8, units = "in", res = 160)
  par(mfrow = c(1, 2), mar = c(2.5, 4.5, 2.5, 1), mgp = c(3, 0.6, 0), tcl = -0.3)
  yl <- range(ft$observed, unlist(counterfactuals))
  yl[2] <- yl[2] + 0.35 * diff(yl)
  panel(yl, "A. Monthly inflation: observed and counterfactuals", "percentage points per month")
  lines(months, ft$observed, col = ink, lwd = 2.2)
  for (n in names(counterfactuals)) lines(months, counterfactuals[[n]], col = col[n], lwd = 1.6, lty = lty[n])
  legend("topright", c("Croatia, observed", names(counterfactuals)), col = c(ink, col), lwd = c(2.2, rep(1.6, 4)),
         lty = c(1, lty), bty = "n", cex = 0.8, ncol = 2)
  cum <- lapply(effects, cumsum)
  yl <- range(ft$cum_band_low, ft$cum_band_high, unlist(cum), 0)
  yl[2] <- yl[2] + 0.2 * diff(yl)
  panel(yl, "B. Cumulated effect on the price level", "percentage points")
  polygon(c(months, rev(months)), c(ft$cum_band_low, rev(ft$cum_band_high)),
          col = adjustcolor(col["FarmTreat"], alpha.f = 0.15), border = NA)
  for (n in names(cum)) lines(months, cum[[n]], col = col[n], lwd = if (n == "FarmTreat") 2.2 else 1.6, lty = lty[n])
  labels <- vapply(names(cum), function(n) sprintf("%s: %.1f in Dec 2025%s", n, tail(cum[[n]], 1),
                                                   if (n == "FarmTreat") "" else " (descriptive)"), "")
  legend("topleft", c("FarmTreat, 95% band (blocks)", labels),
         col = c(adjustcolor(col["FarmTreat"], alpha.f = 0.15), col), lwd = c(8, 2.2, rep(1.6, 3)),
         lty = c(1, lty), bty = "n", cex = 0.8)
  invisible(dev.off())
}

run_step(step_rotation)
run_step(step_bai_wang)
run_step(step_bai_wang_paper)
run_step(step_bai_ng)
run_step(step_benchmark_ols)
run_step(step_farmtreat)
run_step(step_main_results)
run_step(step_step_or_ramp)
