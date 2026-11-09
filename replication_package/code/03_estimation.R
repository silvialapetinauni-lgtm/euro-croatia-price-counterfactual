# =============================================================================
# 03_estimation.R
# Estimates on Croatia: Bai-Wang, Bai-Ng, benchmark OLS, FarmTreat; main results.
# Pre-treatment: Jan 2005 - Dec 2022 (216 months); post: Jan 2023 - Dec 2025 (36).
# Effects on monthly inflation are in percentage points per month; impact and
# cumulated effects are in percentage points of the price level.
# =============================================================================

z95 <- qnorm(0.975)
T0 <- length(pre); T1 <- length(post)
D_vat <- cbind(vat17 = as.numeric(vat17))                # January 2017 impulse (CP111)
lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))       # Newey-West lag: 4 for 216 months, 3 for 36
# Newey-West (Bartlett) long-run variance of the rows of g, no degrees-of-freedom correction
lrv <- function(g, L) {
  g <- as.matrix(g); n <- nrow(g)
  S <- crossprod(g) / n
  for (l in seq_len(L)) {
    G <- crossprod(g[-(1:l), , drop = FALSE], g[1:(n - l), , drop = FALSE]) / n
    S <- S + (1 - l / (L + 1)) * (G + t(G))
  }
  S
}
p_normal <- function(z) 2 * pnorm(-abs(z))

# --- 1. Rotation condition of Bai-Ng (checked before any estimate on Croatia) -----------
# Second canonical correlation between the factors of the tall PCA (controls, 2005-2025) and
# of the wide PCA (controls and Croatia, 2005-2022). Rule fixed in advance: Bai-Ng is used in
# the main text only if rho_2 >= 1/sqrt(2) (TOTAL, standardised).
rotation <- t(sapply(c("TOTAL", "CP111"), function(s) sapply(c("std", "nostd"), function(v) {
  Z <- ctrl$divisions[[v]]
  obs <- setdiff(pre, if (s == "CP111") which(vat17) else integer(0))
  y <- hr[obs, s]
  yc <- (y - mean(y)) / (if (v == "std") sd(y) else 1)
  cancor(pca_fl(Z, k_div)$F[obs, ], pca_fl(cbind(Z[obs, ], yc), k_div)$F)$cor[2]
})))
cat("\nBai-Ng rotation, rho_2 (rule: >= 0.71 on TOTAL, standardised):\n")
print(round(rotation, 3))
stopifnot(rotation["TOTAL", "std"] >= 1 / sqrt(2))

