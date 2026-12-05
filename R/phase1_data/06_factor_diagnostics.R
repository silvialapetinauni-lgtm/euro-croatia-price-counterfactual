# =====================================================================
# 06_factor_diagnostics.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Diagnostics on the factor structure of the controls (design document
# v2.12, Sec. 8.7; step 1b.4 of the outline). Controls only, so there is no
# firewall problem: the post period can be used too. Two panels (divisions,
# groups) and two versions (standardised, not standardised).
#
#   1. Factor strength: scree plot; for the first 5 factors, on how many
#      series, countries and items they load (R2 of each series on the single factor).
#   2. Residual correlation: mean |corr| between series of the same country
#      against different countries (for groups also the same division), k = 2, 3, 4.
#   3. Loading stability: PCA on 2005-2020 and 2021-2025, generalised
#      correlation of Pelger and Xiong (2022) in [0, k]; reference:
#      2005-2012 against 2013-2020.
#   4. Regime change (Ahn and Luciani, 2024): ratio between the 1st and 2nd
#      eigenvalue on rolling windows of 5 and 10 years, month by month.
#
# Input:  data/processed/controls_*/controls_*_deseas_{std,nostd}.rds
#         (run R/phase1_data/03_transform_data.R first)
# Output: output/phase1_data/factor_diagnostics/*.csv and figures/*.png
# Run from the repository root. Time: about 1 minute.
# =====================================================================

library(data.table)

