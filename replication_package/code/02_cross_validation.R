# =============================================================================
# 02_cross_validation.R
# Rolling-origin cross-validation on the pre-treatment period only.
#
# 61 origins: the first estimates on Jan 2005 - Dec 2014 and forecasts 2015-2017,
# the last estimates up to Dec 2019 and forecasts 2020-2022. At every origin all
# transformations are recomputed with the data available at that origin.
# Methods: benchmark OLS; PCR and FarmTreat (group panel, k = 1..40); Bai-Wang
# pre-treatment regression and Bai-Ng tall-wide imputation (division panel, k = 2).
# Two versions: standardised controls (main) and centred only.
# =============================================================================

origins <- cv_window:(length(pre) - horizon)            # 61 origins
X_bench_cv <- list(TOTAL = bench_raw, CP111 = ctrl_raw$groups[, paste0(donors, "_CP111")])

# Croatia: two-block seasonal means on months 1..o only (CP111 without January 2017)
hr_deseason <- function(s, o, y = hr_raw[, s]) {
  use <- seq_along(y) <= o & !(s == "CP111" & vat17)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- block == b & month == m
    out[sel] <- y[sel] - mean(y[sel & use])
  }
  out
}
# Controls: 12 monthly means on months 1..e
deseason_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  for (m in 1:12) {
    sel <- month[1:e] == m
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
# Lasso with the penalty chosen by BIC (at most n/4 selected series)
lasso_bic <- function(Xe, ye, Xf, standardize) {
  fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100, standardize = standardize)
  n   <- length(ye)
  bic <- n * log((1 - fit$dev.ratio) * fit$nulldev / n) + fit$df * log(n)
  bic[fit$df > n / 4] <- Inf
  j <- which.min(bic)
  list(pred = drop(predict(fit, Xf, s = fit$lambda[j])), n_selected = sum(fit$beta[, j] != 0),
       selected = names(which(fit$beta[, j] != 0)))
}
# PCA with the normalisation F'F / n = I
pca_fl <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
}
# Bai and Ng (2021), tall-wide imputation. Croatia sits next to the controls in one
# panel; after month o its column is missing and is filled with the common component.
#   Z: tall block (controls, months 1..e); y: Croatian series (months 1..o are used)
#   skip: Croatian months treated as missing (CP111: January 2017)
# Croatia is standardised like the controls (only centred in the non-standardised
# version) and brought back to percentage points; the constant makes the mean of the
# pre-treatment residual zero. Returns the tall-wide and the re-estimated (one more
# PCA on the completed panel) counterfactuals, plus the rotation diagnostics.
bai_ng <- function(Z, y, o, tf, standardise, k = k_div, skip = integer(0)) {
  e <- nrow(Z); N <- ncol(Z)
  tall <- pca_fl(Z, k)
  obs <- setdiff(seq_len(o), skip)
  mu  <- mean(y[obs])
  sc  <- if (standardise) sd(y[obs]) else 1
  yc  <- (y[1:o] - mu) / sc
  wide <- pca_fl(cbind(Z[obs, , drop = FALSE], yc[obs]), k)
  Lw <- wide$L[1:N, , drop = FALSE]
  B  <- solve(crossprod(Lw), crossprod(Lw, tall$L))              # rotation: L_tall ~ L_wide B
  common <- drop(tall$F %*% t(B) %*% wide$L[N + 1, ])
  a  <- mean(yc[obs] - common[obs])
  y_full <- c(yc, a + common[(o + 1):e])
  y_full[skip] <- a + common[skip]
  full <- pca_fl(cbind(Z, y_full - mean(y_full)), k)             # re-estimation
  common2 <- drop(full$F %*% full$L[N + 1, ])
  a2 <- mean(yc[obs] - common2[obs])
  list(tw = mu + sc * (a + common[tf]), reest = mu + sc * (a2 + common2[tf]),
       cc2 = cancor(tall$F[obs, , drop = FALSE], wide$F)$cor[2])
}

