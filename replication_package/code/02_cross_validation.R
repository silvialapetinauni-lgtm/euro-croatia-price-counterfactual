# =============================================================================
# 02_cross_validation.R
# Rolling-origin cross-validation on the pre-treatment period only.
# Run from the root of the replication package:  Rscript code/02_cross_validation.R
# =============================================================================

source("code/00_setup.R")

# -----------------------------------------------------------------------------
# CV forecasts. 216 pre-treatment months (Jan 2005 - Dec 2022), initial window
# of 120 months, expanding, horizon 36: 61 origins (the first estimates on
# Jan 2005 - Dec 2014 and forecasts 2015-2017, the last estimates up to Dec
# 2019 and forecasts 2020-2022). At every origin everything is recomputed:
#   - Croatia: seasonal means in two blocks on the months up to the origin
#     only (CP111 without January 2017, which enters the regression as an
#     impulse when it falls in the estimation window);
#   - controls and benchmark: 12 monthly means and, in the standardised
#     version, standardisation over the months up to the end of the forecast
#     window; PCA on the same months.
# Methods: benchmark OLS (the same item in the 25 donor countries); PCR and
# FarmTreat on the group panel for k = 1, ..., 40 (lasso on the idiosyncratic
# components, penalty chosen by BIC); Bai-Wang pre-treatment regression on the
# division panel (k = 2); Bai-Ng tall-wide imputation on the division panel
# (k = 2), with and without re-estimation. Two versions: standardised controls
# (main) and centred only (comparison).
# No Croatian observation after the origin enters any estimate.
# Output: output/cv/cv_forecasts.rds, cv_lasso_selection.csv,
#         cv_bai_ng_rotation.csv, figures/bai_ng_canonical_correlation.png,
#         checks_cv_forecasts.txt
# -----------------------------------------------------------------------------
step_cv_forecasts <- function() {
  out_dir <- file.path(path_output, "cv")
  dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
  hr_series <- c("TOTAL", "CP111")

  # Raw monthly inflation (not deseasonalised)
  hr   <- read_processed("hr_inflation_raw")
  grp  <- read_processed("controls_groups_raw")
  div  <- read_processed("controls_divisions_raw")
  btot <- read_processed("benchmark_TOTAL_raw")
  cal  <- read_processed("calendar")
  dates <- as.Date(cal$time)
  for (d in list(hr, grp, div, btot)) stopifnot(identical(as.Date(d$time), dates))
  as_matrix <- function(d, cols = setdiff(names(d), "time")) as.matrix(d[, ..cols])

  X_ctrl  <- list(groups = as_matrix(grp), divisions = as_matrix(div))
  X_bench <- list(TOTAL = as_matrix(btot, paste0(donor_countries, "_TOTAL")),
                  CP111 = as_matrix(grp, paste0(donor_countries, "_CP111")))
  Y_hr <- as_matrix(hr, paste0("HR_", hr_series))
  colnames(Y_hr) <- hr_series

  TT    <- length(dates)
  T0    <- sum(dates <= last_pre)
  month <- cal$month
  block <- cal$hr_block
  vat17 <- cal$impulse_CP111_2017 == 1
  stopifnot(T0 == 216, ncol(X_ctrl$groups) == 1113, ncol(X_ctrl$divisions) == 325,
            !anyNA(Y_hr), sum(vat17) == 1, dates[vat17] == as.Date("2017-01-01"))
  origins <- cv_initial_window:(T0 - cv_horizon)
  stopifnot(length(origins) == 61, max(origins) + cv_horizon <= T0)

  # Croatia: two-block seasonal means on months 1..o (CP111 without January 2017).
  # Returns the deseasonalised series on all months; months after o are used
  # only as the actual values to compare with the forecast.
  hr_deseason <- function(s, o) {
    y   <- Y_hr[, s]
    est <- seq_len(TT) <= o
    if (s == "CP111") est <- est & !vat17
    out <- y
    for (b in 1:2) for (m in 1:12) {
      sel <- block == b & month == m
      out[sel] <- y[sel] - mean(y[sel & est])
    }
    out
  }

  # Controls and benchmark: 12 monthly means on months 1..e; returns rows 1..e
  deseason_ctrl <- function(X, e) {
    X <- X[1:e, , drop = FALSE]
    m <- month[1:e]
    for (mm in 1:12) {
      sel <- m == mm
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    X
  }

  # Lasso with the penalty chosen by BIC (at most n/4 selected series)
  lasso_bic <- function(Xe, ye, Xf, standardize) {
    fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100, standardize = standardize)
    n   <- length(ye)
    rss <- (1 - fit$dev.ratio) * fit$nulldev
    bic <- n * log(rss / n) + fit$df * log(n)
    bic[fit$df > n / 4] <- Inf
    j   <- which.min(bic)
    b   <- fit$beta[, j]
    list(pred = drop(predict(fit, Xf, s = fit$lambda[j])), selected = names(b)[b != 0],
         lambda = fit$lambda[j])
  }

  # PCA with the normalisation F'F / n = I
  pca_fl <- function(Z, k) {
    sv <- svd(Z, nu = k, nv = k)
    list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
  }

  # Bai and Ng (2021), tall-wide algorithm. Croatia sits next to the controls in
  # one panel; after the origin its column is missing and is filled with the
  # common component of the factor model.
  #   p: PCA of the tall block (controls, months 1..e); y: Croatian series, months 1..o
  #   skip: Croatian months treated as missing also before the origin (CP111:
  #     January 2017, the equivalent of the impulse in the other methods)
  #   D: impulse on months 1..e, used only by the projection variant
  # The Croatian series is treated like the controls (standardised with mean and
  # sd up to the origin in the standardised version, only centred otherwise) and
  # brought back to percentage points at the end; the constant makes the mean of
  # the Croatian pre-treatment residual zero.
  bai_ng <- function(p, y, o, tf, standardise, skip = integer(0), D = NULL) {
    k  <- k_divisions
    e  <- nrow(p$Z)
    N  <- ncol(p$Z)
    Ft <- p$u[, 1:k, drop = FALSE] * sqrt(e)                       # 1. tall factors
    Lt <- p$v[, 1:k, drop = FALSE] %*% diag(p$d[1:k], k) / sqrt(e)
    obs <- setdiff(seq_len(o), skip)                               # observed Croatian cells
    mu  <- mean(y[obs])
    sc  <- if (standardise) sd(y[obs]) else 1
    yc  <- (y - mu) / sc

    w   <- pca_fl(cbind(p$Z[obs, , drop = FALSE], yc[obs]), k)     # 2. wide block
    Lw  <- w$L[1:N, , drop = FALSE]
    B   <- solve(crossprod(Lw), crossprod(Lw, Lt))                 # 3. rotation: Lt ~ Lw B
    common <- drop(Ft %*% t(B) %*% w$L[N + 1, ])                   # Croatian common component
    a   <- mean(yc[obs] - common[obs])
    tw  <- mu + sc * (a + common[tf])                              # 4. counterfactual

    # 5. re-estimation: missing cells filled with the tall-wide, one PCA on the full panel
    y_full <- c(yc, a + common[(o + 1):e])
    y_full[skip] <- a + common[skip]
    f  <- pca_fl(cbind(p$Z, y_full - mean(y_full)), k)
    common2 <- drop(f$F %*% f$L[N + 1, ])
    a2 <- mean(yc[obs] - common2[obs])
    reest <- mu + sc * (a2 + common2[tf])

    # projection variant (check only): Croatia on the tall factors = Bai-Wang pre
    X  <- cbind(1, Ft, D)
    b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
    b[is.na(b)] <- 0
    projection <- drop(cbind(1, Ft[tf, , drop = FALSE]) %*% b[1:(k + 1)])

    # rotation diagnostics: uncentred R2 of the control loadings, canonical
    # correlations between tall and wide factors on the observed months
    r2 <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
    cc <- cancor(Ft[obs, , drop = FALSE], w$F)$cor
    list(tw = tw, reest = reest, projection = projection,
         diag = data.table(r2_f1 = r2[1], r2_f2 = r2[2], cc1 = cc[1], cc2 = cc[2]))
  }

  cv_version <- function(standardise) {
    version <- if (standardise) "std" else "nostd"
    fc <- list(); lasso <- list(); diag_bn <- list()
    for (i in seq_along(origins)) {
      o  <- origins[i]
      e  <- o + cv_horizon
      hh <- seq_len(cv_horizon)
      tf <- o + hh
      stopifnot(e <= T0)

      # PCA of the controls on months 1..e
      pca <- Map(function(X, kk) {
        Z  <- scale(deseason_ctrl(X, e), center = TRUE, scale = standardise)
        sv <- svd(Z, nu = kk, nv = kk)
        list(Z = Z, u = sv$u, d = sv$d[1:kk], v = sv$v)
      }, X_ctrl, c(groups = cv_k_max, divisions = k_divisions))

      for (s in hr_series) {
        y_all  <- hr_deseason(s, o)
        y      <- y_all[1:o]
        actual <- y_all[tf]
        # impulse for January 2017 (CP111), only if it falls in the estimation window
        D  <- matrix(numeric(0), e, 0)
        if (s == "CP111" && any(vat17[1:o])) D <- cbind(vat17 = as.numeric(vat17[1:e]))
        Df <- D
        if (ncol(D) > 0) Df[tf, ] <- 0

        save_fc <- function(method, panel, k, forecast) {
          fc[[length(fc) + 1]] <<- data.table(
            origin = i, origin_date = dates[o], series = s, method = method, panel = panel, k = k,
            version = version, h = hh, month = dates[tf], forecast = forecast, actual = actual)
        }
        ols_forecast <- function(R) {
          X  <- cbind(1, R, D)
          Xf <- cbind(1, R, Df)
          b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
          b[is.na(b)] <- 0
          list(pred = drop(Xf[tf, , drop = FALSE] %*% b), res = y - drop(X[1:o, , drop = FALSE] %*% b))
        }

        # Benchmark OLS: the same item in the 25 countries, deseasonalised, not standardised
        save_fc("OLS_benchmark", "benchmark", NA_integer_, ols_forecast(deseason_ctrl(X_bench[[s]], e))$pred)

        # Bai-Wang pre-treatment regression: PCR on the divisions with fixed k
        p  <- pca$divisions
        bw <- ols_forecast(p$u[, 1:k_divisions, drop = FALSE] * sqrt(e))$pred
        save_fc("BaiWang_pre", "divisions", k_divisions, bw)

        # PCR and FarmTreat on the groups, k = 1..40
        p   <- pca$groups
        Uid <- p$Z                               # idiosyncratic residuals, updated with k
        for (k in 1:cv_k_max) {
          Uid <- Uid - p$d[k] * tcrossprod(p$u[, k], p$v[, k])
          r   <- ols_forecast(p$u[, 1:k, drop = FALSE] * sqrt(e))
          save_fc("PCR", "groups", k, r$pred)
          la  <- lasso_bic(Uid[1:o, , drop = FALSE], r$res, Uid[tf, , drop = FALSE], standardize = standardise)
          save_fc("FarmTreat", "groups", k, r$pred + la$pred)
          lasso[[length(lasso) + 1]] <- data.table(
            origin = i, origin_date = dates[o], series = s, k = k, version = version,
            lambda = la$lambda, n_selected = length(la$selected),
            selected_series = paste(la$selected, collapse = ";"))
        }

        # Bai-Ng tall-wide (divisions, k = 2), without and with re-estimation
        bn <- bai_ng(pca$divisions, y, o, tf, standardise,
                     skip = if (s == "CP111") which(vat17[1:o]) else integer(0), D = D)
        save_fc("BaiNg_tw", "divisions", k_divisions, bn$tw)
        save_fc("BaiNg_reest", "divisions", k_divisions, bn$reest)
        diag_bn[[length(diag_bn) + 1]] <- data.table(
          origin = i, origin_date = dates[o], series = s, version = version, bn$diag,
          diff_projection_bw = max(abs(bn$projection - bw)))
      }
      if (i %% 10 == 0 || i == length(origins))
        cat(sprintf("  %s: origin %d/%d (%s)\n", version, i, length(origins), format(dates[o])))
    }
    list(forecasts = rbindlist(fc), lasso = rbindlist(lasso), diag = rbindlist(diag_bn))
  }

  res <- lapply(c(TRUE, FALSE), cv_version)
  fc  <- rbindlist(lapply(res, `[[`, "forecasts"))
  las <- rbindlist(lapply(res, `[[`, "lasso"))
  dbn <- rbindlist(lapply(res, `[[`, "diag"))
  setorder(fc, origin, series, version, method, k, h)
  saveRDS(fc, file.path(out_dir, "cv_forecasts.rds"))
  fwrite(las, file.path(out_dir, "cv_lasso_selection.csv"))
  setorder(dbn, series, version, origin)
  fwrite(copy(dbn)[, diff_projection_bw := NULL], file.path(out_dir, "cv_bai_ng_rotation.csv"))

  # Figure: second canonical correlation between tall and wide factors, by origin
  png(file.path(out_dir, "figures", "bai_ng_canonical_correlation.png"), width = 1600, height = 650, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
  for (s in hr_series) {
    plot(range(dbn$origin_date), c(0, 1), type = "n", xlab = "forecast origin",
         ylab = "2nd canonical correlation", main = paste0(s, ": tall vs wide factors, pre-origin"))
    for (v in c("std", "nostd")) {
      d <- dbn[series == s & version == v]
      lines(d$origin_date, d$cc2, type = "o", pch = 16, cex = 0.5, lwd = 1.5,
            col = if (v == "std") "#1f5fa8" else "#c0392b")
    }
    abline(v = as.Date("2018-07-01"), lty = 2, col = "grey40")
    legend("bottomleft", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"),
           lwd = 1.5, pch = 16, bty = "n")
  }
  invisible(dev.off())

  # Checks
  sink(file.path(out_dir, "checks_cv_forecasts.txt"), split = TRUE)
  cat("Rows:", nrow(fc), "- expected:", length(origins) * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max), "\n\n")
  o1 <- fc[origin == 1]; o61 <- fc[origin == length(origins)]
  ok_dates <- o1$origin_date[1] == as.Date("2014-12-01") && min(o1$month) == as.Date("2015-01-01") &&
    o61$origin_date[1] == as.Date("2019-12-01") && max(o61$month) == as.Date("2022-12-01") &&
    max(fc$month) <= last_pre
  cat("1. Origins: first Dec 2014, last Dec 2019; no month after Dec 2022:", ok_dates, "\n")
  compare_versions <- function(m) {
    w <- dcast(fc[method == m], origin + series + k + h ~ version, value.var = "forecast")
    w[, .(max_abs_diff = max(abs(std - nostd))), by = series][, method := m]
  }
  d_ols <- compare_versions("OLS_benchmark")
  ok_ols <- all(d_ols$max_abs_diff < 1e-10)
  cat("2. Benchmark OLS identical in the two versions:", ok_ols, "\n")
  d_other <- rbindlist(lapply(c("PCR", "FarmTreat", "BaiWang_pre", "BaiNg_tw", "BaiNg_reest"), compare_versions))
  ok_other <- all(d_other$max_abs_diff > 1e-6)
  cat("3. Factor methods differ between the two versions:", ok_other, "\n")
  d_proj <- dbn[, .(max_abs_diff = max(diff_projection_bw)), by = .(series, version)]
  ok_proj <- all(d_proj$max_abs_diff < 1e-10)
  cat("4. Bai-Ng projection variant = Bai-Wang pre:", ok_proj, "\n")

  # Croatian data after the origin replaced by random numbers: Bai-Ng forecasts unchanged
  bai_ng_at_origin <- function(o, s, standardise, Y) {
    e  <- o + cv_horizon
    tf <- o + seq_len(cv_horizon)
    Z  <- scale(deseason_ctrl(X_ctrl$divisions, e), center = TRUE, scale = standardise)
    sv <- svd(Z, nu = k_divisions, nv = k_divisions)
    p  <- list(Z = Z, u = sv$u, d = sv$d[1:k_divisions], v = sv$v)
    D  <- matrix(numeric(0), e, 0)
    if (s == "CP111" && any(vat17[1:o])) D <- cbind(vat17 = as.numeric(vat17[1:e]))
    Y_hr <<- Y
    bn <- bai_ng(p, hr_deseason(s, o)[1:o], o, tf, standardise,
                 skip = if (s == "CP111") which(vat17[1:o]) else integer(0), D = D)
    c(bn$tw, bn$reest)
  }
  Y_true <- Y_hr
  set.seed(2023)
  d_rand <- rbindlist(lapply(c(130, 160), function(o) rbindlist(lapply(hr_series, function(s)
    rbindlist(lapply(c(TRUE, FALSE), function(st) {
      base <- bai_ng_at_origin(o, s, st, Y_true)
      saved <- fc[origin == match(o, origins) & series == s & version == (if (st) "std" else "nostd") &
                  method %in% c("BaiNg_tw", "BaiNg_reest")][order(method == "BaiNg_reest", h), forecast]
      Y_rand <- Y_true
      Y_rand[(o + 1):TT, ] <- matrix(rnorm((TT - o) * ncol(Y_true), sd = 5), TT - o)
      random <- bai_ng_at_origin(o, s, st, Y_rand)
      data.table(origin = format(dates[o]), series = s, version = if (st) "std" else "nostd",
                 diff_saved = max(abs(base - saved)), diff_random = max(abs(base - random)))
    }))))))
  Y_hr <- Y_true
  ok_rand <- all(d_rand$diff_saved < 1e-12) && all(d_rand$diff_random == 0)
  cat("5. Bai-Ng forecasts unchanged with random Croatian data after the origin:", ok_rand, "\n")
  sink()
  stopifnot(ok_dates, ok_ols, ok_other, ok_proj, ok_rand)
}

