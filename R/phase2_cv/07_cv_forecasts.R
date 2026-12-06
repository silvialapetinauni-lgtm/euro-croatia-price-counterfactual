# =====================================================================
# 07_cv_forecasts.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 2, steps 2.1-2.3 of the outline (design document v2.13, Sec. 10):
# rolling-origin cross-validation on the pre-treatment period only. The script
# saves the FORECASTS month by month; errors, RMSE, choice of k and minimum
# detectable effect (steps 2.4-2.7) are computed afterwards from this file.
#
#   2.1 Scheme: 216 pre months (Jan 2005 - Dec 2022), initial window of 120
#       months, expanding, horizon 36, 61 origins (the first estimates on
#       Jan 2005 - Dec 2014 and forecasts 2015-2017, the last estimates up to
#       Dec 2019 and forecasts 2020-2022).
#       At each origin everything is recomputed from scratch:
#       - Croatia (HR_TOTAL, HR_CP111): two-block seasonal means (2005-2012,
#         from 2013) on the months up to the origin only; for CP111 January
#         2017 is excluded from the January mean and an impulse enters the
#         pre-period regression (only if it falls in the estimation window; in
#         the forecast it is 0). The Croatian series is never standardised.
#       - Controls and benchmark: one set of 12 seasonal means and (controls
#         only) standardisation on the months up to the end of the forecast
#         window (origin + 36); PCA on the same months.
#   2.2 Methods: OLS benchmark (same item in the 25 countries); PCR and FarmTreat
#       on the groups for k = 1..cv_k_max (lasso on the residuals with the
#       penalty chosen by BIC); Bai and Wang pre-period part (PCR on the
#       divisions, k = k_bai_wang fixed). Bai and Ng (2021) tall-wide on the
#       divisions, k = k_bai_wang, without and with re-estimation (Silvia,
#       design document Sec. 9.4; see the function bai_ng).
#   2.3 Two versions, with the standardise option of the same function:
#       standardised controls (std, main) and centred only (nostd).
#       In the lasso glmnet uses standardize = standardise (script 05 left
#       the default TRUE in the non-standardised version too).
#
# Golden rule: no Croatian data after the origin enter the estimates for the
# window (seasonal means, coefficients, lasso); the controls go at most up to
# December 2022, never into the post period.
#
# Input:  data/processed/croatia/hr_raw_inflation.rds
#         data/processed/controls_groups/controls_groups_raw_inflation.rds
#         data/processed/controls_divisions/controls_divisions_raw_inflation.rds
#         data/processed/benchmark/benchmark_TOTAL_raw_inflation.rds
#         (CP111 benchmark: the *_CP111 columns of the groups)
#         data/processed/support/calendar.rds
# Output: output/phase2_cv/cv_forecasts.csv.gz and .rds (format in R/phase2_cv/README.md;
#         csv compressed with gzip: with k up to 40 the csv would be 55 MB)
#         output/phase2_cv/lasso_selection_cv.csv and .rds
#         output/phase2_cv/bai_ng_diagnostics.csv       (Bai and Ng rotation by origin)
#         output/phase2_cv/figures/bai_ng_canonical_correlation.png
#         output/phase2_cv/checks_cv.txt                (checks 1-8 of the report)
# First time: install.packages(c("data.table", "glmnet"))
# Run from the repository root. Time: about 3.5 minutes.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "phase2_cv")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

series_hr <- c("TOTAL", "CP111")

# --- Raw data (monthly changes, not deseasonalised) -------------------------
read_p <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
hr   <- read_p("croatia", "hr_raw_inflation.rds")
grp  <- read_p("controls_groups", "controls_groups_raw_inflation.rds")
div  <- read_p("controls_divisions", "controls_divisions_raw_inflation.rds")
bt   <- read_p("benchmark", "benchmark_TOTAL_raw_inflation.rds")
cal  <- read_p("support", "calendar.rds")

dates <- as.Date(cal$time)
for (d in list(hr, grp, div, bt)) stopifnot(identical(as.Date(d$time), dates))
mat <- function(d, col = setdiff(names(d), "time")) as.matrix(d[, ..col])

X_ctrl <- list(groups = mat(grp), divisions = mat(div))
col_bench_cp111 <- paste0(donor_countries, "_CP111")
X_bench <- list(TOTAL = mat(bt, paste0(donor_countries, "_TOTAL")),
                CP111 = mat(grp, col_bench_cp111))