# --- CV forecasts -------------------------------------------------------------------
cv_fc <- list(); cv_lasso <- list(); cv_rot <- list()
for (standardise in c(TRUE, FALSE)) {
  version <- if (standardise) "std" else "nostd"
  for (i in seq_along(origins)) {
    o  <- origins[i]
    e  <- o + horizon
    tf <- (o + 1):e
    Zg <- scale(deseason_ctrl(ctrl_raw$groups, e), scale = standardise)
    Zd <- scale(deseason_ctrl(ctrl_raw$divisions, e), scale = standardise)
    svg <- svd(Zg, nu = k_max, nv = k_max)
    Fd  <- svd(Zd, nu = k_div, nv = 0)$u * sqrt(e)

    for (s in c("TOTAL", "CP111")) {
      y <- hr_deseason(s, o)
      # impulse for January 2017 (CP111), only if it falls in the estimation window
      D <- if (s == "CP111" && any(vat17[1:o])) cbind(vat17 = as.numeric(vat17[1:e])) else matrix(0, e, 0)
      Df <- D; Df[tf, ] <- 0
      ols_forecast <- function(R) {
        b <- lm.fit(cbind(1, R, D)[1:o, , drop = FALSE], y[1:o])$coefficients
        b[is.na(b)] <- 0
        list(pred = drop(cbind(1, R, Df)[tf, , drop = FALSE] %*% b),
             res = y[1:o] - drop(cbind(1, R, D)[1:o, , drop = FALSE] %*% b))
      }
      save <- function(method, k, forecast)
        cv_fc[[length(cv_fc) + 1]] <<- data.table(origin = i, origin_date = dates[o], series = s, method = method,
                                                  k = k, version = version, h = 1:horizon, month = dates[tf],
                                                  forecast = forecast, actual = y[tf])

      save("OLS_benchmark", NA_integer_, ols_forecast(deseason_ctrl(X_bench_cv[[s]], e))$pred)
      save("BaiWang_pre", k_div, ols_forecast(Fd)$pred)
      U <- Zg
      for (k in 1:k_max) {
        U <- U - svg$d[k] * tcrossprod(svg$u[, k], svg$v[, k])     # idiosyncratic residuals after k factors
        r <- ols_forecast(svg$u[, 1:k, drop = FALSE] * sqrt(e))
        la <- lasso_bic(U[1:o, , drop = FALSE], r$res, U[tf, , drop = FALSE], standardise)
        save("PCR", k, r$pred)
        save("FarmTreat", k, r$pred + la$pred)
        cv_lasso[[length(cv_lasso) + 1]] <- data.table(origin = i, series = s, version = version, k = k,
                                                       n_selected = la$n_selected,
                                                       selected = paste(la$selected, collapse = ";"))
      }
      bn <- bai_ng(Zd, y, o, tf, standardise, skip = if (s == "CP111") which(vat17[1:o]) else integer(0))
      save("BaiNg_tw", k_div, bn$tw)
      save("BaiNg_reest", k_div, bn$reest)
      cv_rot[[length(cv_rot) + 1]] <- data.table(origin_date = dates[o], series = s, version = version, cc2 = bn$cc2)
    }
  }
  cat("CV,", version, "version: done\n")
}
cv_fc <- rbindlist(cv_fc); cv_lasso <- rbindlist(cv_lasso); cv_rot <- rbindlist(cv_rot)
stopifnot(max(cv_fc$month) <= last_pre)                    # no post-treatment month is ever used

# --- Errors on the price level and RMSE ----------------------------------------------------
# Error at horizon h = sum of the monthly errors (actual - forecast) over the first h months.
# For CP111 the windows whose first h months contain January 2017 are dropped.
setorder(cv_fc, origin, series, version, method, k, h)
cv_fc[, `:=`(level_error = cumsum(round(actual, 6) - round(forecast, 6)),
             with_vat17 = cumsum(month == as.Date("2017-01-01")) > 0),
      by = .(origin, series, version, method, k)]
cv_err <- cv_fc[h %in% c(1, 12, 36) & (series == "TOTAL" | !with_vat17)]
cv_rmse <- cv_err[, .(n_origins = .N, rmse = sqrt(mean(level_error^2)), mean_error = mean(level_error)),
                  by = .(series, method, k, version, h)]
cv_rmse[, rmse_rel := rmse / rmse[method == "OLS_benchmark"], by = .(series, version, h)]

