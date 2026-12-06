# =====================================================================
# 15_bai_ng.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.3: Bai and Ng (2021) factor imputation, tall-wide algorithm
# on the divisions, k = 2 (design document, Sec. 9.4, 9.5, 9.9; choices in
# docs/pre_registered_choices.md, sections 1, 2 and 7; rule rho_2 >= 0.71
# passed in step 3.0, docs/phase3_estimation/rho_diagnostics.md).
#
#   Panel: division controls (325 series, deseasonalised file) + Croatian series.
#   Tall block: controls only, Jan 2005 - Dec 2025 (252 months).
#   Wide block: controls + Croatia, pre-period only, Jan 2005 - Dec 2022 (216 months).
#   Three choices of the CV (same bai_ng function as R/phase2_cv/07_cv_forecasts.R):
#     1. Croatia treated like the controls in the wide PCA (std: standardised
#        with the pre-period mean and sd; nostd: only centred), then in percentage points;
#     2. January 2017 of CP111 as a missing cell (out of the wide block, filled
#        in the re-estimation);
#     3. intercept that sets the mean of the Croatian residual in the pre-period to zero.
#   Main version: tall-wide with re-estimation (a single iteration); next to it
#   the plain tall-wide (pre_registered_choices.md, section 7.1).
#
#   TOTAL, std (main) and nostd (comparison):
#     theta_t = observed - counterfactual, month by month, over the 36 post months;
#     average effect over the 36 months with 95% CI and p-value (normal), variance
#     of section 7.2 of pre_registered_choices.md:
#       V = (1/T0) cbar' Q^-1 Phi Q^-1 cbar + (1/T1) Omega_eps
#       c_t = (1, F_t')' in the counterfactual basis of each version,
#       Q = (1/T0) sum_pre c_t c_t', Phi = Newey-West of c_t eps_t over the pre-period,
#       Omega_eps = HAC long-run variance of the Croatian pre-period residuals;
#       Bartlett, L = floor(4 (T0/100)^(2/9)) = 4, no degrees-of-freedom correction.
#   January 2023 (TOTAL and CP111): descriptive comparison only, no test.
#   The cumulative effect is NOT computed. No month-by-month intervals.
#   Rotation: rho_1, rho_2 and R^2 per factor, recomputed and compared with
#   output/phase3_estimation/rho_diagnostics.csv (step 3.0).
#   Robustness in the appendix (point estimates only, sign and order of magnitude):
#     groups with k = 3 (tall-wide and re-estimation); projection variant on the
#     groups with k = 14 (must coincide with PCR).
#
# Checks BEFORE the estimates (if one fails the script stops):
#   A. fictitious date: with the end of the pre-period in December 2019 and the data
#      treated as at origin 61 of the CV, the function recovers the BaiNg_tw and
#      BaiNg_reest forecasts of the CV (and the projection variant on the groups,
#      k = 14, recovers the PCR of the CV);
#   B. Croatian data after December 2022 replaced by random numbers: the
#      counterfactual (and the variance) do not change;
#   C. projection variant (divisions, k = 2) = Bai and Wang pre counterfactual
#      of step 3.1 (output/phase3_estimation/bai_wang_monthly.csv and exact
#      recomputation with OLS).
#
# Input:  data/processed/controls_{divisions,groups}/controls_*_deseas_{std,nostd}.rds
#         data/processed/croatia/hr_deseas_2blocks.rds
#         data/processed/support/calendar.rds
#         output/phase2_cv/cv_forecasts.rds
#         output/phase3_estimation/rho_diagnostics.csv, bai_wang_monthly.csv, bai_wang_summary.csv
#         for check A: *_raw_inflation.rds
# Output: output/phase3_estimation/bai_ng_monthly.csv    (theta_t, TOTAL)
#         output/phase3_estimation/bai_ng_summary.csv    (average effect, Jan 2023, robustness)
#         output/phase3_estimation/bai_ng_rotation.csv   (rho_1, rho_2, R^2)
#         output/phase3_estimation/checks_15_bai_ng.txt
# Run from the repository root. Time: less than a minute.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase3_estimation")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
z95 <- qnorm(0.975)
tol <- 1e-10

# --- Functions --------------------------------------------------------------------
lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))