# --- 2. Bai and Wang (2026), division panel, k = 2 ---------------------------------------------
# y_t(d) = a(d) + lambda(d)' f_t + e_t, d = 0 before and 1 after the euro. OLS on (1, f_t) in
# each period; systematic effect tau*_t = [a(1) - a(0)] + [lambda(1) - lambda(0)]' f_t.
# Variance (Proposition 1 and Appendix A.2 of the paper): V_t = c_t' (S0 + S1) c_t +
# dl' Var(f_t) dl, with HAC sandwiches S_d and Var(f_t) from the estimated loadings.
pca_bw <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  F <- sv$u[, 1:k, drop = FALSE] * sqrt(nrow(Z))
  L <- sv$v[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], k) / sqrt(nrow(Z))
  list(F = F, L = L, E = Z - F %*% t(L))
}
ols_hac <- function(X, y) {
  b <- drop(solve(crossprod(X), crossprod(X, y)))
  u <- drop(y - X %*% b)
  B <- solve(crossprod(X))
  list(b = b, u = u, V = B %*% (lrv(X * u, lag_nw(nrow(X))) * nrow(X)) %*% B)
}
bai_wang <- function(p, y, pre, post, D = NULL) {
  F <- p$F; q <- ncol(F) + 1
  r0 <- ols_hac(cbind(1, F, D)[pre, , drop = FALSE], y[pre])
  r1 <- ols_hac(cbind(1, F)[post, , drop = FALSE], y[post])
  b0 <- r0$b[1:q]; V0 <- r0$V[1:q, 1:q]
  db <- r1$b - b0
  C  <- cbind(1, F[post, , drop = FALSE])
  N  <- nrow(p$L)
  Qi <- solve(crossprod(p$L) / N)
  Vf <- sapply(post, function(t) drop(t(db[-1]) %*% (Qi %*% (crossprod(p$L, p$L * p$E[t, ]^2) / N) %*% Qi / N) %*% db[-1]))
  monthly <- data.table(month = dates[post], counterfactual = drop(C %*% b0), tau = drop(C %*% db),
                        constant_part = db[1], loadings_part = drop(F[post, , drop = FALSE] %*% db[-1]),
                        se = sqrt(rowSums((C %*% (V0 + r1$V)) * C) + Vf))
  cb <- colMeans(C)
  # Chow test (classical F) for a break in January 2023
  idx <- c(pre, post)
  rss_r <- sum(lm.fit(cbind(1, F)[idx, ], y[idx])$residuals^2)
  rss_u <- sum(r0$u^2) + sum(r1$u^2)
  df2 <- length(idx) - 2 * q
  chow <- ((rss_r - rss_u) / q) / (rss_u / df2)
  # Constant-only version: one regression on (1, f_t, post dummy) over 2005-2025
  rc <- ols_hac(cbind(1, F, post = as.numeric(seq_len(nrow(F)) %in% post), D)[idx, , drop = FALSE], y[idx])
  list(monthly = monthly, b0 = b0,
       average = c(estimate = sum(cb * db), se = sqrt(drop(t(cb) %*% (V0 + r1$V) %*% cb) + sum(Vf) / T1^2)),
       shift = c(estimate = db[[1]], se = sqrt(V0[1, 1] + r1$V[1, 1])),
       chow = c(F = chow, df1 = q, df2 = df2, p = pf(chow, q, df2, lower.tail = FALSE)),
       constant_only = c(estimate = rc$b[["post"]], se = sqrt(rc$V["post", "post"])))
}
bw_pca <- lapply(ctrl$divisions, pca_bw, k = k_div)
bw     <- lapply(bw_pca, function(p) bai_wang(p, hr[, "TOTAL"], pre, post))
bw_k1  <- lapply(ctrl$divisions, function(Z) bai_wang(pca_bw(Z, 1), hr[, "TOTAL"], pre, post))

# Table of the Bai-Wang section
bw_table <- function(v) {
  b <- bw[[v]]
  pv <- function(p) if (p < 0.001) "$<$0.001" else fmt(p, 3)
  line <- function(label, est, se, stat, p) {
    ci <- if (is.na(se)) "--" else sprintf("[%s, %s]", fmt(est - z95 * se, 3), fmt(est + z95 * se, 3))
    sprintf("%s & %s & %s & %s & %s & %s \\\\", label, if (is.na(est)) "--" else fmt(est, 3),
            if (is.na(se)) "--" else fmt(se, 3), ci, stat, p)
  }
  ratio <- function(x) x[[1]] / x[[2]]
  c("\\begin{table}[H]", "\\centering", "\\small", "\\begin{tabular}{lccccc}", "\\toprule",
    " & Estimate & s.e. & 95\\% CI & Statistic & $p$-value \\\\", "\\midrule",
    line("Average effect over 36 months, $\\bar\\tau^*$", b$average[[1]], b$average[[2]],
         sprintf("$z = %s$", fmt(ratio(b$average))), pv(p_normal(ratio(b$average)))),
    line("Constant shift, $\\hat a(1) - \\hat a(0)$", b$shift[[1]], b$shift[[2]],
         sprintf("$t = %s$", fmt(ratio(b$shift))), pv(p_normal(ratio(b$shift)))),
    line(sprintf("Chow test, break in Jan.~2023, $F(%d, %d)$", b$chow[["df1"]], b$chow[["df2"]]), NA, NA,
         sprintf("$F = %s$", fmt(b$chow[["F"]])), pv(b$chow[["p"]])),
    line("Constant-only version, post dummy", b$constant_only[[1]], b$constant_only[[2]],
         sprintf("$z = %s$", fmt(ratio(b$constant_only))), pv(p_normal(ratio(b$constant_only)))),
    "\\midrule",
    line("$k = 1$: average effect over 36 months", bw_k1[[v]]$average[[1]], NA, "--", "--"),
    line("$k = 1$: constant shift, $\\hat a(1) - \\hat a(0)$", bw_k1[[v]]$shift[[1]], NA, "--", "--"),
    "\\bottomrule", "\\end{tabular}",
    paste0("\\caption{Bai and Wang, \\texttt{TOTAL}, ", if (v == "std") "standardised" else "non-standardised",
           " version: effects on monthly inflation (pp per month), division panel, $k = 2$. Newey--West HAC standard ",
           "errors ($L = 4$ pre, $3$ post); for $\\bar\\tau^*$ they include the factor-estimation term. Constant-only ",
           "version: one regression over 2005--2025 of $y_t$ on $(1, \\hat f_t, \\mathbf{1}\\{t \\ge \\text{Jan.~2023}\\})$. ",
           "$k = 1$: robustness, point estimates only.}"),
    paste0("\\label{tab:bw-total-", v, "}"), "\\end{table}")
}
writeLines(bw_table("std"),   "output/tables/bai_wang_TOTAL_std.tex")
writeLines(bw_table("nostd"), "output/tables/bai_wang_TOTAL_nostd.tex")

