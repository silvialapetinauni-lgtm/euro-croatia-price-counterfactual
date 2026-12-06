# =====================================================================
# 12_seasonality_cp111.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 2, step 2.7: comparison in the CV of three seasonality treatments for
# CP111, with all methods and the k chosen in step 2.5 (14 std, 21 nostd). It
# feeds the group decision in docs/pre_registered_choices.md; it does not change
# any file of script 07.
#   two_blocks     seasonal means 2005-12 / from 2013 (current choice, v2.11)
#   one_set        a single set of 12 means over the whole pre period
#   one_set_step   a single set + step from 2013 in the regression (v2.8);
#                  the step is 1 in the forecast months too
# In all of them: January 2017 excluded from the means and an impulse in the
# regression (or a missing cell for Bai and Ng), as in script 07. The
# definitions are those of R/phase1_transformation_choices/05_cv_dummies_standardisation.R.
#
# Bai and Ng with the step (only for this comparison): Bai and Ng has no
# regressors. First step as for the covariates in the paper: the coefficient
# of the step is estimated in the Croatian pre-period regression on constant,
# tall factors, impulse and step (the same as Bai and Wang); it is removed from
# the Croatian series, tall-wide is run on the rest and it is added back in the forecast.
#
# Data, origins and functions (hr_deseas, deseas_ctrl, lasso_bic, bai_ng, ...)
# are read from script 07, running only the part that precedes the CV loop.
# Check: the two_blocks variant reproduces exactly the CP111 forecasts saved
# by script 07.
#
# Input:  as script 07; output/phase2_cv/choose_k.csv (script 10)
#         output/phase2_cv/cv_forecasts.rds (for the check)
# Output: output/phase2_cv/tables/seasonality_cp111.csv, seasonality_cp111.tex
# Run from the repository root. Time: about 2 minutes.
# =====================================================================

# --- Data and functions of script 07 (without the CV loop) --------------------------
script07 <- parse("R/phase2_cv/07_cv_forecasts.R", keep.source = FALSE)
cv_start <- which(sapply(script07, function(x)
  is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("cv_version"))))
stopifnot(length(cv_start) == 1)
for (x in script07[seq_len(cv_start - 1)]) eval(x, envir = globalenv())

tab_dir <- file.path(out_dir, "tables")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

k_cv <- unique(fread(file.path(out_dir, "choose_k.csv"))[, .(version, k_chosen)])
stopifnot(nrow(k_cv) == 2, !anyNA(k_cv$k_chosen))
k_of <- setNames(k_cv$k_chosen, k_cv$version)

s        <- "CP111"
variants <- c("two_blocks", "one_set", "one_set_step")
step     <- as.numeric(cal$year >= 2013)

# CP111 deseasonalised with a single set of 12 means on months 1..o (without January 2017)
hr_deseas_one_set <- function(o) {
  y   <- Y_hr[, s]
  est <- seq_len(TT) <= o & !imp17
  out <- y
  for (m in 1:12) out[month == m] <- y[month == m] - mean(y[month == m & est])
  out
}