# Newey-West (Bartlett) of g_t (rows of g), long-run mean / n:
#   Gamma_0 + sum_l (1 - l/(L+1)) (Gamma_l + Gamma_l'), Gamma_l = (1/n) sum_t g_t g_{t-l}'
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

# PCA of the tall block in the CV format (Z, u, d, v)
pca_tall <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(Z = Z, u = sv$u, d = sv$d[1:k], v = sv$v)
}

# Bai and Ng tall-wide: same steps as the bai_ng function of
# R/phase2_cv/07_cv_forecasts.R, with k as an argument, y over all months
# (ONLY months 1..o are used) and in addition the basis (1, F_t) and the
# coefficients of each counterfactual in percentage points, for the variance.
#   p: PCA of the tall block (months 1..e); y: deseasonalised Croatian series;
#   o: last pre-period month; tf: months to forecast; skip: missing Croatian
#   cells in the pre-period (CP111: January 2017); D: impulse (projection only)
bai_ng <- function(p, y, o, tf, standardise, k, skip = integer(0), D = NULL) {
  y  <- y[seq_len(o)]                                            # no Croatian data after o
  e  <- nrow(p$Z)
  N  <- ncol(p$Z)
  Ft <- p$u[, 1:k, drop = FALSE] * sqrt(e)                       # 1. tall factors
  Lt <- p$v[, 1:k, drop = FALSE] %*% diag(p$d[1:k], k) / sqrt(e)
  obs <- setdiff(seq_len(o), skip)
  mu  <- mean(y[obs])
  sc  <- if (standardise) sd(y[obs]) else 1
  yc  <- (y - mu) / sc

  w   <- pca_fl(cbind(p$Z[obs, , drop = FALSE], yc[obs]), k)     # 2. wide block
  Lw  <- w$L[1:N, , drop = FALSE]
  B   <- solve(crossprod(Lw), crossprod(Lw, Lt))                 # 3. Lt ~ Lw B
  l_tw <- drop(t(B) %*% w$L[N + 1, ])                            # Croatian loading in the tall basis
  common <- drop(Ft %*% l_tw)
  a   <- mean(yc[obs] - common[obs])
  tw  <- mu + sc * (a + common[tf])                              # 4. counterfactual

  y_full <- c(yc, a + common[(o + 1):e])                         # 5. re-estimation, one iteration
  y_full[skip] <- a + common[skip]
  f  <- pca_fl(cbind(p$Z, y_full - mean(y_full)), k)
  common2 <- drop(f$F %*% f$L[N + 1, ])
  a2 <- mean(yc[obs] - common2[obs])
  reest <- mu + sc * (a2 + common2[tf])

  X  <- cbind(1, Ft, D)                                          # projection variant
  b  <- lm.fit(X[seq_len(o), , drop = FALSE], y)$coefficients
  b[is.na(b)] <- 0
  projection <- drop(cbind(1, Ft[tf, , drop = FALSE]) %*% b[1:(k + 1)])

  r2 <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
  cc <- cancor(Ft[obs, , drop = FALSE], w$F)$cor
  list(tw = tw, reest = reest, projection = projection, obs = obs,
       # basis and coefficients in percentage points: y(0)_t = c_t' coef
       basis = list(tw = cbind(1, Ft), reest = cbind(1, f$F)),
       coef = list(tw = c(mu + sc * a, sc * l_tw), reest = c(mu + sc * a2, sc * f$L[N + 1, ])),
       diag = c(rho1 = cc[1], rho2 = cc[2], setNames(r2, paste0("r2_f", seq_len(k)))))
}

# Average effect and variance (pre_registered_choices.md, section 7.2) for one version
avg_effect <- function(C, coef, y, obs, post) {
  y0  <- drop(C %*% coef)
  eps <- y[obs] - y0[obs]                                        # Croatian pre-period residuals
  Cp  <- C[obs, , drop = FALSE]
  T0  <- length(obs); T1 <- length(post)
  L   <- lag_nw(T0)
  Q   <- crossprod(Cp) / T0
  Phi <- lrv_mat(Cp * eps, L)
  Om  <- drop(lrv_mat(eps, L))
  cb  <- colMeans(C[post, , drop = FALSE])
  Qi  <- solve(Q)
  v_load  <- drop(t(cb) %*% Qi %*% Phi %*% Qi %*% cb) / T0
  v_noise <- Om / T1
  theta <- y[post] - y0[post]
  st <- mean(theta); se <- sqrt(v_load + v_noise)
  list(theta = theta, y0 = y0[post], estimate = st, se = se, v_loading = v_load, v_noise = v_noise,
       omega = Om, sigma2 = mean(eps^2), mean_eps = mean(eps), L = L, T0 = T0, T1 = T1,
       z = st / se, p = 2 * pnorm(-abs(st / se)))
}