# -----------------------------------------------------------------------------
# CV errors. Error on the price level at horizon h = sum of the monthly errors
# (actual - forecast) over the first h months; RMSE over the origins and RMSE
# relative to the benchmark, at h = 1, 12, 36. For CP111 the windows whose
# first h months contain January 2017 (VAT change) are dropped.
# Output: output/cv/cv_errors.csv, cv_rmse.csv, figures/error_h12_by_origin.png
# -----------------------------------------------------------------------------
step_cv_errors <- function() {
  out_dir <- file.path(path_output, "cv")
  horizons <- c(1, 12, 36)
  fc <- as.data.table(readRDS(file.path(out_dir, "cv_forecasts.rds")))
  fc[, `:=`(forecast = round(forecast, 6), actual = round(actual, 6),
            origin_date = as.IDate(origin_date), month = as.IDate(month))]
  stopifnot(nrow(fc) == 61 * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max))

  key <- c("origin", "origin_date", "series", "method", "panel", "k", "version")
  setorderv(fc, c(key, "h"))
  fc[, `:=`(level_error = cumsum(actual - forecast), vat_2017 = cumsum(month == as.IDate("2017-01-01")) > 0),
     by = key]
  err <- fc[h %in% horizons, c(key, "h", "month", "level_error", "vat_2017"), with = FALSE]
  setnames(err, "month", "month_h")
  err[, used := series == "TOTAL" | !vat_2017]
  fwrite(copy(err)[, level_error := round(level_error, 6)], file.path(out_dir, "cv_errors.csv"))

  rmse <- err[used == TRUE, .(n_origins = .N, rmse = sqrt(mean(level_error^2))),
              by = .(series, method, panel, k, version, h)]
  rmse <- merge(rmse, rmse[method == "OLS_benchmark", .(series, version, h, rmse_bench = rmse)],
                by = c("series", "version", "h"))
  rmse[, rmse_rel := rmse / rmse_bench][, rmse_bench := NULL]
  setcolorder(rmse, c("series", "method", "panel", "k", "version", "h"))
  setorder(rmse, series, version, method, k, h)
  fwrite(copy(rmse)[, `:=`(rmse = round(rmse, 6), rmse_rel = round(rmse_rel, 6))],
         file.path(out_dir, "cv_rmse.csv"))

  fig <- err[series == "TOTAL" & version == "std" & h == 12 &
             (method %in% c("OLS_benchmark", "BaiWang_pre") | (method == "PCR" & k == 14))]
  colours <- c(OLS_benchmark = "#7f7f7f", BaiWang_pre = "#c0392b", PCR = "#1f5fa8")
  png(file.path(out_dir, "figures", "error_h12_by_origin.png"), width = 1600, height = 800, res = 160)
  par(mar = c(4, 4, 3, 1))
  plot(range(fig$origin_date), range(fig$level_error), type = "n", xlab = "forecast origin",
       ylab = "error on the price level (pp)",
       main = "TOTAL, standardised: 12-month error by origin (actual - forecast)")
  abline(h = 0, col = "grey40")
  for (m in names(colours)) {
    f <- fig[method == m][order(origin_date)]
    lines(f$origin_date, f$level_error, type = "o", pch = 16, cex = 0.6, col = colours[m], lwd = 1.5)
  }
  legend("topleft", c("OLS benchmark", "Bai-Wang pre (divisions, k = 2)", "PCR (groups, k = 14)"),
         col = colours, lwd = 1.5, pch = 16, bty = "n")
  invisible(dev.off())

  n_orig <- err[used == TRUE, .(n = uniqueN(origin)), by = .(series, h)]
  stopifnot(identical(n_orig[series == "TOTAL"][order(h), n], c(61L, 61L, 61L)),
            identical(n_orig[series == "CP111"][order(h), n], c(60L, 49L, 36L)),
            !any(err[used == TRUE & series == "CP111", vat_2017]),
            all(abs(rmse[method == "OLS_benchmark", rmse_rel] - 1) < 1e-12))
}

