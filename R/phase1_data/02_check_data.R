# =====================================================================
# 02_check_data.R
# Checks that the data downloaded with 01_download_hicp.R are suitable
# for the analysis in the design document (samples, donor pool, CV,
# placebo, weights, factor structure, noise of the Croatian series).
# Does not modify the data.
#
# The "Noise of the Croatian series" part (design document v2.12, Sec. 6)
# uses the files in data/processed/: run R/phase1_data/03_transform_data.R first.
#
# Output: output/phase1_data/data_checks.csv (one check per row, OK/NO)
#         output/phase1_data/croatian_series_noise.csv (explained variance and pre-period R2)
#         output/phase1_data/number_of_factors.csv (IC_p2 and eigenvalue ratio, full sample and pre)
#         output/phase1_data/seasonality_hr_break.csv (F test on the two blocks)
#         output/phase1_data/figures/seasonal_means_hr.png, scree_controls.png
# Run from the repository root.
# =====================================================================

library(data.table)
source("R/config.R")

h <- readRDS(file.path(path_raw, "hicp_minr_I25.rds"))
w <- readRDS(file.path(path_raw, "hicp_iw.rds"))

# Only the all-items index and the COICOP items; level = number of digits
h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]+$", coicop18)]
h[, level := fifelse(coicop18 == "TOTAL", 1L, nchar(coicop18) - 2L)]  # 2 divisions, 3 groups, 4 classes
h[, time := as.Date(paste0(time, "-01"))]

months <- seq(sample_start, sample_end, by = "month")
T0     <- length(seq(sample_start, last_pre, by = "month"))
T1     <- length(months) - T0

window   <- h[time >= sample_start & time <= sample_end]
complete <- window[, .(n_ok = sum(!is.na(values) & values > 0)), by = .(geo, coicop18, level)
                   ][n_ok == length(months)]

groups_hr    <- complete[geo == treated_country & level == 3, coicop18]
groups_donor <- complete[geo %in% donor_countries & level == 3]
N_groups     <- nrow(groups_donor)

results <- list()
check <- function(name, value, ok) {
  results[[length(results) + 1]] <<- data.table(check = name, value = as.character(value),
                                                outcome = ifelse(ok, "OK", "NO"))
}

# --- Samples -----------------------------------------------------------
check("T0 (pre months: 2005-01 - 2022-12)", T0, T0 == 216)
check("T1 (post months: 2023-01 - 2025-12)", T1, T1 == 36)
check("Croatian all-items HICP complete", treated_country %in% complete[coicop18 == "TOTAL", geo],
      treated_country %in% complete[coicop18 == "TOTAL", geo])
check("Start of the Croatian series (groups)",
      format(h[geo == treated_country & level == 3 & !is.na(values), min(time)]),
      h[geo == treated_country & level == 3 & !is.na(values), min(time)] <= sample_start)

# --- High dimension ----------------------------------------------------
check("n0: complete Croatian groups", length(groups_hr), length(groups_hr) >= 40)
check("N: complete control groups (EU25)", N_groups, N_groups > T0)
check("N/T0 at the group level", round(N_groups / T0, 1), N_groups / T0 > 1)
check("N / initial CV window (120 months)", round(N_groups / cv_initial_window, 1),
      N_groups > cv_initial_window)
N_classes <- complete[geo %in% donor_countries & level == 4, .N]
check("N: complete control classes (robustness)", N_classes, N_classes > T0)

# --- Donor pool --------------------------------------------------------
by_country <- groups_donor[, .N, by = geo]
check("Donor-pool countries with complete groups", nrow(by_country),
      nrow(by_country) == length(donor_countries))
check("Minimum complete groups per donor country", min(by_country$N), min(by_country$N) >= 30)
check("Bulgaria and Croatia excluded from the controls",
      !any(c("BG", "HR") %in% donor_countries), !any(c("BG", "HR") %in% donor_countries))
extra_ok <- complete[geo %in% donor_countries_extra & level == 3, .N, by = geo]
check("Complete groups NO / IS / CH (robustness)",
      paste(donor_countries_extra, "=", sapply(donor_countries_extra, function(g)
        sum(extra_ok[geo == g, N])), collapse = ", "), TRUE)

# Low-dimensional benchmark: the same item in the other countries
same_item <- groups_donor[coicop18 %in% groups_hr, .N, by = coicop18]
check("Benchmark: min countries for the same Croatian item",
      paste0(min(same_item$N), " (", same_item[which.min(N), coicop18], ")"),
      min(same_item$N) >= 10)
check("Benchmark: max countries (p of design A)", max(same_item$N), max(same_item$N) < T0)

# --- Items for heterogeneity --------------------------------------------
key_items <- c(CP111 = "restaurants and cafes", CP045 = "energy", CP011 = "food",
               CP131 = "personal care (hairdressers)")