Y_hr <- mat(hr, paste0("HR_", series_hr))
colnames(Y_hr) <- series_hr

TT    <- length(dates)
T0    <- sum(dates <= last_pre)
month <- cal$month
block <- cal$block_hr
imp17 <- cal$impulse_CP111_2017 == 1
stopifnot(T0 == 216, dates[1] == sample_start, dates[T0] == last_pre,
          ncol(X_ctrl$groups) == 1113, ncol(X_ctrl$divisions) == 325,
          ncol(X_bench$TOTAL) == 25, ncol(X_bench$CP111) == 25,
          !anyNA(Y_hr), !anyNA(X_ctrl$groups), !anyNA(X_ctrl$divisions),
          sum(imp17) == 1, dates[imp17] == as.Date("2017-01-01"))

origins <- cv_initial_window:(T0 - cv_horizon)
stopifnot(length(origins) == 61, max(origins) + cv_horizon <= T0)
cat("Origins:", length(origins), "- first:", format(dates[min(origins)]),
    "- last:", format(dates[max(origins)]), "\n")

# --- Transformations for each window ------------------------------------------
# Croatia: two-block means on months 1..o (CP111 without January 2017).
# Returns the deseasonalised series on all months 1..TT; the months after o
# serve only as the "actual" to compare with the forecast.
hr_deseas <- function(s, o) {
  y   <- Y_hr[, s]
  est <- seq_len(TT) <= o
  if (s == "CP111") est <- est & !imp17
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- block == b & month == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  out
}

# Controls and benchmark: 12 means on months 1..e; returns rows 1..e
deseas_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  m <- month[1:e]
  for (mm in 1:12) {
    sel <- m == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}

# Lasso with the penalty chosen by BIC (as lasso_bic in script 05), but with an
# explicit standardize. Returns the forecast and the selected series.
lasso_bic <- function(Xe, ye, Xf, standardize) {
  fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100,
                standardize = standardize)
  n   <- length(ye)
  rss <- (1 - fit$dev.ratio) * fit$nulldev
  bic <- n * log(rss / n) + fit$df * log(n)
  bic[fit$df > n / 4] <- Inf
  j   <- which.min(bic)
  b   <- fit$beta[, j]
  list(pred = drop(predict(fit, Xf, s = fit$lambda[j])),
       sel = names(b)[b != 0], lambda = fit$lambda[j])
}

# PCA with the Bai and Ng normalisation: Z ~ F L', F'F / n = I
pca_fl <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
}

# Bai and Ng (2021), tall-wide algorithm (design document Sec. 9.4). Croatia sits
# next to the controls in one panel; after the origin its column is missing and is
# filled with the common part of the factor model.
#   p: PCA of the tall block (division controls, months 1..e), as for Bai and Wang
#   y: deseasonalised Croatian series, months 1..o ONLY
#   skip: Croatian months treated as missing even before the origin (CP111:
#     January 2017, the equivalent of the impulse in the other methods)
#   D: impulse on months 1..e (as in ols_fc), used only for the projection
#     variant (check)
# Choices (Silvia, 25 October): Croatia is treated like the controls
# (standardised with mean and sd up to the origin in the std version, only
# centred in the nostd one) and brought back to percentage points at the end; the
# constant makes the mean of the Croatian residual zero in the pre period, like
# the Bai and Wang intercept.
bai_ng <- function(p, y, o, tf, standardise, skip = integer(0), D = NULL) {
  k  <- k_bai_wang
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
  B   <- solve(crossprod(Lw), crossprod(Lw, Lt))                 # 3. Lt ~ Lw B, H = B'
  common <- drop(Ft %*% t(B) %*% w$L[N + 1, ])                   # Croatian common part, months 1..e
  a   <- mean(yc[obs] - common[obs])
  tw  <- mu + sc * (a + common[tf])                              # 4. counterfactual

  # 5. re-estimation: missing cells filled with tall-wide, a single PCA on the complete panel
  y_full <- c(yc, a + common[(o + 1):e])
  y_full[skip] <- a + common[skip]
  f  <- pca_fl(cbind(p$Z, y_full - mean(y_full)), k)
  common2 <- drop(f$F %*% f$L[N + 1, ])
  a2 <- mean(yc[obs] - common2[obs])
  reest <- mu + sc * (a2 + common2[tf])

  # projection variant (not saved): Croatian pre period on the tall factors = Bai and Wang pre
  X  <- cbind(1, Ft, D)
  b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
  b[is.na(b)] <- 0
  projection <- drop(cbind(1, Ft[tf, , drop = FALSE]) %*% b[1:(k + 1)])

  # rotation diagnostic: (uncentred) R2 of the control loadings by factor
  # and canonical correlations between tall and wide factors in the observed months
  r2 <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
  cc <- cancor(Ft[obs, , drop = FALSE], w$F)$cor
  list(tw = tw, reest = reest, projection = projection,
       diag = data.table(r2_f1 = r2[1], r2_f2 = r2[2], cc1 = cc[1], cc2 = cc[2]))
}