# -----------------------------------------------------------------------------
# Choice of k for PCR and FarmTreat: minimum of the RMSE of TOTAL at h = 12,
# separately in the two versions; the same k for both methods.
# Output: output/cv/k_choice.csv, figures/k_choice_TOTAL.png
# -----------------------------------------------------------------------------
step_k_choice <- function() {
  out_dir <- file.path(path_output, "cv")
  methods_k <- c("PCR", "FarmTreat")
  r <- fread(file.path(out_dir, "cv_rmse.csv"))[method %in% methods_k]
  stopifnot(setequal(unique(r$k), 1:cv_k_max))

  wide <- dcast(r, version + method + k ~ paste0("rmse_", series, "_h", h), value.var = "rmse")
  rel  <- dcast(r[series == "TOTAL"], version + method + k ~ paste0("rel_TOTAL_h", h), value.var = "rmse_rel")
  wide <- merge(wide, rel, by = c("version", "method", "k"))
  wide[, `:=`(minimum = min(rmse_TOTAL_h12), k_minimum = k[which.min(rmse_TOTAL_h12)]), by = .(version, method)]
  wide[, distance_from_minimum_pct := 100 * (rmse_TOTAL_h12 / minimum - 1)]
  k_min <- unique(wide[, .(version, method, k_minimum)])
  k_same <- k_min[, .(same = uniqueN(k_minimum) == 1, k = k_minimum[1]), by = version]
  wide <- merge(wide, k_same[, .(version, k_chosen = fifelse(same, k, NA_integer_))], by = "version")
  wide[, role := fcase(!is.na(k_chosen) & k == k_chosen, "chosen",
                       !is.na(k_chosen) & abs(k - k_chosen) == 1, "robustness", default = "")]
  wide[, minimum := NULL]
  wide[, version := factor(version, c("std", "nostd"))]
  wide[, method := factor(method, methods_k)]
  setorder(wide, version, method, k)
  setcolorder(wide, c("version", "method", "k", "role", "k_chosen", "k_minimum", "distance_from_minimum_pct",
                      "rmse_TOTAL_h1", "rmse_TOTAL_h12", "rmse_TOTAL_h36", "rel_TOTAL_h1", "rel_TOTAL_h12",
                      "rel_TOTAL_h36", "rmse_CP111_h1", "rmse_CP111_h12", "rmse_CP111_h36"))
  num_cols <- names(wide)[sapply(wide, is.numeric) & !names(wide) %in% c("k", "k_chosen", "k_minimum")]
  fwrite(copy(wide)[, (num_cols) := lapply(.SD, round, 4), .SDcols = num_cols], file.path(out_dir, "k_choice.csv"))

  colours <- c(PCR = "#1f5fa8", FarmTreat = "#c0392b")
  png(file.path(out_dir, "figures", "k_choice_TOTAL.png"), width = 1600, height = 1500, res = 160)
  par(mfrow = c(3, 2), mar = c(4, 4, 3, 1))
  for (hh in c(12, 1, 36)) for (v in c("std", "nostd")) {
    d   <- wide[version == v]
    col <- paste0("rmse_TOTAL_h", hh)
    plot(range(d$k), range(d[[col]]), type = "n", xlab = "k (number of factors)",
         ylab = "RMSE on the price level (pp)",
         main = paste0("TOTAL, h = ", hh, ", ", if (v == "std") "standardised" else "non-standardised"))
    for (m in methods_k) lines(d[method == m, k], d[method == m][[col]], type = "o", pch = 16, cex = 0.5,
                               lwd = 1.5, col = colours[m], lty = if (m == "PCR") 1 else 2)
    ks <- d$k_chosen[1]
    if (!is.na(ks)) abline(v = ks, col = "grey30", lty = 2)
    if (hh == 12) legend("topright", c("PCR", "FarmTreat", if (!is.na(ks)) paste0("chosen k = ", ks)),
                         col = c(colours, "grey30"), lty = c(1, 2, 2), pch = c(16, 16, NA), lwd = 1.5,
                         bty = "n", cex = 0.8)
  }
  invisible(dev.off())
  print(dcast(k_min, version ~ method, value.var = "k_minimum"))
  stopifnot(all(k_same$same))
}