for (v in names(key_items))
  check(paste0("Complete Croatian item: ", v, " (", key_items[v], ")"),
        v %in% groups_hr, v %in% groups_hr)

# --- Cross-validation and placebo ---------------------------------------
origins <- T0 - cv_initial_window - cv_horizon + 1
check("Rolling CV origins", origins, origins == 61)
for (d in as.list(placebo_dates)) {
  # fake pre: from sample_start to the month before d; fake post: cv_horizon months from d,
  # all before the true treatment (pre_registered_choices.md, section 9)
  pre <- length(seq(sample_start, d, by = "month")) - 1
  end <- seq(d, by = "month", length.out = cv_horizon)[cv_horizon]
  check(paste0("Placebo ", format(d, "%Y-%m"), ": pre / post months (", cv_horizon,
               " months, ending ", format(end, "%Y-%m"), ")"),
        paste(pre, "/", cv_horizon), pre >= cv_initial_window && end <= last_pre)
}

# --- Weights -----------------------------------------------------------
w_hr <- w[geo == treated_country & coicop18 %in% groups_hr & time %in% c("2023", "2024", "2025")]
check("Croatian weights 2023-25 for all groups used",
      paste(uniqueN(w_hr[values > 0, coicop18]), "of", length(groups_hr)),
      uniqueN(w_hr[values > 0, coicop18]) == length(groups_hr))
share <- w[geo == treated_country & coicop18 %in% groups_hr & time == "2023", sum(values)] / 10
check("Share of Croatian spending covered by the groups used (2023, %)", round(share, 1), share > 95)

# --- Factor structure (pre-treatment, controls) --------------------------
pan <- window[geo %in% donor_countries & level == 3 & time <= last_pre]
pan <- pan[paste(geo, coicop18) %in% groups_donor[, paste(geo, coicop18)]]
setorder(pan, geo, coicop18, time)
pan[, dl := c(NA, diff(log(values))) * 100, by = .(geo, coicop18)]
pan <- pan[time > sample_start]                                    # loses the first month
pan[, dl := dl - mean(dl), by = .(geo, coicop18, mon = month(time))]  # seasonal means (pre only)
pan[, dl := (dl - mean(dl)) / sd(dl), by = .(geo, coicop18)]
X <- as.matrix(dcast(pan, time ~ geo + coicop18, value.var = "dl")[, -1])
ev <- eigen(crossprod(t(X)) / (nrow(X) * ncol(X)), symmetric = TRUE, only.values = TRUE)$values
factor_share <- cumsum(ev) / sum(ev)

# IC_p2 criterion of Bai and Ng (2002)
Tn <- nrow(X); Nn <- ncol(X)
ic <- sapply(1:bai_ng_kmax, function(k)
  log(sum(ev[-(1:k)])) + k * (Nn + Tn) / (Nn * Tn) * log(min(Nn, Tn)))
check("Panel for the PCA (T0-1 months x N series)", paste(Tn, "x", Nn), Nn > Tn)
check("Variance explained by 1 / 3 / 5 / 10 factors (%)",
      paste(round(100 * factor_share[c(1, 3, 5, 10)], 1), collapse = " / "), TRUE)
check("Number of factors, Bai-Ng IC_p2 (kmax = 15)", which.min(ic), which.min(ic) < bai_ng_kmax)

# --- Noise of the Croatian series (design document, Sec. 6) -------------
# How much the control factors explain Croatian TOTAL and CP111 before the euro.
# Pre only (Jan 2005 - Dec 2022). Controls: seasonal means and standardisation
# recomputed on the pre period only from the raw files. Croatian series:
# two-block deseasonalised (means already computed on the pre period only).
# Panels and k as in the methods: divisions k = 2 (Bai and Wang, Bai and Ng),
# groups k = 14 (PCR/FarmTreat), groups k = 3 (Bai and Ng IC_p2, comparison
# with Table 14 of the design document).
pp <- file.path(path_processed)
if (!file.exists(file.path(pp, "croatia", "hr_deseas_2blocks.rds")))
  stop("The files in data/processed/ are missing: run R/phase1_data/03_transform_data.R first")
hr  <- readRDS(file.path(pp, "croatia", "hr_deseas_2blocks.rds"))
cal <- readRDS(file.path(pp, "support", "calendar.rds"))
pre <- !cal$post
stopifnot(identical(hr$time, cal$time), sum(pre) == T0)

# Pre-period controls: monthly means removed, then (if std) divided by the sd
prepare <- function(lev, std) {
  X <- as.matrix(readRDS(file.path(pp, paste0("controls_", lev),
                                   paste0("controls_", lev, "_raw_inflation.rds")))[pre, -1])
  m <- cal$month[pre]
  for (k in 1:12) X[m == k, ] <- sweep(X[m == k, , drop = FALSE], 2, colMeans(X[m == k, , drop = FALSE]))
  if (std) X <- sweep(X, 2, apply(X, 2, sd), "/")
  X
}