pp      <- "data/processed"
out_dir <- "output/phase1_data/factor_diagnostics"
fig_dir <- file.path(out_dir, "figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

cal  <- readRDS(file.path(pp, "support", "calendar.rds"))
year <- cal$year
levels_  <- c(divisions = "divisions", groups = "groups")
versions <- c(std = "standardised", nostd = "not standardised")

read_panel <- function(lev, v) {
  d <- readRDS(file.path(pp, paste0("controls_", lev), paste0("controls_", lev, "_deseas_", v, ".rds")))
  stopifnot(identical(d$time, cal$time))
  as.matrix(d[, -1])
}
# Prepares a sub-period: centres and, in the std version, re-standardises
prepare <- function(X, v) if (v == "std") scale(X) else scale(X, scale = FALSE)

# Generalised correlation (Pelger and Xiong, 2022, Sec. 6): between 0 and k
gen_corr <- function(L1, L2)
  sum(diag(solve(crossprod(L1), crossprod(L1, L2)) %*% solve(crossprod(L2), crossprod(L2, L1))))

strength <- resid_corr <- stabil <- regime <- eigvals <- list()

for (lev in levels_) for (v in names(versions)) {
  X  <- prepare(read_panel(lev, v), v)
  TT <- nrow(X); N <- ncol(X)
  ids     <- colnames(X)
  country <- sub("_.*", "", ids)
  item    <- sub("^[A-Z]{2}_", "", ids)
  divi    <- substr(item, 1, 4)                    # CP01, CP02, ...
  sv <- svd(X, nu = 10, nv = 10)
  ev <- sv$d^2
  eigvals[[paste(lev, v)]] <- data.table(panel = lev, version = versions[[v]], factor = 1:10,
                                         variance_share = ev[1:10] / sum(ev),
                                         ratio_to_next = ev[1:10] / ev[2:11])

  # 1. Strength: R2 of each series on factor j alone (orthogonal factors)
  Fj <- sv$u[, 1:5] * sqrt(TT)
  r2 <- cor(Fj, X)^2
  strength[[paste(lev, v)]] <- rbindlist(lapply(1:5, function(j) {
    r <- r2[j, ]; sel <- r > 0.05
    pc <- tapply(r, country, sum); pd <- tapply(r, divi, sum)
    data.table(panel = lev, version = versions[[v]], factor = j,
               variance_share = ev[j] / sum(ev),
               series_R2_above_005 = sum(sel), series_share = mean(sel),
               countries_reached = uniqueN(country[sel]),
               mean_R2 = mean(r),
               top_country = names(which.max(pc)), top_country_share = max(pc) / sum(r),
               top_division = names(which.max(pd)), top_division_share = max(pd) / sum(r))
  }))

  # 2. Residual correlation after k factors
  # (names differ from the table columns, so they are not confused inside data.table)
  M_country <- outer(country, country, "==")
  M_div     <- outer(divi, divi, "==")
  resid_corr[[paste(lev, v)]] <- rbindlist(lapply(2:4, function(k) {
    E <- X - sv$u[, 1:k] %*% diag(sv$d[1:k], nrow = k) %*% t(sv$v[, 1:k])
    C <- abs(cor(E)); diag(C) <- NA
    m <- function(sel) mean(C[sel], na.rm = TRUE)
    data.table(panel = lev, version = versions[[v]], k = k,
               same_country = m(M_country), different_countries = m(!M_country),
               same_country_same_div      = if (lev == "groups") m(M_country & M_div) else NA_real_,
               same_country_different_div = if (lev == "groups") m(M_country & !M_div) else NA_real_,
               different_countries_same_div = if (lev == "groups") m(!M_country & M_div) else NA_real_)
  }), fill = TRUE)

  # 3. Loading stability: separate PCAs on the two periods
  Xr <- read_panel(lev, v)
  loadings <- function(rows, k) {
    s <- svd(prepare(Xr[rows, ], v), nu = 0, nv = k)
    s$v[, 1:k, drop = FALSE] %*% diag(s$d[1:k], nrow = k)
  }
  periods <- list(
    "reference: 2005-2012 vs 2013-2020" = list(year <= 2012, year >= 2013 & year <= 2020),
    "2005-2020 vs 2021-2025"            = list(year <= 2020, year >= 2021))
  stabil[[paste(lev, v)]] <- rbindlist(lapply(names(periods), function(p) rbindlist(lapply(1:5, function(k)
    data.table(panel = lev, version = versions[[v]], comparison = p, k = k,
               generalised_corr = gen_corr(loadings(periods[[p]][[1]], k), loadings(periods[[p]][[2]], k)))))))


  # 4. Regime change: rolling windows of 60 and 120 months ending in month t
  regime[[paste(lev, v)]] <- rbindlist(lapply(c(60, 120), function(w) rbindlist(lapply(w:TT, function(t) {
    e <- svd(prepare(Xr[(t - w + 1):t, ], v), nu = 0, nv = 0)$d^2
    data.table(panel = lev, version = versions[[v]], window_years = w / 12,
               window_end = cal$time[t], ratio_ev1_ev2 = e[1] / e[2],
               share_ev1 = e[1] / sum(e))
  }))))
}

strength   <- rbindlist(strength);  resid_corr <- rbindlist(resid_corr)
regime     <- rbindlist(regime);    eigvals    <- rbindlist(eigvals)
stabil     <- rbindlist(stabil)[, share_of_k := generalised_corr / k]

# Summary of the regime change: mean ratio before and after January 2021
regime_summary <- regime[, .(mean_to_2020   = mean(ratio_ev1_ev2[window_end < as.Date("2021-01-01")]),
                             mean_from_2021 = mean(ratio_ev1_ev2[window_end >= as.Date("2021-01-01")]),
                             maximum = max(ratio_ev1_ev2),
                             month_of_maximum = window_end[which.max(ratio_ev1_ev2)],
                             value_dec_2025 = ratio_ev1_ev2[.N]),
                         by = .(panel, version, window_years)]

# --- Figures --------------------------------------------------------------
png(file.path(fig_dir, "scree_two_versions.png"), width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (lev in levels_) {
  a <- eigvals[panel == lev]
  plot(1:10, 100 * a[version == "standardised", variance_share], type = "b", pch = 16,
       col = "#1f5fa8", ylim = c(0, 100 * max(a$variance_share)), xlab = "component",
       ylab = "variance explained (%)", main = if (lev == "groups") "Groups" else "Divisions")
  lines(1:10, 100 * a[version == "not standardised", variance_share], type = "b", pch = 17, col = "#c0392b")
  legend("topright", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"),
         pch = c(16, 17), lty = 1, bty = "n")
}
dev.off()

png(file.path(fig_dir, "regime_eigenvalue_ratio.png"), width = 1600, height = 1100, res = 160)
par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
for (lev in levels_) for (v in versions) {
  r <- regime[panel == lev & version == v]
  plot(r[window_years == 5, window_end], r[window_years == 5, ratio_ev1_ev2], type = "l",
       col = "#1f5fa8", lwd = 1.5, ylim = range(r$ratio_ev1_ev2), xlab = "end of window",
       ylab = "eigenvalue 1 / eigenvalue 2",
       main = paste(if (lev == "groups") "Groups" else "Divisions", "-",
                    if (v == "standardised") "standardised" else "non-standardised"))
  lines(r[window_years == 10, window_end], r[window_years == 10, ratio_ev1_ev2],
        col = "#c0392b", lwd = 1.5)
  abline(v = as.Date("2021-01-01"), lty = 2, col = "grey40")
  legend("topleft", c("5-year window", "10-year window"), col = c("#1f5fa8", "#c0392b"),
         lwd = 1.5, bty = "n")
}
dev.off()

# --- Saving and printing ----------------------------------------------
fwrite(eigvals,    file.path(out_dir, "1_eigenvalues.csv"))
fwrite(strength,   file.path(out_dir, "1_factor_strength.csv"))
fwrite(resid_corr, file.path(out_dir, "2_residual_correlation.csv"))
fwrite(stabil,     file.path(out_dir, "3_loading_stability.csv"))
fwrite(regime,     file.path(out_dir, "4_regime_rolling_windows.csv"))
fwrite(regime_summary, file.path(out_dir, "4_regime_summary.csv"))

options(width = 200)
cat("\n1. Factor strength\n");           print(strength, digits = 3)
cat("\n2. Residual correlation\n");      print(resid_corr, digits = 3)
cat("\n3. Loading stability\n");         print(stabil, digits = 3)
cat("\n4. Regime change (summary)\n");   print(regime_summary, digits = 3)