# -----------------------------------------------------------------------------
# CV tables: RMSE of the benchmark and RMSE of the other methods relative to
# the benchmark, with the mean level error in brackets, at h = 1, 12, 36;
# all origins and origins up to June 2018 (before the tall block of Bai-Ng
# contains the 2021-2022 inflation surge).
# Output: output/cv/tables/cv_table_numbers.csv, cv_table_{TOTAL,CP111}[_to_jun2018].tex
# -----------------------------------------------------------------------------
step_cv_tables <- function() {
  out_dir <- file.path(path_output, "cv")
  tab_dir <- file.path(out_dir, "tables")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  k_cv <- unique(fread(file.path(out_dir, "k_choice.csv"))[, .(version, k_chosen)])
  stopifnot(nrow(k_cv) == 2, !anyNA(k_cv$k_chosen))
  k_of <- setNames(k_cv$k_chosen, k_cv$version)
  end_sub <- as.IDate("2018-06-01")
  methods <- data.table(method = c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat", "BaiNg_tw", "BaiNg_reest"),
                        label = c("Benchmark OLS", "Bai-Wang pre", "PCR, CV $k$", "FarmTreat, CV $k$",
                                  "Bai-Ng tall-wide", "Bai-Ng re-estimated"))

  err <- fread(file.path(out_dir, "cv_errors.csv"))
  err[, origin_date := as.IDate(origin_date)]
  err <- err[used == TRUE & method %in% methods$method & (!method %in% c("PCR", "FarmTreat") | k == k_of[version])]
  compute <- function(e, sample) {
    r <- e[, .(n_origins = .N, rmse = sqrt(mean(level_error^2)), mean_error = mean(level_error)),
           by = .(series, method, k, version, h)]
    r <- merge(r, r[method == "OLS_benchmark", .(series, version, h, rmse_bench = rmse)],
               by = c("series", "version", "h"))
    r[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL, sample = sample)]
    r
  }
  num <- rbind(compute(err, "all"), compute(err[origin_date <= end_sub], "to_jun2018"))
  num[, method := factor(method, methods$method)]
  num[, version := factor(version, c("std", "nostd"))]
  setorder(num, sample, series, method, version, h)
  setcolorder(num, c("sample", "series", "method", "k", "version", "h", "n_origins"))
  fwrite(copy(num)[, `:=`(rmse = round(rmse, 4), rmse_rel = round(rmse_rel, 4), mean_error = round(mean_error, 4))],
         file.path(tab_dir, "cv_table_numbers.csv"))

  fmt <- function(x, sign = FALSE) {
    s <- formatC(abs(x), format = "f", digits = 2)
    if (!sign) return(s)
    ifelse(round(x, 2) < 0, paste0("$-$", s), paste0("+", s))
  }
  num[, value := fifelse(method == "OLS_benchmark", rmse, rmse_rel)]
  num[, cell := paste0(fmt(value), " (", fmt(mean_error, TRUE), ")")]
  write_tex <- function(s, smp) {
    t <- num[series == s & sample == smp]
    n <- t[method == "OLS_benchmark" & version == "std"][order(h), n_origins]
    row <- function(m) {
      v <- t[method == m][order(version, h), cell]
      if (m == "OLS_benchmark") v <- c(v[1:3], "\\multicolumn{3}{c}{(same)}")
      paste(c(methods[method == m, label], v), collapse = " & ")
    }
    tex <- c(
      "\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
      "\\begin{tabular}{lcccccc}", "\\toprule",
      " & \\multicolumn{3}{c}{Standardised (main)} & \\multicolumn{3}{c}{Non-standardised} \\\\",
      "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
      "Method & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
      paste0(sapply(methods$method, row), " \\\\"),
      "\\bottomrule", "\\end{tabular}",
      paste0("\\caption{Rolling cross-validation, \\texttt{", s, "}, ",
             if (smp == "all") "all origins" else "origins up to June 2018", " (",
             paste(n, collapse = ", "), " origins at $h = 1, 12, 36$",
             if (s == "CP111") ", excluding the windows that contain January 2017" else "",
             "). Bai-Wang and Bai-Ng on the division panel with $k = 2$, PCR and FarmTreat on the group panel. ",
             "Benchmark: RMSE on the price level (percentage points); other methods: RMSE relative to the ",
             "benchmark (below 1 the method beats it). In brackets the mean error on the price level, actual ",
             "minus forecast (positive: the method underpredicts prices). $k$ of PCR and FarmTreat chosen by ",
             "the CV (RMSE of \\texttt{TOTAL} at $h = 12$): $k = ", k_of[["std"]], "$ standardised, $k = ",
             k_of[["nostd"]], "$ non-standardised.}"),
      paste0("\\label{tab:cv-", tolower(s), if (smp == "all") "" else "-to2018", "}"), "\\end{table}")
    writeLines(tex, file.path(tab_dir, paste0("cv_table_", s, if (smp == "all") "" else "_to_jun2018", ".tex")))
  }
  for (s in c("TOTAL", "CP111")) for (smp in c("all", "to_jun2018")) write_tex(s, smp)

  r08 <- fread(file.path(out_dir, "cv_rmse.csv"))
  c1 <- merge(num[sample == "all", .(series, method = as.character(method), version = as.character(version),
                                     h, rmse, rmse_rel)],
              r08[, .(series, method, version, h, k, rmse08 = rmse, rel08 = rmse_rel)],
              by = c("series", "method", "version", "h"))[
                is.na(k) | fifelse(method %in% c("PCR", "FarmTreat"), k == k_of[version], k == k_divisions)]
  stopifnot(nrow(c1) == 72, max(abs(c1$rmse - c1$rmse08)) < 1e-5)
}

