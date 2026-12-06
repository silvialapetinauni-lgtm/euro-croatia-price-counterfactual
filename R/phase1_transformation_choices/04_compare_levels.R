# =====================================================================
# 04_compare_levels.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Comparison between two ECOICOP aggregation levels for the CONTROLS:
#   - groups    (e.g. CP011), 1,113 series
#   - divisions (e.g. CP01),    325 series
# suggested by Prof. Barigozzi (October 2026). The Croatian outcomes are
# always TOTAL and CP111 (restaurants and cafes, group level).
#
# What it does (same order as the discussion of 14-15 October):
#   0. builds the two control panels (complete series Dec 2004 - Dec 2025)
#   1. variability of the series (before standardisation)
#   2. eigenvalues, explained variance, eigenvalue gaps, k of Bai and Ng and of
#      Ahn and Horenstein
#   3. strength of the first 5 factors (on how many series, countries and items they load)
#   4. "block" residual correlation (same country, same division)
#   5. rolling cross-validation (61 origins, as in v2.8 of the design document):
#      OLS benchmark, PCR (= Bai and Wang pre-period model), FarmTreat
#   6. stability of the control loadings (generalised correlation)
#
# Uses ONLY the controls and, for Croatia, ONLY the pre-treatment period:
# no Croatian information after December 2022.
#
# Input:   data/raw/hicp_minr_I25.rds   (downloaded by R/phase1_data/01_download_hicp.R)
# Output:  output/phase1_transformation_choices/levels/*.csv
#          output/phase1_transformation_choices/levels/summary.txt
#          output/phase1_transformation_choices/levels/levels_scree.png
#
# First time: install.packages(c("data.table", "glmnet"))
# Run from the repository root (like the other scripts).
# Indicative time: 5-10 minutes (the long part is the FarmTreat lasso).
# =====================================================================

library(data.table)
library(glmnet)

out_dir <- "output/phase1_transformation_choices/levels"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# --- Parameters (from design document v2.9) ---------------------------
eu27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
           "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
donor <- setdiff(eu27, c("HR", "BG"))      # 25 control countries

series_hr <- c("TOTAL", "CP111")
dec04     <- as.Date("2004-12-01")
end_pre   <- as.Date("2022-12-01")
end_post  <- as.Date("2025-12-01")

k_max      <- 15                     # as bai_ng_kmax in config.R
cv_init    <- 120                    # months in the first estimation window
cv_h       <- 36                     # horizon = T1
H          <- c(1, 12, 36)           # horizons reported
k_farmtreat <- c(1, 2, 3, 5, 10, 14, 15)   # k at which FarmTreat is also estimated
run_farmtreat <- TRUE                # FALSE for a quick run (PCR and benchmark only)
rule_threshold <- 0.05               # proposed rule: divisions if the RMSE at h = 12
                                     # does not worsen by more than 5% (to be agreed by the group)

# --- 0. Panels ---------------------------------------------------------
cat("Loading data...\n")
h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
h[, values := as.numeric(values)]
h[, time := as.Date(paste0(time, "-01"))]
h <- h[geo %in% c(donor, "HR") & time >= dec04 & time <= end_post]
h[, level := fcase(coicop18 == "TOTAL",            "total",
                   grepl("^CP[0-9]{2}$", coicop18), "division",
                   grepl("^CP[0-9]{3}$", coicop18), "group",
                   default = NA_character_)]
h <- h[!is.na(level)]
h[, id := paste(geo, coicop18, sep = "_")]
stopifnot(h[, .N, by = .(id, time)][, all(N == 1)])

level_months <- seq(dec04, end_post, by = "month")        # 253 levels -> 252 changes
comp <- h[, .(complete = .N == length(level_months) && all(!is.na(values) & values > 0)),
          by = .(id, geo, coicop18, level)]

ctrl <- list(
  division = comp[complete & geo %in% donor & level == "division", id],
  group    = comp[complete & geo %in% donor & level == "group",    id])