# --- Choice of k: minimum of the RMSE of TOTAL at h = 12, same k for PCR and FarmTreat ------------------
k_cv <- cv_rmse[series == "TOTAL" & h == 12 & method %in% c("PCR", "FarmTreat"), .(k = k[which.min(rmse)]),
                by = .(version, method)]
stopifnot(k_cv[, uniqueN(k), by = version]$V1 == 1)
k_cv <- setNames(k_cv[method == "PCR", k], k_cv[method == "PCR", version])
cat("\nNumber of factors chosen by the CV: standardised k =", k_cv[["std"]], "- non-standardised k =", k_cv[["nostd"]], "\n")

png("output/figures/k_choice_TOTAL.png", width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (v in c("std", "nostd")) {
  d <- cv_rmse[series == "TOTAL" & h == 12 & version == v & method %in% c("PCR", "FarmTreat")]
  plot(range(d$k), range(d$rmse), type = "n", xlab = "k (number of factors)", ylab = "RMSE on the price level (pp)",
       main = paste0("TOTAL, h = 12, ", if (v == "std") "standardised" else "non-standardised"))
  lines(d[method == "PCR", k], d[method == "PCR", rmse], type = "o", pch = 16, cex = 0.5, lwd = 1.5, col = "#1f5fa8")
  lines(d[method == "FarmTreat", k], d[method == "FarmTreat", rmse], type = "o", pch = 16, cex = 0.5, lwd = 1.5,
        col = "#c0392b", lty = 2)
  abline(v = k_cv[[v]], col = "grey30", lty = 2)
  legend("topright", c("PCR", "FarmTreat", paste0("chosen k = ", k_cv[[v]])), col = c("#1f5fa8", "#c0392b", "grey30"),
         lty = c(1, 2, 2), pch = c(16, 16, NA), bty = "n", cex = 0.8)
}
invisible(dev.off())

# Results at the chosen k
methods <- c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat", "BaiNg_tw", "BaiNg_reest")
labels  <- c("Benchmark OLS", "Bai-Wang pre", "PCR", "FarmTreat", "Bai-Ng tall-wide", "Bai-Ng re-estimated")
chosen <- cv_rmse[!method %in% c("PCR", "FarmTreat") | k == k_cv[version]]
cat("\nCV, RMSE relative to the benchmark (benchmark: RMSE in pp), standardised version:\n")
print(dcast(chosen[version == "std"], series + method ~ paste0("h", h),
            value.var = "rmse_rel")[order(series, match(method, methods))], digits = 3)

# --- Table: CV results ----------------------------------------------------------------
fmt <- function(x, d = 2) formatC(x, format = "f", digits = d)
cv_table <- function(s) {
  t <- chosen[series == s]
  rows <- sapply(seq_along(methods), function(j) {
    x <- t[method == methods[j]][order(match(version, c("std", "nostd")), h)]
    val <- if (methods[j] == "OLS_benchmark") x$rmse else x$rmse_rel
    sign <- ifelse(round(x$mean_error, 2) < 0, "$-$", "+")
    cells <- paste0(fmt(val), " (", sign, fmt(abs(x$mean_error)), ")")
    if (methods[j] == "OLS_benchmark") cells <- c(cells[1:3], "\\multicolumn{3}{c}{(same)}")
    paste0(paste(c(labels[j], cells), collapse = " & "), " \\\\")
  })
  n <- t[method == "OLS_benchmark" & version == "std"][order(h), n_origins]
  c("\\begin{table}[H]", "\\centering", "\\footnotesize", "\\begin{tabular}{lcccccc}", "\\toprule",
    " & \\multicolumn{3}{c}{Standardised (main)} & \\multicolumn{3}{c}{Non-standardised} \\\\",
    "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
    "Method & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule", rows, "\\bottomrule",
    "\\end{tabular}",
    paste0("\\caption{Rolling cross-validation, \\texttt{", s, "} (", paste(n, collapse = ", "),
           " origins at $h = 1, 12, 36$", if (s == "CP111") ", excluding the windows that contain January 2017" else "",
           "). Benchmark: RMSE on the price level (percentage points); other methods: RMSE relative to the ",
           "benchmark. In brackets the mean error, actual minus forecast. PCR and FarmTreat on the group panel with ",
           "$k = ", k_cv[["std"]], "$ (standardised) and $k = ", k_cv[["nostd"]], "$ (non-standardised); Bai-Wang ",
           "and Bai-Ng on the division panel with $k = 2$.}"),
    paste0("\\label{tab:cv-", tolower(s), "}"), "\\end{table}")
}
writeLines(cv_table("TOTAL"), "output/tables/cv_TOTAL.tex")
writeLines(cv_table("CP111"), "output/tables/cv_CP111.tex")

# --- FarmTreat lasso at the chosen k ------------------------------------------------------
lasso_k <- cv_lasso[k == k_cv[version]]
cat("\nFarmTreat lasso at the chosen k: origins (of 61) with at least one selected series\n")
print(dcast(lasso_k[, .(origins = sum(n_selected > 0)), by = .(series, version)], series ~ version, value.var = "origins"))
cat("Most frequently selected series (TOTAL, standardised):\n")
print(head(sort(table(unlist(strsplit(lasso_k[series == "TOTAL" & version == "std" & n_selected > 0, selected], ";"))),
                decreasing = TRUE), 5))

# --- Rotation of Bai-Ng in the CV ---------------------------------------------------------------
cat("\nBai-Ng, second canonical correlation between tall and wide factors (mean over origins):\n")
print(cv_rot[, .(up_to_jun2018 = mean(cc2[origin_date <= as.Date("2018-06-01")]),
                 from_jul2018 = mean(cc2[origin_date > as.Date("2018-06-01")])), by = .(series, version)], digits = 2)

# --- Minimum detectable effect: 2.8 x CV RMSE (80% power, 5% two-sided test) -------------------------------
mde <- chosen[, .(series, method, version, h, mde = 2.8 * rmse)]
mde_table <- function(v) {
  rows <- unlist(lapply(c("TOTAL", "CP111"), function(s) c(sapply(seq_along(methods), function(j) {
    x <- mde[series == s & method == methods[j] & version == v][order(h)]
    paste0(if (j == 1) paste0("\\texttt{", s, "}") else "", " & ", labels[j], " & ",
           paste(fmt(x$mde, 1), collapse = " & "), " \\\\")
  }), "\\midrule")))
  c("\\begin{table}[H]", "\\centering", "\\small", "\\begin{tabular}{llccc}", "\\toprule",
    "Series & Method & Impact ($h=1$) & Dec.~2023 ($h=12$) & Dec.~2025 ($h=36$) \\\\", "\\midrule", rows,
    "\\multicolumn{2}{l}{Reference: Eurostat, \\texttt{TOTAL}} & 0.04--0.18 & \\multicolumn{2}{c}{ECB: $\\lesssim 0.4$ on annual inflation} \\\\",
    "\\bottomrule", "\\end{tabular}",
    paste0("\\caption{Minimum detectable effect, $2.8 \\times$ CV RMSE (percentage points of the price level; 80\\% ",
           "power, 5\\% test), ", if (v == "std") "standardised" else "non-standardised", " version.}"),
    paste0("\\label{tab:mde-", v, "}"), "\\end{table}")
}
writeLines(mde_table("std"),   "output/tables/mde_std.tex")
writeLines(mde_table("nostd"), "output/tables/mde_nostd.tex")

# --- CP111 with three seasonal adjustments (appendix) -------------------------------------------------
#   two blocks: the main specification; one set: 12 means over the pre-treatment period;
#   one set + step: one set and a step dummy from 2013 in the regression. For Bai-Ng the step
#   coefficient is estimated as in Bai-Wang, removed before the imputation and added back.
variants <- c("two blocks (main)", "one set of means", "one set + 2013 step")
step2013 <- as.numeric(year >= 2013)
seas <- list()
for (standardise in c(TRUE, FALSE)) {
  version <- if (standardise) "std" else "nostd"
  kk <- k_cv[[version]]
  for (i in seq_along(origins)) {
    o  <- origins[i]
    e  <- o + horizon
    tf <- (o + 1):e
    Zg <- scale(deseason_ctrl(ctrl_raw$groups, e), scale = standardise)
    Zd <- scale(deseason_ctrl(ctrl_raw$divisions, e), scale = standardise)
    svg <- svd(Zg, nu = k_max, nv = k_max)
    U <- Zg
    for (k in 1:kk) U <- U - svg$d[k] * tcrossprod(svg$u[, k], svg$v[, k])
    Fg <- svg$u[, 1:kk, drop = FALSE] * sqrt(e)
    Fd <- svd(Zd, nu = k_div, nv = 0)$u * sqrt(e)
    D  <- if (any(vat17[1:o])) cbind(vat17 = as.numeric(vat17[1:e])) else matrix(0, e, 0)
    Df <- D; Df[tf, ] <- 0
    for (v in variants) {
      y <- if (v == variants[1]) hr_deseason("CP111", o) else {
        yr <- hr_raw[, "CP111"]; use <- seq_along(yr) <= o & !vat17
        out <- yr
        for (m in 1:12) out[month == m] <- yr[month == m] - mean(yr[month == m & use])
        out
      }
      G <- if (v == variants[3]) cbind(step = step2013[1:e]) else matrix(0, e, 0)
      ols_forecast <- function(R) {
        b <- lm.fit(cbind(1, R, D, G)[1:o, , drop = FALSE], y[1:o])$coefficients
        b[is.na(b)] <- 0
        list(pred = drop(cbind(1, R, Df, G)[tf, , drop = FALSE] %*% b),
             res = y[1:o] - drop(cbind(1, R, D, G)[1:o, , drop = FALSE] %*% b), b = b)
      }
      r_pcr <- ols_forecast(Fg)
      r_bw  <- ols_forecast(Fd)
      g <- if (ncol(G) > 0) r_bw$b[["step"]] * G[, 1] else rep(0, e)
      bn <- bai_ng(Zd, y[1:o] - g[1:o], o, tf, standardise, skip = which(vat17[1:o]))
      fc <- list(OLS_benchmark = ols_forecast(deseason_ctrl(X_bench_cv$CP111, e))$pred, BaiWang_pre = r_bw$pred,
                 PCR = r_pcr$pred,
                 FarmTreat = r_pcr$pred + lasso_bic(U[1:o, , drop = FALSE], r_pcr$res, U[tf, , drop = FALSE], standardise)$pred,
                 BaiNg_tw = bn$tw + g[tf], BaiNg_reest = bn$reest + g[tf])
      for (m in names(fc)) seas[[length(seas) + 1]] <- data.table(variant = v, version = version, origin = i, method = m,
                                                                  h = 1:horizon, month = dates[tf], forecast = fc[[m]],
                                                                  actual = y[tf])
    }
  }
}
seas <- rbindlist(seas)
seas[, `:=`(level_error = cumsum(actual - forecast), with_vat17 = cumsum(month == as.Date("2017-01-01")) > 0),
     by = .(variant, version, method, origin)]
seas <- seas[h %in% c(1, 12, 36) & !with_vat17, .(rmse = sqrt(mean(level_error^2))), by = .(variant, version, method, h)]
seas[, rmse_rel := rmse / rmse[method == "OLS_benchmark"], by = .(variant, version, h)]
rows <- unlist(lapply(variants, function(v) c(sapply(seq_along(methods), function(j) {
  x <- seas[variant == v & method == methods[j]][order(match(version, c("std", "nostd")), h)]
  paste0(if (j == 1) v else "", " & ", labels[j], if (j == 1) " (RMSE)" else "", " & ",
         paste(fmt(if (j == 1) x$rmse else x$rmse_rel), collapse = " & "), " \\\\")
}), "\\midrule")))
rows[length(rows)] <- "\\bottomrule"
writeLines(c("\\begin{table}[H]", "\\centering", "\\footnotesize", "\\begin{tabular}{llcccccc}", "\\toprule",
             " & & \\multicolumn{3}{c}{Standardised} & \\multicolumn{3}{c}{Non-standardised} \\\\",
             "\\cmidrule(lr){3-5}\\cmidrule(lr){6-8}",
             "Seasonal adjustment & Method & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
             rows, "\\end{tabular}",
             paste0("\\caption{\\texttt{CP111}: rolling cross-validation with three seasonal adjustments, excluding the ",
                    "windows that contain January 2017. Benchmark: RMSE on the price level (pp); other methods: RMSE ",
                    "relative to the benchmark with the same seasonal adjustment.}"),
             "\\label{tab:seasonality-cp111}", "\\end{table}"), "output/tables/seasonality_cp111.tex")