# Figures of the Bai-Wang section: tau*_t with 95% interval, and its decomposition
for (v in c("std", "nostd")) {
  x <- bw[[v]]$monthly
  lo <- x$tau - z95 * x$se; hi <- x$tau + z95 * x$se
  room <- function(r) c(r[1], r[2] + 0.3 * diff(r))      # space for the legend
  png(sprintf("output/figures/bai_wang_tau_%s.png", v), width = 7, height = 6.2, units = "in", res = 200, pointsize = 10)
  par(mfrow = c(2, 1), mar = c(3, 4.2, 2.4, 1), las = 1)
  plot(x$month, x$tau, type = "n", ylim = room(range(lo, hi, 0)), xlab = "", ylab = "pp per month", bty = "n",
       main = "(a) Systematic effect with 95% interval", adj = 0, font.main = 1, cex.main = 1)
  polygon(c(x$month, rev(x$month)), c(lo, rev(hi)), col = "#cde2fb", border = NA)
  abline(h = 0, col = "grey50")
  lines(x$month, x$tau, type = "o", pch = 16, cex = 0.7, col = "#2a78d6", lwd = 2)
  plot(x$month, x$loadings_part, type = "n", ylim = room(range(x$constant_part, x$loadings_part, 0)), xlab = "",
       ylab = "pp per month", bty = "n", main = "(b) Decomposition: constant part and loadings part", adj = 0,
       font.main = 1, cex.main = 1)
  abline(h = 0, col = "grey50")
  lines(x$month, x$constant_part, col = "#eb6834", lwd = 2, lty = 2)
  lines(x$month, x$loadings_part, type = "o", pch = 16, cex = 0.7, col = "#2a78d6", lwd = 2)
  legend("topleft", c("constant part", "loadings part"), col = c("#eb6834", "#2a78d6"), lwd = 2, lty = c(2, 1),
         bty = "n", cex = 0.85, horiz = TRUE)
  invisible(dev.off())
}

# --- 3. Bai and Ng (2021), tall-wide imputation, division panel, k = 2 -----------------------------
# Same algorithm as in the CV (tall block 2005-2025, wide block 2005-2022); main version with
# re-estimation. Effect theta_t = observed - counterfactual. Variance of the average effect
# (Section 5.2 of the paper, with a HAC long-run variance in place of sigma^2):
#   V = (1/T0) cbar' Q^-1 Phi Q^-1 cbar + (1/T1) Omega,
# c_t = (1, F_t')' in the basis of the re-estimated counterfactual, Q and Phi (Newey-West of
# c_t e_t) on the pre-treatment months, Omega = long-run variance of the pre-treatment residuals.
bai_ng_average <- function(Z, y, standardise) {
  N <- ncol(Z)
  mu <- mean(y[pre]); sc <- if (standardise) sd(y[pre]) else 1
  yc <- (y[pre] - mu) / sc
  tall <- pca_fl(Z, k_div)
  wide <- pca_fl(cbind(Z[pre, ], yc), k_div)
  Lw <- wide$L[1:N, ]
  common <- drop(tall$F %*% t(solve(crossprod(Lw), crossprod(Lw, tall$L))) %*% wide$L[N + 1, ])
  y_full <- c(yc, mean(yc - common[pre]) + common[post])
  full <- pca_fl(cbind(Z, y_full - mean(y_full)), k_div)
  C <- cbind(1, full$F)
  coef <- c(mu + sc * mean(yc - drop(full$F %*% full$L[N + 1, ])[pre]), sc * full$L[N + 1, ])
  y0 <- drop(C %*% coef)
  eps <- y[pre] - y0[pre]
  Qi <- solve(crossprod(C[pre, ]) / T0)
  cb <- colMeans(C[post, ])
  v <- drop(t(cb) %*% Qi %*% lrv(C[pre, ] * eps, lag_nw(T0)) %*% Qi %*% cb) / T0 + drop(lrv(eps, lag_nw(T0))) / T1
  theta <- y[post] - y0[post]
  list(counterfactual = y0[post], theta = theta, estimate = mean(theta), se = sqrt(v))
}
bn <- list(std = bai_ng_average(ctrl$divisions$std, hr[, "TOTAL"], TRUE),
           nostd = bai_ng_average(ctrl$divisions$nostd, hr[, "TOTAL"], FALSE))