# --- CV of CP111 with the three seasonality treatments ---------------------------------
cv_cp111 <- function(standardise) {
  version <- if (standardise) "std" else "nostd"
  kk  <- k_of[[version]]
  out <- list()
  for (i in seq_along(origins)) {
    o  <- origins[i]
    e  <- o + cv_horizon
    tf <- o + seq_len(cv_horizon)
    pca <- Map(function(X, nk) {
      Z  <- scale(deseas_ctrl(X, e), center = TRUE, scale = standardise)
      sv <- svd(Z, nu = nk, nv = nk)
      list(Z = Z, u = sv$u, d = sv$d[1:nk], v = sv$v)
    }, X_ctrl, c(groups = cv_k_max, divisions = k_bai_wang))
    Xb <- deseas_ctrl(X_bench[[s]], e)
    # idiosyncratic residuals of the groups with kk factors (same computation order as script 07)
    pg  <- pca$groups
    Uid <- pg$Z
    for (k in 1:kk) Uid <- Uid - pg$d[k] * tcrossprod(pg$u[, k], pg$v[, k])
    Fg <- pg$u[, 1:kk, drop = FALSE] * sqrt(e)
    pd <- pca$divisions
    Fd <- pd$u[, 1:k_bai_wang, drop = FALSE] * sqrt(e)

    for (v in variants) {
      y_all <- if (v == "two_blocks") hr_deseas(s, o) else hr_deseas_one_set(o)
      y     <- y_all[1:o]
      D  <- matrix(numeric(0), e, 0)
      if (any(imp17[1:o])) D <- cbind(imp17 = as.numeric(imp17[1:e]))
      Df <- D
      if (ncol(D) > 0) Df[tf, ] <- 0
      G <- if (v == "one_set_step") cbind(step = step[1:e]) else matrix(numeric(0), e, 0)
      ols_fc <- function(R) {
        X  <- cbind(1, R, D, G)
        Xf <- cbind(1, R, Df, G)
        b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
        b[is.na(b)] <- 0
        list(pred = drop(Xf[tf, , drop = FALSE] %*% b),
             res  = y - drop(X[1:o, , drop = FALSE] %*% b), b = b)
      }
      r_pcr <- ols_fc(Fg)
      la    <- lasso_bic(Uid[1:o, , drop = FALSE], r_pcr$res, Uid[tf, , drop = FALSE],
                         standardize = standardise)
      r_bw  <- ols_fc(Fd)
      skip  <- which(imp17[1:o])
      if (ncol(G) > 0) {
        g_coef <- r_bw$b[["step"]]                    # first step: step estimated as in Bai and Wang
        bn <- bai_ng(pd, y - g_coef * G[1:o, 1], o, tf, standardise, skip = skip, D = D)
        bn$tw    <- bn$tw + g_coef * G[tf, 1]
        bn$reest <- bn$reest + g_coef * G[tf, 1]
      } else {
        bn <- bai_ng(pd, y, o, tf, standardise, skip = skip, D = D)
      }
      fcs <- list(OLS_benchmark = ols_fc(Xb)$pred, BaiWang_pre = r_bw$pred,
                  PCR = r_pcr$pred, FarmTreat = r_pcr$pred + la$pred,
                  BaiNg_tw = bn$tw, BaiNg_reest = bn$reest)
      for (m in names(fcs))
        out[[length(out) + 1]] <- data.table(
          variant = v, version = version, origin = i, origin_date = dates[o], method = m,
          k = if (m %in% c("PCR", "FarmTreat")) kk else if (m == "OLS_benchmark") NA_integer_ else k_bai_wang,
          h = seq_len(cv_horizon), month = dates[tf], forecast = fcs[[m]], actual = y_all[tf])
    }
  }
  rbindlist(out)
}
t_start <- Sys.time()
p <- rbindlist(lapply(c(TRUE, FALSE), cv_cp111))
cat("CV of CP111 with three seasonality treatments:", format(Sys.time() - t_start, digits = 3), "\n")

# --- Error on the level and RMSE (as in script 08) ------------------------------------
setorder(p, variant, version, method, origin, h)
p[, `:=`(err_level = cumsum(actual - forecast), vat_2017 = cumsum(month == as.Date("2017-01-01")) > 0),
  by = .(variant, version, method, origin)]
e <- p[h %in% c(1, 12, 36) & !vat_2017]
rm <- e[, .(n_origins = .N, rmse = sqrt(mean(err_level^2)), mean_error = mean(err_level)),
        by = .(variant, version, method, k, h)]
rm <- merge(rm, rm[method == "OLS_benchmark", .(variant, version, h, rmse_bench = rmse)],
            by = c("variant", "version", "h"))
rm[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL)]
rm[, `:=`(variant = factor(variant, variants), version = factor(version, c("std", "nostd")),
          method = factor(method, c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat",
                                    "BaiNg_tw", "BaiNg_reest")))]
setorder(rm, version, variant, method, h)
setcolorder(rm, c("version", "variant", "method", "k", "h", "n_origins"))
col_dbl <- c("rmse", "mean_error", "rmse_rel")
fwrite(copy(rm)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
       file.path(tab_dir, "seasonality_cp111.csv"))

# --- LaTeX table: RMSE (relative to the benchmark for the other methods), std and nostd ---
fmt2 <- function(x) formatC(x, format = "f", digits = 2)
labels <- c(two_blocks = "two blocks (v2.11, current)", one_set = "one set of means",
            one_set_step = "one set + 2013 step (v2.8)")