# -----------------------------------------------------------------------------
# FarmTreat lasso and minimum detectable effect.
#   1. series selected by the lasso at the chosen k, and the difference
#      between FarmTreat and PCR forecasts;
#   2. minimum detectable effect = 2.8 x CV RMSE (80% power, 5% two-sided
#      test) on the price level at h = 1, 12, 36; Bai-Ng also on the origins
#      up to June 2018.
# Output: output/cv/tables/lasso_series.csv, lasso_summary.csv, mde.csv,
#         mde_{std,nostd}.tex, lasso_series_std.tex
# -----------------------------------------------------------------------------
step_lasso_mde <- function() {
  out_dir <- file.path(path_output, "cv")
  tab_dir <- file.path(out_dir, "tables")
  z_mde   <- 2.8
  end_sub <- as.IDate("2018-06-01")
  n_origins <- 61
  k_cv <- unique(fread(file.path(out_dir, "k_choice.csv"))[, .(version, k_chosen)])
  k_of <- setNames(k_cv$k_chosen, k_cv$version)

  countries <- c(AT = "Austria", BE = "Belgium", CY = "Cyprus", CZ = "Czechia", DE = "Germany",
                 DK = "Denmark", EE = "Estonia", EL = "Greece", ES = "Spain", FI = "Finland",
                 FR = "France", HU = "Hungary", IE = "Ireland", IT = "Italy", LT = "Lithuania",
                 LU = "Luxembourg", LV = "Latvia", MT = "Malta", NL = "Netherlands", PL = "Poland",
                 PT = "Portugal", RO = "Romania", SE = "Sweden", SI = "Slovenia", SK = "Slovakia")
  stopifnot(setequal(names(countries), donor_countries))
  items <- c(
    CP011 = "Food", CP012 = "Non-alcoholic beverages",
    CP013 = "Services for processing primary goods for food and non-alcoholic beverages",
    CP021 = "Alcoholic beverages", CP023 = "Tobacco", CP031 = "Clothing", CP032 = "Footwear",
    CP041 = "Actual rentals for housing", CP043 = "Maintenance, repair and security of the dwelling",
    CP044 = "Water supply and miscellaneous services relating to the dwelling",
    CP045 = "Electricity, gas and other fuels", CP051 = "Furniture, furnishings and loose carpets",
    CP052 = "Household textiles", CP053 = "Household appliances",
    CP054 = "Glassware, tableware and household utensils", CP055 = "Tools and equipment for house and garden",
    CP056 = "Goods and services for routine household maintenance",
    CP061 = "Medicines and health products", CP062 = "Outpatient care services",
    CP063 = "Inpatient care services", CP064 = "Other health services",
    CP071 = "Purchase of vehicles", CP072 = "Operation of personal transport equipment",
    CP073 = "Passenger transport services", CP074 = "Transport services of goods",
    CP081 = "Information and communication equipment", CP082 = "Software excluding games",
    CP083 = "Information and communication services", CP091 = "Recreational durables",
    CP092 = "Other recreational goods", CP093 = "Garden products and pets",
    CP094 = "Recreational services", CP095 = "Cultural goods", CP096 = "Cultural services",
    CP097 = "Newspapers, books and stationery", CP098 = "Package holidays",
    CP101 = "Early childhood and primary education", CP102 = "Secondary education",
    CP103 = "Post-secondary non-tertiary education", CP104 = "Tertiary education",
    CP105 = "Education not defined by level", CP111 = "Food and beverage serving services",
    CP112 = "Accommodation services", CP121 = "Insurance", CP122 = "Financial services",
    CP131 = "Personal care", CP132 = "Other personal effects", CP133 = "Social protection",
    CP139 = "Other services")
  panel_items <- unique(sub("^[A-Z]{2}_", "", read_processed("series_list")[panel == "groups", series]))
  stopifnot(all(panel_items %in% names(items)))
  series_name <- function(id) paste0(countries[sub("_.*", "", id)], ", ", items[sub("^[A-Z]{2}_", "", id)])

  # 1. FarmTreat lasso
  las <- fread(file.path(out_dir, "cv_lasso_selection.csv"))
  las <- las[k == k_of[version]]
  stopifnot(nrow(las) == n_origins * 2 * 2)
  sel <- las[n_selected > 0, .(id = unlist(strsplit(selected_series, ";"))), by = .(series, version, origin)]
  freq <- sel[, .(origins = .N), by = .(series, version, id)]
  freq[, `:=`(share_origins = origins / n_origins, name = series_name(id), k = k_of[version])]
  setorder(freq, series, -version, -origins, id)
  setcolorder(freq, c("series", "version", "k", "id", "name", "origins", "share_origins"))
  fwrite(copy(freq)[, share_origins := round(share_origins, 3)], file.path(tab_dir, "lasso_series.csv"))

  fc <- as.data.table(readRDS(file.path(out_dir, "cv_forecasts.rds")))
  fc <- fc[method %in% c("PCR", "FarmTreat") & k == k_of[version]]
  dd <- dcast(fc, series + version + origin + h ~ method, value.var = "forecast")
  setorder(dd, series, version, origin, h)
  dd[, d := FarmTreat - PCR][, d_level := cumsum(d), by = .(series, version, origin)]
  diff_or <- dd[, .(mean_abs_month = mean(abs(d)), level_h12 = d_level[h == 12], level_h36 = d_level[h == 36]),
                by = .(series, version, origin)]
  diff_or <- merge(diff_or, las[, .(series, version, origin, n_selected)], by = c("series", "version", "origin"))
  summary_tab <- diff_or[, .(
    k = k_of[version[1]], origins_with_selection = sum(n_selected > 0), share_origins = mean(n_selected > 0),
    series_per_origin_min = if (any(n_selected > 0)) min(n_selected[n_selected > 0]) else 0L,
    series_per_origin_max = max(n_selected),
    diff_mean_abs_month = mean(mean_abs_month),
    diff_mean_abs_month_if_selection = if (any(n_selected > 0)) mean(mean_abs_month[n_selected > 0]) else 0,
    diff_level_h12_mean_abs = mean(abs(level_h12)), diff_level_h12_max_abs = max(abs(level_h12)),
    diff_level_h36_mean_abs = mean(abs(level_h36)), diff_level_h36_max_abs = max(abs(level_h36))),
    by = .(series, version)]
  setorder(summary_tab, series, -version)
  dbl <- names(summary_tab)[sapply(summary_tab, is.double)]
  fwrite(copy(summary_tab)[, (dbl) := lapply(.SD, round, 4), .SDcols = dbl], file.path(tab_dir, "lasso_summary.csv"))

  # 2. Minimum detectable effect
  methods <- c("OLS_benchmark", "FarmTreat", "PCR", "BaiWang_pre", "BaiNg_tw", "BaiNg_reest")
  k_ok <- function(method, k, version)
    fifelse(method %in% c("PCR", "FarmTreat"), k == k_of[version],
            fifelse(method == "OLS_benchmark", is.na(k), k == k_divisions))
  rm_all <- fread(file.path(out_dir, "cv_rmse.csv"))[method %in% methods]
  rm_all <- rm_all[k_ok(method, k, version) %in% TRUE, .(series, method, k, version, h, n_origins, rmse)]
  rm_all[, sample := "all"]
  err <- fread(file.path(out_dir, "cv_errors.csv"))[used == TRUE & method %in% methods]
  err <- err[k_ok(method, k, version) %in% TRUE & as.IDate(origin_date) <= end_sub]
  rm_sub <- err[, .(n_origins = .N, rmse = sqrt(mean(level_error^2))), by = .(series, method, k, version, h)]
  rm_sub[, sample := "to_jun2018"]
  mde <- rbind(rm_all, rm_sub)
  mde[, `:=`(mde = z_mde * rmse, mde_per_month = z_mde * rmse / h)]
  mde[, method := factor(method, methods)]
  setorder(mde, version, series, sample, method, h)
  setcolorder(mde, c("version", "series", "method", "k", "sample", "h", "n_origins", "rmse", "mde", "mde_per_month"))
  dbl <- c("rmse", "mde", "mde_per_month")
  fwrite(copy(mde)[, (dbl) := lapply(.SD, round, 4), .SDcols = dbl], file.path(tab_dir, "mde.csv"))

  fmt <- function(x, d = 1) formatC(x, format = "f", digits = d)
  mde_row <- function(v, s, m, smp, label) {
    x <- mde[version == v & series == s & method == m & sample == smp][order(h)]
    paste0(label, " & ", paste(fmt(x$mde), collapse = " & "), " \\\\")
  }
  write_mde <- function(v) {
    kk <- k_of[[v]]
    body <- unlist(lapply(c("TOTAL", "CP111"), function(s) {
      ts <- paste0("\\texttt{", s, "}")
      c(mde_row(v, s, "OLS_benchmark", "all", paste0(ts, " & Benchmark OLS")),
        mde_row(v, s, "FarmTreat", "all", paste0(" & FarmTreat, groups, $k = ", kk, "$")),
        mde_row(v, s, "PCR", "all", paste0(" & PCR, groups, $k = ", kk, "$")),
        mde_row(v, s, "BaiWang_pre", "all", " & Bai-Wang pre, divisions, $k = 2$"),
        mde_row(v, s, "BaiNg_tw", "all", " & Bai-Ng tall-wide (a)"),
        mde_row(v, s, "BaiNg_tw", "to_jun2018", " & Bai-Ng tall-wide (b)"),
        mde_row(v, s, "BaiNg_reest", "all", " & Bai-Ng re-estimated (a)"),
        mde_row(v, s, "BaiNg_reest", "to_jun2018", " & Bai-Ng re-estimated (b)"),
        "\\midrule")
    }))
    tex <- c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
             "\\begin{tabular}{llccc}", "\\toprule",
             "Series & Specification & Impact ($h=1$) & Dec.~2023 ($h=12$) & Dec.~2025 ($h=36$) \\\\",
             "\\midrule", body,
             "\\multicolumn{2}{l}{Reference: Eurostat, \\texttt{TOTAL}} & 0.04--0.18 & \\multicolumn{2}{c}{ECB: $\\lesssim 0.4$ on annual inflation} \\\\",
             "\\bottomrule", "\\end{tabular}",
             paste0("\\caption{Minimum detectable effect, $2.8 \\times$ CV RMSE (percentage points of the price ",
                    "level; 80\\% power, 5\\% test), ", if (v == "std") "standardised" else "non-standardised",
                    " version. $k$ of PCR and FarmTreat chosen by the CV; Bai-Ng on the division panel with $k = 2$. ",
                    "\\texttt{CP111} excluding the windows that contain January 2017. Bai-Ng: (a) RMSE over all ",
                    "61 origins; (b) only origins up to June 2018 (43 for \\texttt{TOTAL}; 42, 31 and 18 for ",
                    "\\texttt{CP111}), where the factors of the tall and wide blocks coincide.}"),
             paste0("\\label{tab:mde-", v, "}"), "\\end{table}")
    writeLines(tex, file.path(tab_dir, paste0("mde_", v, ".tex")))
  }
  for (v in c("std", "nostd")) write_mde(v)

  tex <- c("\\begin{table}[H]", "\\centering", "\\small", "\\begin{tabular}{l>{\\raggedright\\arraybackslash}p{10cm}r}",
           "\\toprule", "Croatian series & Series selected by the lasso & Origins (of 61) \\\\", "\\midrule")
  for (s in c("TOTAL", "CP111")) {
    f <- freq[series == s & version == "std"]
    n_sel <- summary_tab[series == s & version == "std", origins_with_selection]
    tex <- c(tex, paste0("\\texttt{", s, "} & at least one series & ", n_sel, " \\\\"),
             paste0(" & ", gsub("_", "\\\\_", f$id), ": ", f$name, " & ", f$origins, " \\\\"), "\\midrule")
  }
  tex[length(tex)] <- "\\bottomrule"
  tex <- c(tex, "\\end{tabular}",
           paste0("\\caption{Series selected by the FarmTreat lasso in the CV, standardised version, $k = ",
                  k_of[["std"]], "$: number of origins (of 61) in which each series enters the model.}"),
           "\\label{tab:lasso-std}", "\\end{table}")
  writeLines(tex, file.path(tab_dir, "lasso_series_std.tex"))

  stopifnot(all(merge(sel[, .N, by = .(series, version, origin)],
                      las[n_selected > 0, .(series, version, origin, n_selected)])[, N == n_selected]),
            diff_or[n_selected == 0, max(mean_abs_month)] < 1e-10)
}