bn_jan23 <- unname(hr[post[1], "TOTAL"]) - bn$std$counterfactual[1]
bn_without_reest <- mean(hr[post, "TOTAL"] - bai_ng(ctrl$divisions$std, hr[, "TOTAL"], T0, post, TRUE)$tw)
# Robustness: group panel with k = 3, and with the k = 14 factors of FarmTreat (where the
# imputation reduces to principal component regression)
bn_groups_k3 <- mean(hr[post, "TOTAL"] - bai_ng(ctrl$groups$std, hr[, "TOTAL"], T0, post, TRUE, k = 3)$reest)
F14 <- pca_fl(ctrl$groups$std, 14)$F
pcr_k14 <- mean(hr[post, "TOTAL"] - drop(cbind(1, F14)[post, ] %*% lm.fit(cbind(1, F14)[pre, ], hr[pre, "TOTAL"])$coefficients))

# --- 4. Benchmark OLS: the same item in the 25 donor countries -------------------------------------
ols <- lapply(c(TOTAL = "TOTAL", CP111 = "CP111"), function(s) {
  D <- if (s == "CP111") D_vat else NULL
  b <- lm.fit(cbind(1, bench[[s]], D)[pre, ], hr[pre, s])$coefficients
  cf <- drop(cbind(1, bench[[s]])[post, ] %*% b[1:26])          # the impulse is zero after 2017
  data.table(month = dates[post], counterfactual = cf, effect = hr[post, s] - cf)
})

# --- 5. FarmTreat (Fan, Masini and Medeiros, 2022), group panel, k from the CV ---------------------
# Factors from the controls; OLS of Croatia on (1, f_t) pre-treatment; lasso of the residual on
# the idiosyncratic components of the controls (penalty by BIC). Counterfactual = factor part +
# lasso part. Block inference: the pre-treatment residuals in overlapping blocks of 36
# consecutive months give the 95% band and the p-value of the cumulated effect.
farmtreat <- function(Z, y, pre, k, standardise, D = NULL) {
  sv <- svd(Z, nu = k, nv = k)
  F <- sv$u * sqrt(nrow(Z))
  U <- Z - sv$u %*% (sv$d[1:k] * t(sv$v))
  X <- cbind(1, F, D)
  b <- lm.fit(X[pre, , drop = FALSE], y[pre])$coefficients
  la <- lasso_bic(U[pre, , drop = FALSE], y[pre] - drop(X[pre, , drop = FALSE] %*% b), U, standardise)
  list(cf = drop(X %*% b) + la$pred, selected = la$selected)
}
farmtreat_path <- function(cf, y, pre, post) {
  eff <- y[post] - cf[post]
  res <- y[pre] - cf[pre]
  Bc <- t(sapply(seq_len(length(res) - length(post) + 1), function(s) cumsum(res[s:(s + length(post) - 1)])))
  q <- function(p) apply(Bc, 2, quantile, probs = p, names = FALSE)
  cum <- cumsum(eff)
  data.table(month = dates[post], h = seq_along(post), counterfactual = cf[post], effect = eff, cumulated = cum,
             cum_low = cum - q(0.975), cum_high = cum - q(0.025),
             cum_p = (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1))
}
ft_fit <- lapply(c(std = "std", nostd = "nostd"), function(v) farmtreat(ctrl$groups[[v]], hr[, "TOTAL"], pre, k_cv[[v]], v == "std"))
ft <- lapply(ft_fit, function(f) farmtreat_path(f$cf, hr[, "TOTAL"], pre, post))
ft_cp111 <- farmtreat_path(farmtreat(ctrl$groups$std, hr[, "CP111"], pre, k_cv[["std"]], TRUE, D_vat)$cf, hr[, "CP111"], pre, post)
cat("\nFarmTreat lasso on the actual pre-treatment period (TOTAL, standardised):",
    if (length(ft_fit$std$selected)) paste(ft_fit$std$selected, collapse = ", ") else "no series", "\n")