# --- Data ---------------------------------------------------------------------------
read_ctrl <- function(panel) {
  d <- list(std   = read_proc(paste0("controls_", panel), paste0("controls_", panel, "_deseas_std.rds")),
            nostd = read_proc(paste0("controls_", panel), paste0("controls_", panel, "_deseas_nostd.rds")))
  stopifnot(identical(as.Date(d$std$time), as.Date(d$nostd$time)), identical(names(d$std), names(d$nostd)))
  X <- as.matrix(d$nostd[, -1])
  Z <- list(std = scale(X), nostd = scale(X, scale = FALSE))
  stopifnot(max(abs(Z$std - as.matrix(d$std[, -1]))) < 1e-10)
  list(dates = as.Date(d$nostd$time), Z = Z)
}
div <- read_ctrl("divisions")
grp <- read_ctrl("groups")
dates <- div$dates
hr    <- read_proc("croatia", "hr_deseas_2blocks.rds")
cal   <- read_proc("support", "calendar.rds")
stopifnot(identical(grp$dates, dates), identical(as.Date(hr$time), dates), identical(as.Date(cal$time), dates),
          dates[1] == sample_start, max(dates) == sample_end, ncol(div$Z$std) == 325,
          ncol(grp$Z$std) == 1113, !anyNA(hr))

T0 <- sum(dates <= last_pre)
pre  <- seq_len(T0)
post <- which(dates >= treatment_date & dates <= sample_end)
stopifnot(T0 == 216, length(post) == 36, dates[post[1]] == as.Date("2023-01-01"), lag_nw(216) == 4)
imp17 <- cbind(imp17 = as.numeric(cal$impulse_CP111_2017 == 1))
vat_month <- which(imp17[, 1] == 1)
stopifnot(length(vat_month) == 1, dates[vat_month] == as.Date("2017-01-01"))
y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
skip <- list(TOTAL = integer(0), CP111 = vat_month)
D_of <- list(TOTAL = NULL, CP111 = imp17)
k  <- k_bai_wang
versions <- c(std = "std", nostd = "nostd")

fc_cv <- as.data.table(readRDS(file.path(path_output, "phase2_cv", "cv_forecasts.rds")))
fc_cv <- fc_cv[origin_date == as.Date("2019-12-01") &
               (method %in% c("BaiNg_tw", "BaiNg_reest") | (method == "PCR" & k == 14))]

sink(file.path(out_dir, "checks_15_bai_ng.txt"), split = TRUE)
cat("=== Checks of 15_bai_ng.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")
halt <- function(msg) { sink(); stop(msg, call. = FALSE) }