# --- One version of the CV ------------------------------------------------------
cv_version <- function(standardise) {
  version <- if (standardise) "std" else "nostd"
  fc    <- list()
  lasso <- list()
  diag_bn <- list()
  t_start <- Sys.time()
  for (i in seq_along(origins)) {
    o  <- origins[i]
    e  <- o + cv_horizon
    hh <- seq_len(cv_horizon)
    tf <- o + hh                          # forecast months
    stopifnot(e <= T0)

    # PCA of the controls on months 1..e
    pca <- Map(function(X, kk) {
      Z  <- scale(deseas_ctrl(X, e), center = TRUE, scale = standardise)
      sv <- svd(Z, nu = kk, nv = kk)
      list(Z = Z, u = sv$u, d = sv$d[1:kk], v = sv$v)
    }, X_ctrl, c(groups = cv_k_max, divisions = k_bai_wang))

    for (s in series_hr) {
      y_all  <- hr_deseas(s, o)
      y      <- y_all[1:o]
      actual <- y_all[tf]
      # January 2017 impulse for CP111, only if it falls in the estimation window
      D  <- matrix(numeric(0), e, 0)
      if (s == "CP111" && any(imp17[1:o])) D <- cbind(imp17 = as.numeric(imp17[1:e]))
      Df <- D
      if (ncol(D) > 0) Df[tf, ] <- 0

      store <- function(method, panel, k, forecast) {
        fc[[length(fc) + 1]] <<- data.table(
          origin = i, origin_date = dates[o], series = s, method = method,
          panel = panel, k = k, version = version, h = hh,
          month = dates[tf], forecast = forecast, actual = actual)
      }
      ols_fc <- function(R) {
        X  <- cbind(1, R, D)
        Xf <- cbind(1, R, Df)
        b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
        b[is.na(b)] <- 0
        list(pred = drop(Xf[tf, , drop = FALSE] %*% b),
             res  = y - drop(X[1:o, , drop = FALSE] %*% b))
      }

      # OLS benchmark: the same item in the 25 countries, deseasonalised, not standardised
      store("OLS_benchmark", "benchmark", NA_integer_,
            ols_fc(deseas_ctrl(X_bench[[s]], e))$pred)

      # Bai and Wang, pre-period part: PCR on the divisions with fixed k
      p <- pca$divisions
      bw <- ols_fc(p$u[, 1:k_bai_wang, drop = FALSE] * sqrt(e))$pred
      store("BaiWang_pre", "divisions", k_bai_wang, bw)

      # PCR and FarmTreat on the groups, k = 1..cv_k_max
      p   <- pca$groups
      Uid <- p$Z                           # idiosyncratic residuals, updated with k
      for (k in 1:cv_k_max) {
        Uid <- Uid - p$d[k] * tcrossprod(p$u[, k], p$v[, k])
        r   <- ols_fc(p$u[, 1:k, drop = FALSE] * sqrt(e))
        store("PCR", "groups", k, r$pred)
        la  <- lasso_bic(Uid[1:o, , drop = FALSE], r$res, Uid[tf, , drop = FALSE],
                         standardize = standardise)
        store("FarmTreat", "groups", k, r$pred + la$pred)
        lasso[[length(lasso) + 1]] <- data.table(
          origin = i, origin_date = dates[o], series = s, k = k, version = version,
          lambda = la$lambda, n_selected = length(la$sel),
          selected_series = paste(la$sel, collapse = ";"))
      }

      # Bai and Ng tall-wide (divisions, k = k_bai_wang), without and with re-estimation.
      # For CP111 January 2017, if it falls in the estimation window, is a missing cell.
      bn <- bai_ng(pca$divisions, y, o, tf, standardise,
                   skip = if (s == "CP111") which(imp17[1:o]) else integer(0),
                   D = D)
      store("BaiNg_tw", "divisions", k_bai_wang, bn$tw)
      store("BaiNg_reest", "divisions", k_bai_wang, bn$reest)
      diag_bn[[length(diag_bn) + 1]] <- data.table(
        origin = i, origin_date = dates[o], series = s, version = version, bn$diag,
        diff_projection_bw = max(abs(bn$projection - bw)))
    }
    if (i %% 10 == 0 || i == length(origins))
      cat(sprintf("  %s: origin %d/%d (%s) - %s\n", version, i, length(origins),
                  format(dates[o]), format(Sys.time() - t_start, digits = 3)))
  }
  list(forecasts = rbindlist(fc), lasso = rbindlist(lasso), diag = rbindlist(diag_bn))
}