id_hr <- paste0("HR_", series_hr)
stopifnot(all(comp[id %in% id_hr, complete]))
bench_ids <- lapply(setNames(series_hr, series_hr), function(s)
  comp[complete & geo %in% donor & coicop18 == s, id])
cat("Complete controls: divisions =", length(ctrl$division),
    "- groups =", length(ctrl$group), "(expected 325 and 1,113)\n")

all_ids <- unique(c(unlist(ctrl), id_hr, unlist(bench_ids)))
w <- dcast(h[id %in% all_ids], time ~ id, value.var = "values")
setorder(w, time)
L <- as.matrix(w[, ..all_ids])
infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
dates <- w$time[-1]
TT    <- nrow(infl)
T0    <- sum(dates <= end_pre)
month <- as.integer(format(dates, "%m"))
year  <- as.integer(format(dates, "%Y"))
stopifnot(TT == 252, T0 == 216, !anyNA(infl))

# How many groups per division (consistency check between the two levels)
gr <- unique(sub("^[A-Z]{2}_", "", ctrl$group))
dv <- unique(sub("^[A-Z]{2}_", "", ctrl$division))
structure_tab <- data.table(division = dv,
                            n_groups = sapply(dv, function(d) sum(startsWith(gr, d))))
fwrite(structure_tab, file.path(out_dir, "0_groups_per_division.csv"))

# --- Functions -----------------------------------------------------------
# Removes the mean of each calendar month, computed on the rows 'use'
deseas <- function(X, use) {
  X <- as.matrix(X)
  for (m in 1:12) {
    sel <- month == m
    mu  <- colMeans(X[use & sel, , drop = FALSE])
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, mu)
  }
  X
}

vat_t <- which(dates == as.Date("2017-01-01"))   # VAT on restaurants (CP111)

# Croatian series deseasonalised with the means of the first 'o' months only (estimation):
# TOTAL with the 2013 break; CP111 without January 2017 (VAT). As in 03_transform_data.R
hr_y <- function(s, o) {
  y   <- infl[, paste0("HR_", s)]
  est <- seq_len(TT) <= o
  excluded <- if (s == "CP111") seq_len(TT) == vat_t else rep(FALSE, TT)
  out <- y
  regimes <- if (s == "TOTAL") list(year < 2013, year >= 2013) else list(rep(TRUE, TT))
  for (reg in regimes) for (m in 1:12) {
    ss <- reg & month == m
    out[ss] <- y[ss] - mean(y[ss & est & !excluded])
  }
  out
}

# Dummies of the Croatian regressions: for CP111 a step from 2013 and a January 2017 impulse
dummies <- function(s) {
  if (s == "CP111") cbind(step = as.numeric(year >= 2013),
                          vat2017 = as.numeric(seq_len(TT) == vat_t))
  else matrix(0, TT, 0)
}

ols_pred <- function(X, y, o, e) {
  b <- lm.fit(X[1:o, , drop = FALSE], y[1:o])$coefficients
  b[is.na(b)] <- 0
  list(pred = drop(X[(o + 1):e, , drop = FALSE] %*% b),
       res  = drop(y[1:o] - X[1:o, , drop = FALSE] %*% b))
}

# Lasso with the penalty chosen by BIC (as in FarmTreat); to avoid a degenerate
# BIC close to interpolation, only models with df <= n/4 are considered
lasso_bic <- function(Xe, ye, Xf) {
  fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100)
  n   <- length(ye)
  rss <- (1 - fit$dev.ratio) * fit$nulldev
  bic <- n * log(rss / n) + fit$df * log(n)
  bic[fit$df > n / 4] <- Inf
  j <- which.min(bic)
  list(pred = drop(predict(fit, Xf, s = fit$lambda[j])), df = fit$df[j])
}

gen_corr <- function(L1, L2)   # generalised correlation (Pelger and Xiong, 2022): between 0 and k
  sum(diag(solve(crossprod(L1), crossprod(L1, L2)) %*% solve(crossprod(L2), crossprod(L2, L1))))