setup <- data.table(panel = c("divisions", "groups", "groups"), k = c(2, 14, 3),
                    use = c("Bai and Wang, Bai and Ng", "PCR, FarmTreat", "comparison Tab. 14 (Bai-Ng IC_p2)"))
noise <- list()
for (std in c(TRUE, FALSE)) for (lev in unique(setup$panel)) {
  X  <- prepare(lev, std)
  pc <- prcomp(X, center = FALSE, scale. = FALSE)
  share <- cumsum(pc$sdev^2) / sum(pc$sdev^2)
  for (i in which(setup$panel == lev)) {
    k <- setup$k[i]
    F <- pc$x[, 1:k, drop = FALSE]
    reg <- function(s, impulse = TRUE) {
      y <- hr[[s]][pre]
      Z <- if (s == "HR_CP111" && impulse) cbind(F, vat2017 = cal$impulse_CP111_2017[pre]) else F
      summary(lm(y ~ Z))
    }
    r2 <- c(HR_TOTAL = reg("HR_TOTAL")$r.squared, HR_CP111 = reg("HR_CP111")$r.squared)
    r2a <- c(HR_TOTAL = reg("HR_TOTAL")$adj.r.squared, HR_CP111 = reg("HR_CP111")$adj.r.squared)
    r2_noimp <- reg("HR_CP111", impulse = FALSE)$r.squared
    noise[[length(noise) + 1]] <- data.table(
      version = if (std) "standardised" else "not standardised", panel = lev,
      N = ncol(X), k = k, use = setup$use[i],
      var_1 = share[1], var_3 = share[3], var_5 = share[5], var_k = share[k],
      R2_TOTAL = r2[["HR_TOTAL"]], R2_CP111 = r2[["HR_CP111"]],
      R2adj_TOTAL = r2a[["HR_TOTAL"]], R2adj_CP111 = r2a[["HR_CP111"]],
      R2_CP111_without_impulse = r2_noimp)
  }
}
noise <- rbindlist(noise)
num <- c("var_1", "var_3", "var_5", "var_k", "R2_TOTAL", "R2_CP111", "R2adj_TOTAL", "R2adj_CP111",
         "R2_CP111_without_impulse")
noise[, (num) := lapply(.SD, round, 3), .SDcols = num]
print(noise)

pr <- noise[version == "standardised"]
for (i in seq_len(nrow(pr)))
  check(sprintf("Noise (std, %s k=%d): explained variance %% / pre R2 TOTAL / pre R2 CP111",
                pr$panel[i], pr$k[i]),
        sprintf("%.1f / %.2f / %.2f", 100 * pr$var_k[i], pr$R2_TOTAL[i], pr$R2_CP111[i]),
        pr$R2_TOTAL[i] > 0.1 && pr$R2_CP111[i] > 0.1)

# Number of factors: IC_p2 of Bai and Ng (2002) and eigenvalue ratio of
# Ahn and Horenstein (2013), kmax = 15, by panel and version, on two samples:
# "full" 2005-2025 (the Bai and Wang PCA uses all months: this is the criterion
# that fixes k) and "pre" 2005-2022 (diagnostic). The controls are not treated,
# so using the post period for the factors is legitimate.
full_panel <- function(lev, std)
  as.matrix(readRDS(file.path(pp, paste0("controls_", lev),
                              paste0("controls_", lev, "_deseas_", if (std) "std" else "nostd", ".rds")))[, -1])
nfact <- list()
for (smp in c("full", "pre")) for (std in c(TRUE, FALSE)) for (lev in c("divisions", "groups")) {
  X  <- if (smp == "pre") prepare(lev, std) else full_panel(lev, std)
  Tn <- nrow(X); Nn <- ncol(X)
  ev <- eigen(tcrossprod(X) / (Nn * Tn), symmetric = TRUE, only.values = TRUE)$values
  V  <- sapply(0:bai_ng_kmax, function(k) sum(ev[-seq_len(k)]))
  icp2 <- sapply(1:bai_ng_kmax, function(k) log(V[k + 1]) + k * (Nn + Tn) / (Nn * Tn) * log(min(Nn, Tn)))
  er <- ev[1:bai_ng_kmax] / ev[2:(bai_ng_kmax + 1)]
  nfact[[length(nfact) + 1]] <- data.table(sample = smp,
    version = if (std) "standardised" else "not standardised", panel = lev, T = Tn, N = Nn,
    k_ICp2 = which.min(icp2), k_ER = which.max(er),
    ev_share_1_5 = paste(round(100 * ev[1:5] / sum(ev), 1), collapse = " / "),
    ER_1_4 = paste(round(er[1:4], 2), collapse = " / "))
}
nfact <- rbindlist(nfact)
print(nfact)