res <- lapply(c(TRUE, FALSE), cv_version)
fc  <- rbindlist(lapply(res, `[[`, "forecasts"))
las <- rbindlist(lapply(res, `[[`, "lasso"))
dbn <- rbindlist(lapply(res, `[[`, "diag"))
setorder(fc, origin, series, version, method, k, h)

# For check 6: the forecasts already in the previous file (if there is one)
file_fc <- file.path(out_dir, "cv_forecasts.rds")
fc_old <- if (file.exists(file_fc)) as.data.table(readRDS(file_fc)) else NULL

saveRDS(fc, file_fc)
saveRDS(las,  file.path(out_dir, "lasso_selection_cv.rds"))
fwrite(copy(fc)[, `:=`(forecast = round(forecast, 6), actual = round(actual, 6))],
       file.path(out_dir, "cv_forecasts.csv.gz"))
fwrite(las, file.path(out_dir, "lasso_selection_cv.csv"))
setorder(dbn, series, version, origin)
fwrite(copy(dbn)[, diff_projection_bw := NULL], file.path(out_dir, "bai_ng_diagnostics.csv"))

# Figure: 2nd canonical correlation between tall and wide factors, by origin. Horizontal
# line: threshold 1/sqrt(2) = 0.71 of the rule for the final estimation
# (docs/pre_registered_choices.md, section 2); vertical line: July 2018.
dir.create(file.path(out_dir, "figures"), showWarnings = FALSE)
png(file.path(out_dir, "figures", "bai_ng_canonical_correlation.png"), width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (s in series_hr) {
  plot(range(dbn$origin_date), c(0, 1), type = "n", xlab = "forecast origin",
       ylab = "2nd canonical correlation", main = paste0(s, ": tall vs wide factors, pre-origin"))
  for (v in c("std", "nostd")) {
    d <- dbn[series == s & version == v]
    lines(d$origin_date, d$cc2, type = "o", pch = 16, cex = 0.5, lwd = 1.5,
          col = if (v == "std") "#1f5fa8" else "#c0392b")
  }
  abline(v = as.Date("2018-07-01"), lty = 2, col = "grey40")
  abline(h = 1 / sqrt(2), lty = 3, lwd = 1.5, col = "grey20")
  legend("bottomleft", c("standardised", "non-standardised", "threshold 0.71 (decision rule)"),
         col = c("#1f5fa8", "#c0392b", "grey20"), lwd = 1.5, lty = c(1, 1, 3), pch = c(16, 16, NA),
         bty = "n")
}
invisible(dev.off())

# --- Checks ---------------------------------------------------------------------
sink(file.path(out_dir, "checks_cv.txt"), split = TRUE)
cat("=== Checks of 07_cv_forecasts.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")
cat("Rows:", nrow(fc), "- expected:",
    length(origins) * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max), "\n")
cat("Methods:", paste(fc[, .N, by = method][, paste0(method, " (", N, ")")], collapse = ", "), "\n\n")

cat("2. Origin dates\n")
o1 <- fc[origin == 1]; o61 <- fc[origin == length(origins)]
cat("   first origin: estimation ", format(sample_start), " - ", format(o1$origin_date[1]),
    ", forecast ", format(min(o1$month)), " - ", format(max(o1$month)), "\n", sep = "")
cat("   last origin: estimation ", format(sample_start), " - ", format(o61$origin_date[1]),
    ", forecast ", format(min(o61$month)), " - ", format(max(o61$month)), "\n", sep = "")