# --- A. Fictitious date: end of the pre-period in December 2019 (= origin 61 of the CV) ----------
# Data as at origin 61: controls deseasonalised (12 means) and standardised
# over 2005-2022, PCA on those 216 months; Croatia with two blocks, means up to
# December 2019 (CP111 without January 2017), truncated at December 2019.
o_cv <- which(dates == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
tf_cv <- (o_cv + 1):e_cv
month <- as.integer(format(dates, "%m"))
deseas_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  for (mm in 1:12) {
    sel <- month[1:e] == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
raw <- list(divisions = read_proc("controls_divisions", "controls_divisions_raw_inflation.rds"),
            groups    = read_proc("controls_groups", "controls_groups_raw_inflation.rds"))
for (g in raw) stopifnot(identical(as.Date(g$time), dates))
Xc <- lapply(raw, function(g) deseas_ctrl(as.matrix(g[, -1]), e_cv))
hr_r <- read_proc("croatia", "hr_raw_inflation.rds")
hr_r <- hr_r[as.Date(time) <= as.Date("2019-12-01")]       # only up to the fictitious end of the pre-period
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
cat("A. Fictitious date (end of the pre-period in December 2019 = origin 61 of the CV)\n")
cA <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) {
  st <- v == "std"
  y  <- c(hr_deseas_cv(s), rep(NA_real_, cv_horizon))     # no Croatian data after the origin
  sk <- if (s == "CP111") vat_month else integer(0)
  D  <- if (s == "CP111") imp17[1:e_cv, , drop = FALSE] else NULL
  bn <- bai_ng(pca_tall(scale(Xc$divisions, scale = st), k), y, o_cv, tf_cv, st, k, sk, D)
  pg <- bai_ng(pca_tall(scale(Xc$groups, scale = st), 14), y, o_cv, tf_cv, st, 14, sk, D)
  cv <- function(m) {
    r <- fc_cv[series == s & version == v & method == m][order(h)]
    stopifnot(nrow(r) == cv_horizon, identical(as.Date(r$month), dates[tf_cv]))
    r$forecast
  }
  data.table(series = s, version = v,
             diff_tw = max(abs(bn$tw - cv("BaiNg_tw"))),
             diff_reest = max(abs(bn$reest - cv("BaiNg_reest"))),
             diff_projection_groups14_pcr = max(abs(pg$projection - cv("PCR"))))
}))))
print(cA, row.names = FALSE, digits = 3)
# the CV forecasts are saved in double precision (rds)
okA <- all(as.matrix(cA[, -(1:2)]) < tol)
cat("   outcome:", if (okA) "OK (matches the CV)" else "FAILED: the script stops", "\n\n")
if (!okA) halt("Check A (fictitious date) failed: no estimates.")

# --- Actual estimates (divisions, k = 2) -------------------------------------------------------
pt_div <- lapply(div$Z, pca_tall, k = k)
estimate_bn <- function(s, v, y = y_hr[[s]], pt = pt_div[[v]], kk = k)
  bai_ng(pt, y, T0, post, v == "std", kk, skip[[s]], D_of[[s]])
bn <- lapply(c(TOTAL = "TOTAL", CP111 = "CP111"), function(s) lapply(versions, function(v) estimate_bn(s, v)))

# --- B. Croatian data after December 2022 replaced by random numbers --------------------------
cat("B. Croatian data after December 2022 replaced by random numbers\n")
set.seed(20261106)
cB <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) {
  y_r <- y_hr[[s]]
  y_r[post] <- rnorm(length(post), 0, 10)
  b0 <- bn[[s]][[v]]; b1 <- estimate_bn(s, v, y = y_r)
  # the variance depends only on the pre-period: its terms are compared too
  m0 <- avg_effect(b0$basis$reest, b0$coef$reest, y_hr[[s]], b0$obs, post)
  m1 <- avg_effect(b1$basis$reest, b1$coef$reest, y_r, b1$obs, post)
  data.table(series = s, version = v,
             diff_tw = max(abs(b0$tw - b1$tw)), diff_reest = max(abs(b0$reest - b1$reest)),
             diff_projection = max(abs(b0$projection - b1$projection)),
             diff_variance = abs(m0$se^2 - m1$se^2))
}))))
print(cB, row.names = FALSE, digits = 3)
okB <- all(as.matrix(cB[, -(1:2)]) < tol)
cat("   outcome:", if (okB) "OK (the counterfactual does not change)" else "FAILED: the script stops", "\n\n")
if (!okB) halt("Check B (random post-period) failed: no estimates.")