# -----------------------------------------------------------------------------
# CP111 (appendix): the CV with three seasonal adjustments, all methods, k as
# chosen by the CV.
#   two_blocks     seasonal means 2005-2012 / from 2013 (main specification)
#   one_set        one set of 12 means over the pre-treatment period
#   one_set_step   one set + a step dummy from 2013 in the regression (equal to
#                  1 also in the forecast months)
# January 2017 is always excluded from the means and enters as an impulse (a
# missing cell for Bai-Ng). Bai-Ng with the step: the step coefficient is
# estimated in the Croatian pre-treatment regression on constant, tall
# factors, impulse and step, removed from the series before the tall-wide and
# added back to the forecast.
# Data, origins and functions are taken from step_cv_forecasts (the part
# before the CV loop). Check: two_blocks reproduces the saved CP111 forecasts.
# Output: output/cv/tables/seasonality_cp111.csv and .tex
# -----------------------------------------------------------------------------
step_cp111_seasonality <- function() {
  code_cv <- step_body("02_cross_validation.R", "step_cv_forecasts")
  start_cv <- which(sapply(code_cv, function(x)
    is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("cv_version"))))
  stopifnot(length(start_cv) == 1)
  for (x in code_cv[seq_len(start_cv - 1)]) eval(x, envir = environment())

  tab_dir <- file.path(out_dir, "tables")
  k_cv <- unique(fread(file.path(out_dir, "k_choice.csv"))[, .(version, k_chosen)])
  k_of <- setNames(k_cv$k_chosen, k_cv$version)
  s <- "CP111"
  variants <- c("two_blocks", "one_set", "one_set_step")
  step2013 <- as.numeric(cal$year >= 2013)

  hr_deseason_one_set <- function(o) {
    y   <- Y_hr[, s]
    est <- seq_len(TT) <= o & !vat17
    out <- y
    for (m in 1:12) out[month == m] <- y[month == m] - mean(y[month == m & est])
    out
  }

  cv_cp111 <- function(standardise) {
    version <- if (standardise) "std" else "nostd"
    kk  <- k_of[[version]]
    out <- list()
    for (i in seq_along(origins)) {
      o  <- origins[i]
      e  <- o + cv_horizon
      tf <- o + seq_len(cv_horizon)
      pca <- Map(function(X, nk) {
        Z  <- scale(deseason_ctrl(X, e), center = TRUE, scale = standardise)
        sv <- svd(Z, nu = nk, nv = nk)
        list(Z = Z, u = sv$u, d = sv$d[1:nk], v = sv$v)
      }, X_ctrl, c(groups = cv_k_max, divisions = k_divisions))
      Xb  <- deseason_ctrl(X_bench[[s]], e)
      pg  <- pca$groups
      Uid <- pg$Z
      for (k in 1:kk) Uid <- Uid - pg$d[k] * tcrossprod(pg$u[, k], pg$v[, k])
      Fg <- pg$u[, 1:kk, drop = FALSE] * sqrt(e)
      pd <- pca$divisions
      Fd <- pd$u[, 1:k_divisions, drop = FALSE] * sqrt(e)

      for (v in variants) {
        y_all <- if (v == "two_blocks") hr_deseason(s, o) else hr_deseason_one_set(o)
        y     <- y_all[1:o]
        D  <- matrix(numeric(0), e, 0)
        if (any(vat17[1:o])) D <- cbind(vat17 = as.numeric(vat17[1:e]))
        Df <- D
        if (ncol(D) > 0) Df[tf, ] <- 0
        G <- if (v == "one_set_step") cbind(step = step2013[1:e]) else matrix(numeric(0), e, 0)
        ols_forecast <- function(R) {
          X  <- cbind(1, R, D, G)
          Xf <- cbind(1, R, Df, G)
          b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
          b[is.na(b)] <- 0
          list(pred = drop(Xf[tf, , drop = FALSE] %*% b), res = y - drop(X[1:o, , drop = FALSE] %*% b), b = b)
        }
        r_pcr <- ols_forecast(Fg)
        la    <- lasso_bic(Uid[1:o, , drop = FALSE], r_pcr$res, Uid[tf, , drop = FALSE], standardize = standardise)
        r_bw  <- ols_forecast(Fd)
        skip  <- which(vat17[1:o])
        if (ncol(G) > 0) {
          g_coef <- r_bw$b[["step"]]
          bn <- bai_ng(pd, y - g_coef * G[1:o, 1], o, tf, standardise, skip = skip, D = D)
          bn$tw    <- bn$tw + g_coef * G[tf, 1]
          bn$reest <- bn$reest + g_coef * G[tf, 1]
        } else {
          bn <- bai_ng(pd, y, o, tf, standardise, skip = skip, D = D)
        }
        fc <- list(OLS_benchmark = ols_forecast(Xb)$pred, BaiWang_pre = r_bw$pred, PCR = r_pcr$pred,
                   FarmTreat = r_pcr$pred + la$pred, BaiNg_tw = bn$tw, BaiNg_reest = bn$reest)
        for (m in names(fc))
          out[[length(out) + 1]] <- data.table(
            variant = v, version = version, origin = i, origin_date = dates[o], method = m,
            k = if (m %in% c("PCR", "FarmTreat")) kk else if (m == "OLS_benchmark") NA_integer_ else k_divisions,
            h = seq_len(cv_horizon), month = dates[tf], forecast = fc[[m]], actual = y_all[tf])
      }
    }
    rbindlist(out)
  }
  p <- rbindlist(lapply(c(TRUE, FALSE), cv_cp111))

  setorder(p, variant, version, method, origin, h)
  p[, `:=`(level_error = cumsum(actual - forecast), vat_2017 = cumsum(month == as.Date("2017-01-01")) > 0),
    by = .(variant, version, method, origin)]
  e <- p[h %in% c(1, 12, 36) & !vat_2017]
  rm <- e[, .(n_origins = .N, rmse = sqrt(mean(level_error^2)), mean_error = mean(level_error)),
          by = .(variant, version, method, k, h)]
  rm <- merge(rm, rm[method == "OLS_benchmark", .(variant, version, h, rmse_bench = rmse)],
              by = c("variant", "version", "h"))
  rm[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL)]
  rm[, `:=`(variant = factor(variant, variants), version = factor(version, c("std", "nostd")),
            method = factor(method, c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat", "BaiNg_tw", "BaiNg_reest")))]
  setorder(rm, version, variant, method, h)
  setcolorder(rm, c("version", "variant", "method", "k", "h", "n_origins"))
  dbl <- c("rmse", "mean_error", "rmse_rel")
  fwrite(copy(rm)[, (dbl) := lapply(.SD, round, 4), .SDcols = dbl], file.path(tab_dir, "seasonality_cp111.csv"))

  fmt <- function(x) formatC(x, format = "f", digits = 2)
  variant_labels <- c(two_blocks = "two blocks (main)", one_set = "one set of means",
                      one_set_step = "one set + 2013 step")
  method_labels <- c(OLS_benchmark = "Benchmark OLS (RMSE)", BaiWang_pre = "Bai-Wang pre", PCR = "PCR",
                     FarmTreat = "FarmTreat", BaiNg_tw = "Bai-Ng tall-wide", BaiNg_reest = "Bai-Ng re-estimated")
  rows <- unlist(lapply(variants, function(v) {
    c(sapply(names(method_labels), function(m) {
      x <- rm[variant == v & method == m][order(version, h)]
      val <- if (m == "OLS_benchmark") x$rmse else x$rmse_rel
      paste0(if (m == "OLS_benchmark") variant_labels[[v]] else "", " & ", method_labels[[m]], " & ",
             paste(fmt(val), collapse = " & "), " \\\\")
    }), "\\midrule")
  }))
  rows[length(rows)] <- "\\bottomrule"
  tex <- c("\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
           "\\begin{tabular}{llcccccc}", "\\toprule",
           " & & \\multicolumn{3}{c}{Standardised} & \\multicolumn{3}{c}{Non-standardised} \\\\",
           "\\cmidrule(lr){3-5}\\cmidrule(lr){6-8}",
           "Seasonal adjustment & Method & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
           rows, "\\end{tabular}",
           paste0("\\caption{\\texttt{CP111}: rolling cross-validation with three seasonal adjustments, excluding ",
                  "the windows that contain January 2017 (60, 49 and 36 origins). Benchmark: RMSE on the price ",
                  "level (percentage points); other methods: RMSE relative to the benchmark with the same seasonal ",
                  "adjustment. PCR and FarmTreat on the group panel with $k = ", k_of[["std"]],
                  "$ (standardised) and $k = ", k_of[["nostd"]], "$ (non-standardised); Bai-Wang and Bai-Ng on the ",
                  "division panel with $k = 2$.}"),
           "\\label{tab:seasonality-cp111}", "\\end{table}")
  writeLines(tex, file.path(tab_dir, "seasonality_cp111.tex"))

  saved <- as.data.table(readRDS(file.path(out_dir, "cv_forecasts.rds")))[series == s]
  saved <- saved[!method %in% c("PCR", "FarmTreat") | k == k_of[version]]
  c1 <- merge(p[variant == "two_blocks", .(version, origin, method, h, forecast, actual)],
              saved[, .(version, origin, method, h, f0 = forecast, a0 = actual)],
              by = c("version", "origin", "method", "h"))
  stopifnot(nrow(c1) == 2 * 61 * 6 * 36, max(abs(c1$forecast - c1$f0)) < 1e-10, max(abs(c1$actual - c1$a0)) == 0,
            all(rm$n_origins == c(60, 49, 36)[match(rm$h, c(1, 12, 36))]))
}

run_step(step_cv_forecasts)
run_step(step_cv_errors)
run_step(step_k_choice)
run_step(step_cv_tables)
run_step(step_lasso_mde)
run_step(step_cp111_seasonality)