ok2 <- o1$origin_date[1] == as.Date("2014-12-01") && min(o1$month) == as.Date("2015-01-01") &&
       max(o1$month) == as.Date("2017-12-01") && o61$origin_date[1] == as.Date("2019-12-01") &&
       min(o61$month) == as.Date("2020-01-01") && max(o61$month) == as.Date("2022-12-01") &&
       max(fc$month) <= last_pre
cat("   outcome:", if (ok2) "OK" else "FAILED", "\n\n")

compare <- function(met) {
  w <- dcast(fc[method == met], origin + series + k + h ~ version, value.var = "forecast")
  w[, .(max_abs_diff = max(abs(std - nostd))), by = series]
}
cat("3. OLS benchmark: maximum difference between the std and nostd forecasts\n")
d3 <- compare("OLS_benchmark"); print(d3, row.names = FALSE)
ok3 <- all(d3$max_abs_diff < 1e-10)
cat("   outcome:", if (ok3) "OK (identical)" else "FAILED", "\n\n")

cat("4. PCR, FarmTreat, Bai and Wang pre and Bai and Ng: maximum difference between std and nostd\n")
d4 <- rbindlist(lapply(c("PCR", "FarmTreat", "BaiWang_pre", "BaiNg_tw", "BaiNg_reest"), function(m)
  compare(m)[, method := m]))
print(d4, row.names = FALSE)
ok4 <- all(d4$max_abs_diff > 1e-6)
cat("   outcome:", if (ok4) "OK (different)" else "FAILED", "\n")
cat("   Contribution of the lasso (FarmTreat - PCR), mean absolute value:\n")
ft <- merge(fc[method == "FarmTreat"], fc[method == "PCR", .(origin, series, k, version, h, pcr = forecast)],
            by = c("origin", "series", "k", "version", "h"))
print(dcast(ft[, .(contribution = mean(abs(forecast - pcr))), by = .(series, version)],
            series ~ version, value.var = "contribution"), row.names = FALSE, digits = 3)
cat("   Origins with at least one series selected by the lasso (k = 14):\n")
print(dcast(las[k == 14, .(share = mean(n_selected > 0)), by = .(series, version)],
            series ~ version, value.var = "share"), row.names = FALSE, digits = 3)
cat("\n")

cat("5. RMSE on the level (sum of the monthly errors), TOTAL, k = 14, std\n")
cat("   v2.8 reference: PCR = FarmTreat 0.24 / 0.41 / 0.90 at h = 1 / 12 / 36\n")
fc[, err_lev := cumsum(actual - forecast), by = .(origin, series, method, k, version)]
rm5 <- fc[series == "TOTAL" & version == "std" & h %in% c(1, 12, 36) &
          (method %in% c("OLS_benchmark", "BaiWang_pre", "BaiNg_tw", "BaiNg_reest") | k == 14),
          .(rmse = sqrt(mean(err_lev^2))), by = .(method, k, h)]
print(dcast(rm5, method + k ~ paste0("h", h), value.var = "rmse"), row.names = FALSE, digits = 3)
r14 <- rm5[method == "PCR" & k == 14]
ok5 <- abs(r14[h == 12, rmse] - 0.41) < 0.05 && abs(r14[h == 36, rmse] - 0.90) < 0.10
cat("   outcome:", if (ok5) "OK (close to v2.8)" else "TO BE CHECKED", "\n\n")

cat("6. Methods already in the previous file: maximum difference with the new forecasts\n")
if (is.null(fc_old)) {
  ok6 <- NA
  cat("   no previous file\n\n")
} else {
  cv6 <- merge(fc_old[, .(origin, series, method, k, version, h, forecast_old = forecast, actual_old = actual)],
               fc[, .(origin, series, method, k, version, h, forecast, actual)],
               by = c("origin", "series", "method", "k", "version", "h"))
  d6 <- cv6[, .(rows = .N, max_diff_forecast = max(abs(forecast - forecast_old)),
                max_diff_actual = max(abs(actual - actual_old))), by = method]
  print(d6, row.names = FALSE)
  ok6 <- nrow(cv6) == nrow(fc_old) && all(d6$max_diff_forecast == 0) && all(d6$max_diff_actual == 0)
  cat("   outcome:", if (ok6) "OK (identical)" else "FAILED", "\n\n")
}