cat("CP111, cumulated effect of FarmTreat (appendix, descriptive): Dec 2023", round(ft_cp111$cumulated[12], 2),
    "- Dec 2025", round(ft_cp111$cumulated[36], 2), "\n")

# Check: with the data as at the last CV origin (Dec 2019), the estimation functions reproduce the CV forecasts
o <- origins[61]; tf <- (o + 1):(o + horizon)
y_cv <- hr_deseason("TOTAL", o)
Zg <- scale(deseason_ctrl(ctrl_raw$groups, o + horizon)); Fd <- pca_bw(scale(deseason_ctrl(ctrl_raw$divisions, o + horizon)), k_div)$F
cv_last <- cv_fc[origin == 61 & series == "TOTAL" & version == "std"]
check <- c(FarmTreat = max(abs(farmtreat(Zg, y_cv, 1:o, k_cv[["std"]], TRUE)$cf[tf] - cv_last[method == "FarmTreat" & k == k_cv[["std"]], forecast])),
           BaiWang = max(abs(drop(cbind(1, Fd)[tf, ] %*% lm.fit(cbind(1, Fd)[1:o, ], y_cv[1:o])$coefficients) -
                               cv_last[method == "BaiWang_pre", forecast])))
stopifnot(check < 1e-8)

# --- 6. Main results ---------------------------------------------------------------------------
# Impact in January 2023: t = effect / CV RMSE at h = 1, and empirical p = (1 + #{|e| >= |effect|}) /
# (n + 1) over the n CV errors at h = 1 (61 for TOTAL, 60 for CP111).
impact_test <- function(ser, meth, effect, kk = NA) {
  e <- cv_err[series == ser & version == "std" & h == 1 & method == meth & (is.na(kk) | k == kk), level_error]
  rmse <- sqrt(mean(e^2))
  data.table(series = ser, outcome = "impact_jan2023", method = meth, estimate = effect, rmse_cv_h1 = rmse,
             t = effect / rmse, p_value = (1 + sum(abs(e) >= abs(effect))) / (length(e) + 1))
}
bw_impact <- sapply(c("TOTAL", "CP111"), function(s) {
  b0 <- lm.fit(cbind(1, bw_pca$std$F, if (s == "CP111") D_vat)[pre, ], hr[pre, s])$coefficients[1:(k_div + 1)]
  unname(hr[post[1], s]) - sum(c(1, bw_pca$std$F[post[1], ]) * b0)
})
avg <- rbind(bw$std$average, c(bn$std$estimate, bn$std$se))
results <- rbind(
  impact_test("TOTAL", "FarmTreat", ft$std$effect[1], k_cv[["std"]]),
  impact_test("TOTAL", "OLS_benchmark", ols$TOTAL$effect[1]),
  impact_test("TOTAL", "BaiWang_pre", bw_impact[["TOTAL"]]),
  data.table(series = "TOTAL", outcome = "impact_jan2023", method = "BaiNg (descriptive)", estimate = bn_jan23),
  ft$std[h %in% c(12, 36), .(series = "TOTAL", outcome = ifelse(h == 12, "cumulated_dec2023", "cumulated_dec2025"),
                             method = "FarmTreat", estimate = cumulated, p_value = cum_p, band_low = cum_low,
                             band_high = cum_high)],
  data.table(series = "TOTAL", outcome = "average_effect_36m", method = c("BaiWang", "BaiNg"), estimate = avg[, 1],
             p_value = p_normal(avg[, 1] / avg[, 2]), band_low = avg[, 1] - z95 * avg[, 2],
             band_high = avg[, 1] + z95 * avg[, 2]),
  impact_test("CP111", "FarmTreat", ft_cp111$effect[1], k_cv[["std"]]),
  impact_test("CP111", "OLS_benchmark", ols$CP111$effect[1]),
  impact_test("CP111", "BaiWang_pre", bw_impact[["CP111"]]),
  fill = TRUE)