# --- C. Projection (divisions, k = 2) = Bai and Wang pre of step 3.1 ------------------------
cat("C. Projection variant (divisions, k = 2) = Bai and Wang pre counterfactual (step 3.1)\n")
bw_m <- fread(file.path(path_output, "phase3_estimation", "bai_wang_monthly.csv"))
cC <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) {
  F <- pt_div[[v]]$u * sqrt(nrow(pt_div[[v]]$Z))
  X <- cbind(1, F, D_of[[s]])
  b <- solve(crossprod(X[pre, ]), crossprod(X[pre, ], y_hr[[s]][pre]))
  bw <- drop(cbind(1, F[post, ]) %*% b[1:(k + 1)])
  csv <- if (s == "TOTAL") max(abs(bn[[s]][[v]]$projection -
                                   bw_m[version == v][order(month)]$counterfactual_pre)) else NA_real_
  data.table(series = s, version = v, diff_exact_ols = max(abs(bn[[s]][[v]]$projection - bw)),
             diff_csv_step31 = csv)
}))))
# for CP111 step 3.1 saves only January 2023 (bai_wang_summary.csv, 4 decimals)
bw_s <- fread(file.path(path_output, "phase3_estimation", "bai_wang_summary.csv"))
cf_cp111 <- as.numeric(sub(".*counterfactual ([-0-9.]+);.*", "\\1",
                           bw_s[series == "CP111" & quantity == "impact_jan2023", note]))
d_cp111 <- abs(bn$CP111$std$projection[1] - cf_cp111)
print(cC, row.names = FALSE, digits = 3)
cat("   CP111 std, January 2023, against bai_wang_summary.csv (4 decimals):", format(d_cp111, digits = 3), "\n")
# the step 3.1 csv is rounded to 6 decimals
okC <- all(cC$diff_exact_ols < tol) && all(cC$diff_csv_step31 < 1e-6, na.rm = TRUE) && d_cp111 < 5e-5
cat("   outcome:", if (okC) "OK" else "FAILED: the script stops", "\n\n")
if (!okC) halt("Check C (projection = Bai and Wang) failed: no estimates.")

# --- D. Internal consistency: basis and coefficients reproduce the counterfactuals ---------------
cD <- max(sapply(bn, function(x) sapply(x, function(b) max(
  abs(drop(b$basis$tw[post, ] %*% b$coef$tw) - b$tw),
  abs(drop(b$basis$reest[post, ] %*% b$coef$reest) - b$reest)))))
cat("D. y(0) = c_t' coef in the basis of each version: maximum difference", format(cD, digits = 3), "\n")
okD <- cD < tol

# --- E. Rotation: rho_1, rho_2, R^2 against step 3.0 ---------------------------------
rho30 <- fread(file.path(path_output, "phase3_estimation", "rho_diagnostics.csv"))[grepl("^phase 3", sample)]
rot <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v)
  data.table(panel = "divisions", k = k, series = s, version = v, t(bn[[s]][[v]]$diag))))))
cE <- merge(rot, rho30[, .(series, version, s_rho1 = rho1, s_rho2 = rho2, s_r2_f1 = r2_f1, s_r2_f2 = r2_f2)],
            by = c("series", "version"))
dE <- cE[, max(abs(c(rho1 - s_rho1, rho2 - s_rho2, r2_f1 - s_r2_f1, r2_f2 - s_r2_f2)))]
cat("E. rho_1, rho_2, R^2 against rho_diagnostics.csv (4 decimals): maximum difference",
    format(dE, digits = 3), "\n")
okE <- nrow(cE) == 4 && dE < 5e-5

# --- F. Loading term = HAC sandwich on (1, F_t) in the pre-period ---------------------------
mT <- lapply(versions, function(v) {
  b <- bn$TOTAL[[v]]
  lapply(c(reest = "reest", tw = "tw"), function(m)
    avg_effect(b$basis[[m]], b$coef[[m]], y_hr$TOTAL, b$obs, post))
})
cF <- max(sapply(versions, function(v) sapply(c("reest", "tw"), function(m) {
  b <- bn$TOTAL[[v]]; C <- b$basis[[m]]; Cp <- C[b$obs, ]
  eps <- y_hr$TOTAL[b$obs] - drop(Cp %*% b$coef[[m]])
  B <- solve(crossprod(Cp)); S <- lrv_mat(Cp * eps, 4) * nrow(Cp)
  cb <- colMeans(C[post, ])
  abs(drop(t(cb) %*% B %*% S %*% B %*% cb) - mT[[v]][[m]]$v_loading)
})))
cat("F. (1/T0) cbar' Q^-1 Phi Q^-1 cbar = cbar' (C'C)^-1 S (C'C)^-1 cbar: difference", format(cF, digits = 3), "\n")
cat("   mean of the Croatian pre-period residuals (choice 3):",
    format(max(abs(unlist(lapply(mT, lapply, `[[`, "mean_eps")))), digits = 3), "\n")