cat("7. Bai and Ng, projection variant (Croatian pre period on the tall factors) = Bai and Wang pre\n")
d7 <- dbn[, .(max_abs_diff = max(diff_projection_bw)), by = .(series, version)]
print(d7, row.names = FALSE, digits = 3)
ok7 <- all(d7$max_abs_diff < 1e-10)
cat("   outcome:", if (ok7) "OK (coincides)" else "FAILED", "\n")
cat("   Rotation (mean over origins; uncentred R2, tall-wide canonical correlations in the pre period):\n")
dbn[, period := fifelse(origin_date < as.Date("2018-07-01"), "to Jun 2018", "from Jul 2018")]
print(dbn[, .(r2_f1 = mean(r2_f1), r2_f2 = mean(r2_f2), cc1 = mean(cc1), cc2 = mean(cc2), min_cc2 = min(cc2)),
          by = .(series, version, period)], row.names = FALSE, digits = 3)
cat("   Distance Bai and Ng - Bai and Wang pre, mean absolute value (pp per month):\n")
bn7 <- merge(fc[method %in% c("BaiNg_tw", "BaiNg_reest")],
             fc[method == "BaiWang_pre", .(origin, series, version, h, bw = forecast)],
             by = c("origin", "series", "version", "h"))
bn7[, period := fifelse(origin_date < as.Date("2018-07-01"), "to Jun 2018", "from Jul 2018")]
print(dcast(bn7[, .(d = mean(abs(forecast - bw))), by = .(series, version, method, period)],
            series + version + method ~ period, value.var = "d"), row.names = FALSE, digits = 3)
cat("\n")

# Firewall: with the Croatian data after the origin replaced by random numbers, the
# Bai and Ng forecasts do not change (origins t = 130 and 160, as in the manual test
# done for the other methods: January 2017 in the forecast and in the estimation)
bai_ng_origin <- function(o, s, standardise) {
  e  <- o + cv_horizon
  tf <- o + seq_len(cv_horizon)
  Z  <- scale(deseas_ctrl(X_ctrl$divisions, e), center = TRUE, scale = standardise)
  sv <- svd(Z, nu = k_bai_wang, nv = k_bai_wang)
  p  <- list(Z = Z, u = sv$u, d = sv$d[1:k_bai_wang], v = sv$v)
  D  <- matrix(numeric(0), e, 0)
  if (s == "CP111" && any(imp17[1:o])) D <- cbind(imp17 = as.numeric(imp17[1:e]))
  bn <- bai_ng(p, hr_deseas(s, o)[1:o], o, tf, standardise,
               skip = if (s == "CP111") which(imp17[1:o]) else integer(0), D = D)
  c(bn$tw, bn$reest)
}
cat("8. Bai and Ng firewall: Croatian data after the origin replaced by random numbers\n")
Y_true <- Y_hr
set.seed(2023)
d8 <- rbindlist(lapply(c(130, 160), function(o) rbindlist(lapply(series_hr, function(s)
  rbindlist(lapply(c(TRUE, FALSE), function(st) {
    Y_hr <<- Y_true
    base <- bai_ng_origin(o, s, st)
    saved <- fc[origin == match(o, origins) & series == s & version == (if (st) "std" else "nostd") &
                method %in% c("BaiNg_tw", "BaiNg_reest")][order(method == "BaiNg_reest", h), forecast]
    Y_hr[(o + 1):TT, ] <<- matrix(rnorm((TT - o) * ncol(Y_hr), sd = 5), TT - o)
    random <- bai_ng_origin(o, s, st)
    Y_hr <<- Y_true
    data.table(origin = format(dates[o]), series = s, version = if (st) "std" else "nostd",
               diff_vs_saved = max(abs(base - saved)), diff_vs_random = max(abs(base - random)))
  }))))))
Y_hr <- Y_true
print(d8, row.names = FALSE)
ok8 <- all(d8$diff_vs_saved < 1e-12) && all(d8$diff_vs_random == 0)
cat("   outcome:", if (ok8) "OK (identical)" else "FAILED", "\n\n")

cat("Golden rule: last month (controls or Croatian actual) touched by the CV =", format(max(fc$month)),
    "(<= December 2022)\n")
cat("\nSummary: 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4, "| 5 =", ok5, "| 6 =", ok6, "| 7 =", ok7,
    "| 8 =", ok8, "\n")
sink()