results[, threshold := z95 * rmse_cv_h1]
setcolorder(results, c("series", "outcome", "method", "estimate", "rmse_cv_h1", "threshold", "t", "p_value",
                       "band_low", "band_high"))
cat("\nMain results (standardised version):\n")
print(results, digits = 3)
fwrite(results[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)], "output/tables/main_results.csv")

robustness <- data.table(
  specification = c("Bai-Wang, k = 1: average effect", "Bai-Wang, constant only: post dummy",
                    "Bai-Wang, non-standardised: average effect", "Bai-Ng, non-standardised: average effect",
                    "Bai-Ng without re-estimation: average effect", "Bai-Ng, group panel, k = 3: average effect",
                    "Bai-Ng, group panel, k = 14 (= PCR): average effect",
                    "FarmTreat, non-standardised (k from the CV): cumulated effect Dec 2025"),
  estimate = round(c(bw_k1$std$average[["estimate"]], bw$std$constant_only[["estimate"]], bw$nostd$average[["estimate"]],
                     bn$nostd$estimate, bn_without_reest, bn_groups_k3, pcr_k14, ft$nostd$cumulated[36]), 4))
cat("\nRobustness (point estimates):\n")
print(robustness)
fwrite(robustness, "output/tables/robustness.csv")

# --- 7. Step or ramp? Observed inflation, counterfactuals and cumulated effects (TOTAL) ---------------------
cols <- c(FarmTreat = "#2a78d6", `Bai and Ng` = "#eb6834", `Bai and Wang` = "#1baf7a", `Benchmark OLS` = "#eda100")
ltys <- c(1, 2, 4, 3)
cf  <- list(ft$std$counterfactual, bn$std$counterfactual, bw$std$monthly$counterfactual, ols$TOTAL$counterfactual)
cum <- list(ft$std$cumulated, cumsum(bn$std$theta), cumsum(bw$std$monthly$tau), cumsum(ols$TOTAL$effect))
m <- dates[post]
png("output/figures/step_or_ramp_TOTAL.png", width = 13, height = 4.8, units = "in", res = 160)
par(mfrow = c(1, 2), mar = c(2.5, 4.5, 2.5, 1))
yl <- range(hr[post, "TOTAL"], unlist(cf)); yl[2] <- yl[2] + 0.35 * diff(yl)
plot(m, hr[post, "TOTAL"], type = "n", ylim = yl, xlab = "", ylab = "percentage points per month", bty = "n",
     main = "A. Monthly inflation: observed and counterfactuals", adj = 0, font.main = 1)
abline(h = 0, col = "grey50")
lines(m, hr[post, "TOTAL"], lwd = 2.2)
for (j in 1:4) lines(m, cf[[j]], col = cols[j], lty = ltys[j], lwd = 1.6)
legend("topright", c("Croatia, observed", names(cols)), col = c("black", cols), lty = c(1, ltys),
       lwd = c(2.2, rep(1.6, 4)), bty = "n", cex = 0.8, ncol = 2)
yl <- range(ft$std$cum_low, ft$std$cum_high, unlist(cum), 0); yl[2] <- yl[2] + 0.2 * diff(yl)
plot(m, ft$std$cumulated, type = "n", ylim = yl, xlab = "", ylab = "percentage points", bty = "n",
     main = "B. Cumulated effect on the price level", adj = 0, font.main = 1)
polygon(c(m, rev(m)), c(ft$std$cum_low, rev(ft$std$cum_high)), col = adjustcolor(cols[1], 0.15), border = NA)
abline(h = 0, col = "grey50")
for (j in 1:4) lines(m, cum[[j]], col = cols[j], lty = ltys[j], lwd = if (j == 1) 2.2 else 1.6)
legend("topleft", c("FarmTreat, 95% band (blocks)",
                    sprintf("%s: %.1f in Dec 2025%s", names(cols), sapply(cum, tail, 1), c("", rep(" (descriptive)", 3)))),
       col = c(adjustcolor(cols[1], 0.15), cols), lty = c(1, ltys), lwd = c(8, 2.2, rep(1.6, 3)), bty = "n", cex = 0.8)
invisible(dev.off())