# --- 1-4 and 6. Structural diagnostics ---------------------------------
variab <- eigvals <- criteria <- strength <- resid_blocks <- stabil <- list()
png("output/phase1_transformation_choices/levels/levels_scree.png", width = 1000, height = 450)
par(mfrow = c(1, 2))

for (l in names(ctrl)) {
  ids <- ctrl[[l]]; N <- length(ids)
  Xd  <- deseas(infl[, ids], rep(TRUE, TT))        # controls: means over the whole sample
  sdv <- apply(Xd, 2, sd)
  q   <- quantile(sdv, c(.1, .5, .9))
  variab[[l]] <- data.table(level = l, N = N, sd_p10 = q[1], sd_p50 = q[2], sd_p90 = q[3],
                            p90_over_p10 = q[3] / q[1], max_over_min = max(sdv) / min(sdv),
                            top10 = paste(names(sort(sdv, decreasing = TRUE))[1:10], collapse = " "))

  Z  <- scale(Xd)
  sv <- svd(Z, nu = k_max, nv = k_max)
  ev <- sv$d^2 / (TT - 1)
  eigvals[[l]] <- data.table(level = l, k = 1:8, eigenvalue_over_N = ev[1:8] / N,
                             cumulative_share = cumsum(ev)[1:8] / sum(ev),
                             ratio_k_k1 = ev[1:8] / ev[2:9])
  Vk   <- sapply(0:k_max, function(k) sum(sv$d[(k + 1):length(sv$d)]^2) / (N * TT))
  icp2 <- log(Vk) + (0:k_max) * (N + TT) / (N * TT) * log(min(N, TT))
  criteria[[l]] <- data.table(level = l, k_bai_ng_icp2 = which.min(icp2) - 1,
                              k_ahn_horenstein = which.max(ev[1:k_max] / ev[2:(k_max + 1)]))
  plot(ev[1:20] / sum(ev), type = "b", pch = 19, xlab = "component", ylab = "variance share",
       main = paste0("Controls: ", l, " (N = ", N, ")"))

  # 3. factor strength: R2 of each series on factor j alone
  ctry <- sub("_.*", "", ids); item <- sub("^[A-Z]{2}_", "", ids)
  Fj <- sv$u[, 1:5] * sqrt(TT)
  r2 <- cor(Fj, Z)^2
  strength[[l]] <- rbindlist(lapply(1:5, function(j) {
    r <- r2[j, ]; sel <- r > 0.05
    pc <- tapply(r, ctry, sum); pv <- tapply(r, item, sum)
    data.table(level = l, factor = j, series_r2_above_005 = sum(sel), series_share = mean(sel),
               countries = length(unique(ctry[sel])),
               top_country = names(which.max(pc)), top_country_share = max(pc) / sum(r),
               top_item = names(which.max(pv)), top_item_share = max(pv) / sum(r))
  }))

  # 4. block residuals
  same_country <- outer(ctry, ctry, "==")
  divi <- substr(item, 1, 4); same_div <- outer(divi, divi, "==")
  resid_blocks[[l]] <- rbindlist(lapply(c(3, 4), function(k) {
    E <- Z - sv$u[, 1:k] %*% diag(sv$d[1:k], nrow = k) %*% t(sv$v[, 1:k])
    C <- abs(cor(E)); diag(C) <- NA
    d <- data.table(level = l, k = k,
                    same_country = mean(C[same_country], na.rm = TRUE),
                    different_countries = mean(C[!same_country], na.rm = TRUE))
    if (l == "group") d[, `:=`(
      same_country_same_div        = mean(C[same_country & same_div], na.rm = TRUE),
      same_country_different_div   = mean(C[same_country & !same_div], na.rm = TRUE),
      different_countries_same_div = mean(C[!same_country & same_div], na.rm = TRUE))]
    d
  }), fill = TRUE)

  # 6. loading stability (descriptive). Reference comparison:
  #    2005-2012 against 2013-2020 (how much they change "normally")
  loadings <- function(rows, k) { sv2 <- svd(scale(Xd[rows, ]), nu = 0, nv = k)
                                  sv2$v %*% diag(sv2$d[1:k], nrow = k) }
  periods <- list(
    reference_2005_12_vs_2013_20 = list(year <= 2012, year >= 2013 & year <= 2020),
    pre_2005_20_vs_2021_25       = list(year <= 2020, year >= 2021))
  stabil[[l]] <- rbindlist(lapply(names(periods), function(p) rbindlist(lapply(c(1, 3, 5), function(k)
    data.table(level = l, comparison = p, k = k,
               generalised_corr = gen_corr(loadings(periods[[p]][[1]], k),
                                           loadings(periods[[p]][[2]], k)))))))
}
dev.off()