okF <- cF < 1e-14 && max(abs(unlist(lapply(mT, lapply, `[[`, "mean_eps")))) < tol

# --- Robustness in the appendix: groups ------------------------------------------------------
pt_g3  <- lapply(grp$Z, pca_tall, k = 3)
pt_g14 <- lapply(grp$Z, pca_tall, k = 14)
rob <- rbindlist(lapply(versions, function(v) {
  g3  <- estimate_bn("TOTAL", v, pt = pt_g3[[v]], kk = 3)
  g14 <- estimate_bn("TOTAL", v, pt = pt_g14[[v]], kk = 14)
  F <- pt_g14[[v]]$u * sqrt(nrow(pt_g14[[v]]$Z))
  X <- cbind(1, F)
  pcr <- drop(X[post, ] %*% solve(crossprod(X[pre, ]), crossprod(X[pre, ], y_hr$TOTAL[pre])))
  rbind(
    data.table(version = v, quantity = "groups_k3_avg_effect_reest", estimate = mean(y_hr$TOTAL[post] - g3$reest)),
    data.table(version = v, quantity = "groups_k3_avg_effect_tw", estimate = mean(y_hr$TOTAL[post] - g3$tw)),
    data.table(version = v, quantity = "groups_k14_avg_effect_projection", estimate = mean(y_hr$TOTAL[post] - g14$projection)),
    data.table(version = v, quantity = "groups_k14_avg_effect_pcr", estimate = mean(y_hr$TOTAL[post] - pcr)),
    data.table(version = v, quantity = "groups_k14_max_diff_projection_pcr", estimate = max(abs(g14$projection - pcr))),
    data.table(version = v, quantity = paste0("groups_k3_", names(g3$diag)), estimate = unname(g3$diag)))
}))
dG <- max(rob[grepl("max_diff", quantity), estimate])
cat("G. Projection on the groups (k = 14) = PCR (OLS on 1 and 14 factors, pre): maximum difference",
    format(dG, digits = 3), "\n\n")
okG <- dG < tol

cat("Summary: A =", okA, "| B =", okB, "| C =", okC, "| D =", okD, "| E =", okE, "| F =", okF, "| G =", okG, "\n")
sink()
stopifnot(okD, okE, okF, okG)

# --- Save ---------------------------------------------------------------------------------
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
    rbind(row("TOTAL", v, m, "avg_effect_36_months", r$estimate, r$se, r$z, r$p,
              note = sprintf("var_loading = %.6g; var_noise = %.6g; Omega = %.6g; sigma2 pre = %.6g; L = %d; T0 = %d; T1 = %d",
                             r$v_loading, r$v_noise, r$omega, r$sigma2, r$L, r$T0, r$T1)),
          row("TOTAL", v, m, "var_loading", r$v_loading),
          row("TOTAL", v, m, "var_noise", r$v_noise))
  }))),
  lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versions, function(v) rbindlist(lapply(c(methods, projection = "projection"), function(m) {
    b <- bn[[s]][[v]]; y0 <- b[[m]][1]
    row(s, v, m, "jan2023_observed_minus_counterfactual", y_hr[[s]][post[1]] - y0,
        note = sprintf("descriptive, no test; observed %.4f; counterfactual %.4f", y_hr[[s]][post[1]], y0))
  }))))),
  list(rob[, row("TOTAL", version, "appendix", quantity, estimate,
                 note = "robustness in the appendix: point estimate only")])))
num <- c("estimate", "se", "ci_low", "ci_high", "statistic", "p_value")
fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_ng_summary.csv"))

rot_all <- rbind(rot, rbindlist(lapply(versions, function(v)
  data.table(panel = "groups", k = 3, series = "TOTAL", version = v,
             t(setNames(rob[version == v & grepl("^groups_k3_(rho|r2)", quantity), estimate],
                        sub("groups_k3_", "", rob[version == v & grepl("^groups_k3_(rho|r2)", quantity), quantity])))))),
  fill = TRUE)
fwrite(rot_all[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)],
       file.path(out_dir, "bai_ng_rotation.csv"))
cat("\nWritten bai_ng_monthly.csv, bai_ng_summary.csv, bai_ng_rotation.csv in", out_dir, "\n")