method_labels <- c(OLS_benchmark = "OLS benchmark (RMSE)", BaiWang_pre = "Bai and Wang pre",
                   PCR = "PCR", FarmTreat = "FarmTreat", BaiNg_tw = "Bai and Ng tall-wide",
                   BaiNg_reest = "Bai and Ng with re-estimation")
rows <- unlist(lapply(variants, function(v) {
  c(sapply(names(method_labels), function(m) {
    x <- rm[variant == v & method == m][order(version, h)]
    val <- if (m == "OLS_benchmark") x$rmse else x$rmse_rel
    paste0(if (m == "OLS_benchmark") labels[[v]] else "", " & ", method_labels[[m]], " & ",
           paste(fmt2(val), collapse = " & "), " \\\\")
  }), "\\midrule")
}))
rows[length(rows)] <- "\\bottomrule"
tex <- c("\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
         "\\begin{tabular}{llcccccc}", "\\toprule",
         " & & \\multicolumn{3}{c}{Standardised} & \\multicolumn{3}{c}{Not standardised} \\\\",
         "\\cmidrule(lr){3-5}\\cmidrule(lr){6-8}",
         "Seasonality & Method & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
         rows, "\\end{tabular}",
         paste0("\\caption{\\texttt{CP111}: Phase 2 CV with three seasonality treatments, without the windows ",
                "containing January 2017 (60, 49 and 36 origins). Benchmark: RMSE on the price level ",
                "(percentage points); other methods: RMSE relative to the benchmark with the same seasonality. ",
                "PCR and FarmTreat on the groups with $k = ", k_of[["std"]], "$ (standardised) and $k = ",
                k_of[["nostd"]], "$ (not standardised); Bai and Wang and Bai and Ng on the divisions with $k = 2$.}"),
         "\\label{tab:seasonality-cp111}", "\\end{table}")
writeLines(tex, file.path(tab_dir, "seasonality_cp111.tex"))

# --- Checks ------------------------------------------------------------------------------
# 1. two_blocks = CP111 forecasts of script 07 (all methods, chosen k)
p07 <- as.data.table(readRDS(file.path(out_dir, "cv_forecasts.rds")))[series == s]
p07 <- p07[!method %in% c("PCR", "FarmTreat") | k == k_of[version]]
c1 <- merge(p[variant == "two_blocks", .(version, origin, method, h, forecast, actual)],
            p07[, .(version, origin, method, h, p07 = forecast, v07 = actual)],
            by = c("version", "origin", "method", "h"))
ok1 <- nrow(c1) == 2 * 61 * 6 * 36 && max(abs(c1$forecast - c1$p07)) < 1e-10 && max(abs(c1$actual - c1$v07)) == 0
# 2. one_set and one_set_step, std version: numbers of Table 25 of design document v2.14
exp_tab <- data.table(variant = rep(c("one_set", "one_set_step"), each = 9),
                      method = rep(rep(c("OLS_benchmark", "BaiWang_pre", "PCR"), each = 3), 2),
                      h = rep(c(1, 12, 36), 6),
                      expected = c(0.37, 1.21, 2.07, 0.33, 1.01, 2.89, 0.32, 1.12, 2.30,
                                   0.37, 1.31, 2.19, 0.33, 1.09, 2.27, 0.32, 1.02, 2.02))
c2 <- merge(exp_tab, rm[version == "std", .(variant = as.character(variant), method = as.character(method), h, rmse)],
            by = c("variant", "method", "h"))
ok2 <- nrow(c2) == 18 && all(abs(round(c2$rmse, 2) - c2$expected) < 1e-9)
# 3. origins used 60 / 49 / 36
ok3 <- all(rm[, n_origins] == c(60, 49, 36)[match(rm$h, c(1, 12, 36))])
cat("Checks 12: 1 (two blocks = script 07) =", ok1, "| 2 (= design document, Table 25) =", ok2,
    "| 3 (origins) =", ok3, "\n")
if (!ok2) print(c2[abs(round(rmse, 2) - expected) > 1e-9])
stopifnot(ok1, ok2, ok3)