fwrite(rbindlist(variab),   file.path(out_dir, "1_variability.csv"))
fwrite(rbindlist(eigvals),  file.path(out_dir, "2_eigenvalues.csv"))
fwrite(rbindlist(criteria), file.path(out_dir, "2_k_criteria.csv"))
fwrite(rbindlist(strength), file.path(out_dir, "3_factor_strength.csv"))
fwrite(rbindlist(resid_blocks, fill = TRUE), file.path(out_dir, "4_residual_blocks.csv"))
fwrite(rbindlist(stabil),   file.path(out_dir, "6_loading_stability.csv"))
cat("Structural diagnostics saved.\n")

# --- 5. Rolling cross-validation ------------------------------------------
# Origin o = number of estimation months (120, ..., 180): estimation on 1..o, forecast on o+1..o+36.
# Controls: deseasonalised, standardised and factors estimated up to o+36 (as in the final estimation).
# Croatia: everything recomputed on 1..o only. Price-level error = sum of the monthly errors.
origins <- cv_init:(T0 - cv_h)
rows <- list()
for (l in names(ctrl)) {
  Xraw <- infl[, ctrl[[l]]]
  for (o in origins) {
    e   <- o + cv_h
    use <- seq_len(TT) <= e
    Z   <- scale(deseas(Xraw, use)[1:e, ])
    sv  <- svd(Z, nu = k_max, nv = k_max)
    for (s in series_hr) {
      y  <- hr_y(s, o)[1:e]
      Dw <- dummies(s)[1:e, , drop = FALSE]
      if (s == "CP111" && vat_t > o) Dw <- Dw[, "step", drop = FALSE]  # impulse not estimable
      vat_h <- sapply(H, function(hh) s == "CP111" && vat_t > o && vat_t <= o + hh)
      store <- function(method, k, pred, df = NA_real_) {
        err <- cumsum(y[(o + 1):e] - pred)[H]
        rows[[length(rows) + 1]] <<- data.table(level = l, series = s, method = method, k = k,
                                                origin = o, h = H, error = err,
                                                vat_window = vat_h, df_lasso = df)
      }
      # benchmark: the same series in the other countries, OLS
      B  <- deseas(infl[, bench_ids[[s]]], use)[1:e, ]
      store("benchmark", 0, ols_pred(cbind(1, B, Dw), y, o, e)$pred)
      for (k in 1:k_max) {
        Fk  <- sv$u[, 1:k, drop = FALSE] * sqrt(e)
        fit <- ols_pred(cbind(1, Fk, Dw), y, o, e)
        store("PCR", k, fit$pred)
        if (run_farmtreat && k %in% k_farmtreat) {
          Uid <- Z - sv$u[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], nrow = k) %*%
                     t(sv$v[, 1:k, drop = FALSE])
          lb  <- lasso_bic(Uid[1:o, ], fit$res, Uid[(o + 1):e, ])
          store("FarmTreat", k, fit$pred + lb$pred, lb$df)
        }
      }
    }
  }
  cat("CV completed for level:", l, "\n")
}
cv <- rbindlist(rows)
fwrite(cv, file.path(out_dir, "5_cv_errors.csv"))

# RMSE (for CP111 the windows containing January 2017, the VAT increase, are excluded)
rmse <- cv[vat_window == FALSE,
           .(rmse = sqrt(mean(error^2)), bias = mean(error),
             n_origins = .N, mean_df_lasso = mean(df_lasso)),
           by = .(level, series, method, k, h)]