# Scree plot on the estimation sample (2005-2025), standardised controls
dir.create(file.path(path_output, "phase1_data", "figures"), showWarnings = FALSE, recursive = TRUE)
png(file.path(path_output, "phase1_data", "figures", "scree_controls.png"),
    width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (lev in c("divisions", "groups")) {
  X  <- full_panel(lev, TRUE)
  ev <- eigen(tcrossprod(X), symmetric = TRUE, only.values = TRUE)$values
  q  <- 100 * ev[1:15] / sum(ev)
  k_ic <- nfact[sample == "full" & version == "standardised" & panel == lev, k_ICp2]
  plot(1:15, q, type = "l", col = "grey60", xlab = "component", ylab = "variance explained (%)",
       main = sprintf("%s (N = %d), IC_p2: k = %d", if (lev == "groups") "Groups" else "Divisions",
                      ncol(X), k_ic))
  points(1:15, q, pch = 16, col = ifelse(1:15 <= k_ic, "#c0392b", "#1f5fa8"))
}
dev.off()

# Croatian seasonality: one set of means against two blocks (2005-2012, 2013-2022)
# F test on the pre period only, raw series; for CP111 with the January 2017 impulse.
# Two versions: (a) unconditional; (b) conditional on 3 European factors
# (standardised groups, PCA on the full sample): change in Croatian seasonality
# not explained by common European movements.
# F is also reported for each break year 2008-2018 (the 2013 date was searched
# for in the data: the correct critical value is higher than the standard one).
seas <- list()
hrg <- readRDS(file.path(pp, "croatia", "hr_raw_inflation.rds"))
mf <- factor(cal$month[pre]); imp <- cal$impulse_CP111_2017[pre]; yr <- cal$year[pre]
F3 <- prcomp(full_panel("groups", TRUE))$x[pre, 1:3]
for (cond in c("no", "3 factors")) for (s in c("HR_TOTAL", "HR_CP111")) {
  y <- hrg[[s]][pre]
  W <- cbind(if (s == "HR_CP111") imp, if (cond != "no") F3)   # regressors common to both models
  model <- function(b) if (is.null(W)) lm(y ~ mf:b) else lm(y ~ mf:b + W)
  r <- if (is.null(W)) lm(y ~ mf) else lm(y ~ mf + W)          # a single set of means
  F_year <- sapply(2008:2018, function(a) anova(r, model(factor(yr >= a)))$F[2])
  u <- model(factor(yr >= 2013))
  seas[[paste(cond, s)]] <- data.table(conditional_on_factors = cond, series = s, F_2013 = anova(r, u)$F[2], p_2013 = anova(r, u)$`Pr(>F)`[2],
                          year_F_max = (2008:2018)[which.max(F_year)], F_max = max(F_year),
                          F_by_year = paste(paste0(2008:2018, ":", round(F_year, 2)), collapse = " "),
                          acf12_one_set = acf(resid(r), plot = FALSE)$acf[13],
                          acf12_two_blocks = acf(resid(u), plot = FALSE)$acf[13])
}
seas <- rbindlist(seas)
print(seas)

# Plot of the Croatian seasonal means in the two blocks
means <- readRDS(file.path(pp, "croatia", "hr_seasonal_means_2blocks.rds"))
dir.create(file.path(path_output, "phase1_data", "figures"), showWarnings = FALSE, recursive = TRUE)
png(file.path(path_output, "phase1_data", "figures", "seasonal_means_hr.png"),
    width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (s in c("HR_TOTAL", "HR_CP111")) {
  m1 <- means[series == s & block == 1, mean]; m2 <- means[series == s & block == 2, mean]
  plot(1:12, m1, type = "b", pch = 16, col = "#1f5fa8", ylim = range(c(m1, m2, 0)),
       xaxt = "n", xlab = "", ylab = "average monthly change (pp)", main = s)
  axis(1, 1:12, month.abb, las = 2); abline(h = 0, col = "grey60")
  lines(1:12, m2, type = "b", pch = 17, col = "#c0392b")
  legend("topright", c("2005-2012", "2013-2022"), col = c("#1f5fa8", "#c0392b"),
         pch = c(16, 17), lty = 1, bty = "n")
}
dev.off()

res <- rbindlist(results)
print(res, nrows = Inf)
out_dir <- file.path(path_output, "phase1_data")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
fwrite(res, file.path(out_dir, "data_checks.csv"))
fwrite(noise, file.path(out_dir, "croatian_series_noise.csv"))
fwrite(nfact, file.path(out_dir, "number_of_factors.csv"))
fwrite(seas, file.path(out_dir, "seasonality_hr_break.csv"))
if (any(res$outcome == "NO")) message("WARNING: some checks did not pass")