bench <- rmse[method == "benchmark", .(level, series, h, rmse_bench = rmse)]
rmse <- merge(rmse, bench, by = c("level", "series", "h"))
rmse[, relative_rmse := rmse / rmse_bench]
rmse[, minimum_detectable_effect := 2.8 * rmse]
setorder(rmse, level, series, method, k, h)
fwrite(rmse, file.path(out_dir, "5_cv_rmse.csv"))

# Rule for k (design document v2.8): mean of the TOTAL and CP111 RMSEs at h = 12, PCR
choice <- rmse[method == "PCR" & h == 12, .(mean_h12 = mean(rmse)), by = .(level, k)]
k_cv <- choice[, .SD[which.min(mean_h12)], by = level]
fwrite(choice, file.path(out_dir, "5_choose_k.csv"))

# --- Summary -----------------------------------------------------------
cr <- rbindlist(criteria)
k_bw <- cr[, .(level, k_bw = pmin(k_bai_ng_icp2, 5))]       # Bai and Wang: cap k <= 5
summ <- function(l, met, kk) rmse[level == l & method == met & k == kk,
                                  .(series, h, rmse = round(rmse, 2))]
sink(file.path(out_dir, "summary.txt"), split = TRUE)
cat("=== GROUPS vs DIVISIONS COMPARISON (controls) ===\n\n")
print(rbindlist(variab)[, .(level, N, sd_p50 = round(sd_p50, 2),
                            p90_over_p10 = round(p90_over_p10, 1), max_over_min = round(max_over_min, 1))])
cat("\nEigenvalues (first 5):\n"); print(rbindlist(eigvals)[k <= 5], digits = 3)
cat("\nCriteria for k:\n"); print(cr)
cat("\nFactor strength:\n"); print(rbindlist(strength), digits = 2)
cat("\nBlock residuals (mean |corr|):\n"); print(rbindlist(resid_blocks, fill = TRUE), digits = 3)
cat("\nLoading stability (generalised correlation, max = k):\n")
print(rbindlist(stabil), digits = 2)
cat("\nk chosen by the CV (rule v2.8):\n"); print(k_cv, digits = 3)
for (l in names(ctrl)) {
  kc <- k_cv[level == l, k]; kb <- k_bw[level == l, k_bw]
  cat("\n---", l, "---\n")
  cat("Benchmark:\n");                          print(dcast(summ(l, "benchmark", 0), series ~ h, value.var = "rmse"))
  cat("PCR / FarmTreat, CV k =", kc, ":\n");    print(dcast(summ(l, "PCR", kc), series ~ h, value.var = "rmse"))
  cat("Bai and Wang pre-period model, k =", kb, ":\n"); print(dcast(summ(l, "PCR", kb), series ~ h, value.var = "rmse"))
}
# Proposed rule (to be agreed): divisions as the main specification if at h = 12, with the CV k,
# the RMSE does not worsen by more than 5% relative to groups, for both TOTAL and CP111
cmp <- merge(rmse[method == "PCR" & h == 12 & level == "group"][k_cv[level == "group"], on = .(level, k)],
             rmse[method == "PCR" & h == 12 & level == "division"][k_cv[level == "division"], on = .(level, k)],
             by = "series", suffixes = c("_groups", "_divisions"))
cmp[, change := rmse_divisions / rmse_groups - 1]
cat("\nRule (h = 12, CV k): change in RMSE when moving to divisions\n")
print(cmp[, .(series, rmse_groups = round(rmse_groups, 2), rmse_divisions = round(rmse_divisions, 2),
              change = round(change, 3))])
cat(if (all(cmp$change <= rule_threshold))
      "=> Under the rule: DIVISIONS as the main specification.\n"
    else "=> Under the rule: GROUPS as the main specification, divisions as robustness.\n")
sink()
cat("\nDone. Results in", out_dir, "and output/phase1_transformation_choices/levels/levels_scree.png\n")
