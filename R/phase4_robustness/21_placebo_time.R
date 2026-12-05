# =====================================================================
# 21_placebo_time.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 4, step 4.1: placebo in time (rule in docs/pre_registered_choices.md, section 9,
# written before this script). TOTAL, std version.
#
#   Fictitious date January 2017: pre Jan 2005 - Dec 2016 (144 months), fictitious post
#   Jan 2017 - Dec 2019 (36 months). No data after December 2019. Data treated
#   as at the December 2016 origin of the CV (origin 25): Croatia with two blocks,
#   with means up to Dec 2016 also applied to the fictitious post; controls with 12 means
#   and standardisation over Jan 2005 - Dec 2019, PCA over the same months.
#
#   - FarmTreat (k = 14, groups): impact (t and p with the CV errors),
#     cumulative at 12 and 36 months and average effect with the 109 blocks of 36 pre months.
#   - Bai and Wang (k = 2, divisions): impact (observed - pre counterfactual,
#     as in 14_bai_wang.R) and average effect with HAC CI.
#   - OLS benchmark: impact, from the CV (its forecasts at origin 25 are already
#     this placebo).
#   - Bai and Ng: rho2 = 0.683 < 0.71 at origin 25 -> descriptive only, from the CV.
#   CV errors at h = 1 without the December 2016 origin (n = 60).
#
# The functions are not rewritten: farmtreat() from 18_farmtreat.R; pca_bw(),
# bai_wang() and the HAC functions from 14_bai_wang.R (only their definitions
# are evaluated, without running the scripts).
#
# Checks (if one fails the script stops):
#   A. the 36 forecasts of FarmTreat and of Bai and Wang (pre counterfactual)
#      match those of the CV at the December 2016 origin;
#   B. the "actual" Croatia of the fictitious post matches the "actual" of the CV;
#   C. no data after December 2019 enters the estimates (truncated matrices);
#   D. 109 blocks, 60 CV errors per method, rho2 read from the diagnostics.
#
# Input:  data/processed/controls_{groups,divisions}/*_raw_inflation.rds
#         data/processed/croatia/hr_raw_inflation.rds
#         output/phase2_cv/{cv_forecasts.rds, cv_errors.csv, bai_ng_diagnostics.csv}
#         output/phase3_estimation/{farmtreat_summary,bai_wang_summary,headline_numbers_summary}.csv (actual estimates, for comparison)
# Output: output/phase4_robustness/placebo_time_summary.csv
#         output/phase4_robustness/placebo_time_monthly.csv
#         output/phase4_robustness/figures/placebo_time.png
#         output/phase4_robustness/checks_21_placebo_time.txt
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "phase4_robustness")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- Functions of scripts 14 and 18 (definitions only) ---------------------------
definitions <- function(file, names_) {
  env <- new.env()
  for (x in parse(file, keep.source = FALSE)) {
    if (is.call(x) && identical(x[[1]], as.name("<-")) && is.name(x[[2]]) &&
        as.character(x[[2]]) %in% names_) eval(x, envir = env)
  }
  stopifnot(all(names_ %in% ls(env)))
  env
}
f14 <- definitions("R/phase3_estimation/14_bai_wang.R",
                   c("z95", "lag_nw", "hac_vcov", "lrv_nw", "pca_bw", "ols", "regime",
                     "counterfactual", "factor_var", "bai_wang"))
f18 <- definitions("R/phase3_estimation/18_farmtreat.R", c("farmtreat", "blocks", "q"))
T1 <- 36L
assign("T1", T1, envir = f18)                       # blocks() uses T1, as in script 18
k_ft <- 14L
k_bw <- k_bai_wang

# --- Data, truncated at December 2019 ---------------------------------------------------------
raw_g <- read_proc("controls_groups", "controls_groups_raw_inflation.rds")
raw_d <- read_proc("controls_divisions", "controls_divisions_raw_inflation.rds")
hr_r  <- read_proc("croatia", "hr_raw_inflation.rds")
dates <- as.Date(raw_g$time)
stopifnot(identical(as.Date(raw_d$time), dates), identical(as.Date(hr_r$time), dates))

stopifnot(length(placebo_dates) == 1)               # fictitious date in R/config.R (January 2017)
o <- which(dates == placebo_dates) - 1              # last month of the fictitious pre (December 2016)
fake_origin <- dates[o]
e <- o + T1                                         # December 2019
pre  <- 1:o
post <- (o + 1):e
stopifnot(o == 144, dates[e] == as.Date("2019-12-01"), dates[post[1]] == as.Date("2017-01-01"))
month <- as.integer(format(dates[1:e], "%m"))
year  <- as.integer(format(dates[1:e], "%Y"))

# Controls: 12 means over months 1..e, then standardisation over the same months
deseas_ctrl <- function(X) {
  X <- X[1:e, , drop = FALSE]
  for (mm in 1:12) {
    sel <- month == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  scale(X)
}
Z_g <- deseas_ctrl(as.matrix(raw_g[, -1]))
Z_d <- deseas_ctrl(as.matrix(raw_d[, -1]))
# Croatia: two blocks (up to 2012, from 2013), means over the fictitious pre months
y_raw <- hr_r$HR_TOTAL[1:e]
block <- ifelse(year <= 2012, 1L, 2L)
y <- y_raw
for (b in 1:2) for (m in 1:12) {
  sel <- block == b & month == m
  y[sel] <- y_raw[sel] - mean(y_raw[sel & seq_len(e) <= o])
}

fc_cv <- as.data.table(readRDS(file.path(path_output, "phase2_cv", "cv_forecasts.rds")))[
  series == "TOTAL" & version == "std" & origin_date == fake_origin]
errors <- fread(file.path(path_output, "phase2_cv", "cv_errors.csv"))[
  series == "TOTAL" & version == "std" & h == 1 & used == TRUE]
diag_bn <- fread(file.path(path_output, "phase2_cv", "bai_ng_diagnostics.csv"))[
  series == "TOTAL" & version == "std" & as.Date(origin_date) == fake_origin]
fc_of <- function(m, kk = NULL) {
  d <- fc_cv[method == m]
  if (!is.null(kk)) d <- d[k == kk]
  d[order(h)]
}

sink(file.path(out_dir, "checks_21_placebo_time.txt"), split = TRUE)
halt <- function(msg) { sink(); stop(msg, call. = FALSE) }
cat("=== Checks of 21_placebo_time.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- Estimates --------------------------------------------------------------------------------
ft <- f18$farmtreat(Z_g, y, pre, k_ft, TRUE)
bw <- f14$bai_wang(f14$pca_bw(Z_d, k_bw), y, pre, post)

# A-C. Checks against the CV
cv_ft <- fc_of("FarmTreat", k_ft); cv_bw <- fc_of("BaiWang_pre"); cv_ols <- fc_of("OLS_benchmark")
cv_bn <- fc_of("BaiNg_reest")
stopifnot(nrow(cv_ft) == T1, nrow(cv_bw) == T1, nrow(cv_ols) == T1, nrow(cv_bn) == T1,
          identical(as.Date(cv_ft$month), dates[post]))
cA <- data.table(check = c("A. FarmTreat = CV", "A. Bai and Wang (pre counterfactual) = CV",
                           "B. actual Croatia = actual of the CV", "C. rows used (up to Dec 2019)"),
                 value = c(max(abs(ft$cf[post] - cv_ft$forecast)),
                           max(abs(bw$monthly$counterfactual_pre - cv_bw$forecast)),
                           max(abs(y[post] - cv_ft$actual)), nrow(Z_g)))
print(cA, row.names = FALSE, digits = 3)
okA <- cA$value[1] < 1e-8 && cA$value[2] < 1e-8
okB <- cA$value[3] < 1e-6
okC <- nrow(Z_g) == e && nrow(Z_d) == e && length(y) == e
cat("   A:", okA, "| B:", okB, "| C:", okC, "\n\n")
if (!(okA && okB && okC)) halt("The placebo does not match the CV at the December 2016 origin: no estimates.")

# --- FarmTreat: path, cumulative and blocks ----------------------------------------------------
eff <- y[post] - ft$cf[post]
cum <- cumsum(eff)
B   <- f18$blocks(y[pre] - ft$cf[pre])
Bc  <- t(apply(B, 1, cumsum))
okD1 <- all(dim(B) == c(109, 36))
p_bl <- (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1)
monthly <- data.table(series = "TOTAL", version = "std", method = "FarmTreat", month = dates[post], h = seq_len(T1),
                      observed = y[post], counterfactual = ft$cf[post], effect = eff,
                      band_low = eff - f18$q(B, 0.975), band_high = eff - f18$q(B, 0.025),
                      cumulative = cum, cum_band_low = cum - f18$q(Bc, 0.975),
                      cum_band_high = cum - f18$q(Bc, 0.025), cum_p_blocks = p_bl)

# --- Impact: CV errors at h = 1 without the December 2016 origin --------------------------
err_without <- function(m, kk = NULL) {
  d <- errors[method == m & as.Date(origin_date) != fake_origin]
  if (!is.null(kk)) d <- d[k == kk]
  d$err_level
}
impact_test <- function(method, effect, err) {
  rmse <- sqrt(mean(err^2))
  data.table(method = method, quantity = "impact_jan2017", estimate = effect, cv_rmse_h1 = rmse,
             threshold = f14$z95 * rmse, t = effect / rmse, n_cv_errors = length(err),
             p_value = (1 + sum(abs(err) >= abs(effect))) / (length(err) + 1), p_method = "empirical on the CV")
}
e_ft <- err_without("FarmTreat", k_ft); e_bw <- err_without("BaiWang_pre"); e_ols <- err_without("OLS_benchmark")
okD2 <- length(e_ft) == 60 && length(e_bw) == 60 && length(e_ols) == 60
imp <- rbind(impact_test("FarmTreat", eff[1], e_ft),
             impact_test("BaiWang_pre", y[post[1]] - bw$monthly$counterfactual_pre[1], e_bw),
             impact_test("OLS_benchmark", cv_ols$actual[1] - cv_ols$forecast[1], e_ols))

# --- Summary -------------------------------------------------------------------------------------
se_bw <- sqrt(bw$avg$v_reg + bw$avg$v_f)
rho2 <- diag_bn$cc2
okD3 <- length(rho2) == 1 && abs(rho2 - 0.683) < 0.001
bn_avg <- mean(cv_bn$actual - cv_bn$forecast)
summary_tab <- rbind(
  imp,
  data.table(method = "FarmTreat", quantity = c("cumulative_dec2017", "cumulative_dec2019"),
             estimate = cum[c(12, 36)], band_low = monthly$cum_band_low[c(12, 36)],
             band_high = monthly$cum_band_high[c(12, 36)], p_value = p_bl[c(12, 36)],
             n_cv_errors = NA_integer_, p_method = "109 blocks of the fictitious pre"),
  data.table(method = "FarmTreat", quantity = "avg_effect_36_months", estimate = cum[36] / T1,
             band_low = monthly$cum_band_low[36] / T1, band_high = monthly$cum_band_high[36] / T1,
             p_value = p_bl[36], p_method = "109 blocks of the fictitious pre (cumulative / 36)"),
  data.table(method = "BaiWang_pre", quantity = "avg_effect_36_months", estimate = bw$avg$estimate,
             band_low = bw$avg$estimate - f14$z95 * se_bw, band_high = bw$avg$estimate + f14$z95 * se_bw,
             p_value = 2 * pnorm(-abs(bw$avg$estimate / se_bw)), p_method = "HAC (as 14_bai_wang.R)"),
  data.table(method = "BaiNg_reest", quantity = c("impact_jan2017", "avg_effect_36_months"),
             estimate = c(cv_bn$actual[1] - cv_bn$forecast[1], bn_avg),
             p_method = paste0("descriptive: rho2 = ", round(rho2, 3), " < 0.71 (from the CV)")),
  fill = TRUE)

# Reading of section 9: "no effect found", quantity by quantity
summary_tab[, no_effect := NA_character_]
summary_tab[quantity == "impact_jan2017" & !grepl("descriptive", p_method),
            no_effect := fifelse(abs(t) < f14$z95 & p_value >= 0.05, "yes", "no")]
summary_tab[grepl("cumulative", quantity) | (quantity == "avg_effect_36_months" & !grepl("descriptive", p_method)),
            no_effect := fifelse(grepl("blocks", p_method),
                                 fifelse(p_value >= 0.05, "yes", "no"),
                                 fifelse(band_low <= 0 & band_high >= 0, "yes", "no"))]

# Actual Phase 3 estimates alongside (same quantity, post Jan 2023 - Dec 2025)
actual3 <- fread(file.path(path_output, "phase3_estimation", "headline_numbers_summary.csv"))[series == "TOTAL"]
ft_s <- fread(file.path(path_output, "phase3_estimation", "farmtreat_summary.csv"))[series == "TOTAL" & version == "std"]
actual_est <- function(m, q) {
  q3 <- c(impact_jan2017 = "impact_jan2023", cumulative_dec2017 = "cumulative_dec2023",
          cumulative_dec2019 = "cumulative_dec2025", avg_effect_36_months = "avg_effect_36_months")[[q]]
  v <- actual3[method == m & outcome == q3, effect]
  if (!length(v) && m == "FarmTreat") v <- ft_s[quantity == q3, estimate]
  if (length(v)) v[1] else NA_real_
}
summary_tab[, actual_estimate_phase3 := mapply(actual_est, method, quantity)]
setcolorder(summary_tab, c("method", "quantity", "estimate", "actual_estimate_phase3", "cv_rmse_h1", "threshold", "t",
                           "n_cv_errors", "p_value", "band_low", "band_high", "p_method", "no_effect"))

cat("D. Blocks 109 x 36:", okD1, "| 60 CV errors per method:", okD2,
    "| Bai and Ng rho2 at origin 25 =", round(rho2, 3), "(", okD3, ")\n\n")
if (!(okD1 && okD2 && okD3)) halt("Check D failed.")
cat("FarmTreat lasso on the fictitious pre:", length(ft$theta), "series selected",
    if (length(ft$theta)) paste0("(", paste(names(ft$theta), collapse = ", "), ")") else "", "\n\n")
cat("Placebo, January 2017 (36 months), TOTAL std\n")
print(summary_tab[, .(method, quantity, estimate, actual_estimate_phase3, t, p_value, band_low, band_high, no_effect)],
      row.names = FALSE, digits = 3)
sink()

# --- Save --------------------------------------------------------------------------------------
round_dt <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}
fwrite(round_dt(copy(summary_tab)), file.path(out_dir, "placebo_time_summary.csv"))
fwrite(round_dt(copy(monthly)),     file.path(out_dir, "placebo_time_monthly.csv"))

# --- Figure: FarmTreat cumulative, placebo (2017-2019) and actual estimate (2023-2025) -----------------------
dir.create(file.path(out_dir, "figures"), showWarnings = FALSE)
true_ft <- fread(file.path(path_output, "phase3_estimation", "farmtreat_monthly.csv"))[series == "TOTAL" & version == "std"][order(h)]
blue <- "#2a78d6"; orange <- "#eb6834"; ink2 <- "#52514e"
png(file.path(out_dir, "figures", "placebo_time.png"), width = 1500, height = 820, res = 160)
par(mar = c(4.2, 4.5, 3, 1), col.axis = ink2, fg = ink2)
yl <- range(monthly$cum_band_low, monthly$cum_band_high, true_ft$cum_band_low, true_ft$cum_band_high)
plot(1:36, true_ft$cumulative, type = "n", ylim = yl, xlab = "months after (placebo) adoption",
     ylab = "percentage points", main = "FarmTreat, TOTAL: cumulated effect, true and placebo",
     adj = 0, font.main = 1, col.main = "#0b0b0b")
polygon(c(1:36, 36:1), c(true_ft$cum_band_low, rev(true_ft$cum_band_high)), col = "#2a78d633", border = NA)
polygon(c(1:36, 36:1), c(monthly$cum_band_low, rev(monthly$cum_band_high)), col = "#eb683433", border = NA)
abline(h = 0, col = ink2)
lines(1:36, true_ft$cumulative, col = blue, lwd = 2.4)
lines(1:36, monthly$cumulative, col = orange, lwd = 2.4, lty = 2)
legend("topleft", bty = "n", cex = 0.85, lwd = 2.4, lty = c(1, 2), col = c(blue, orange),
       legend = c("true: euro in January 2023 (95% band)", "placebo: January 2017 (95% band)"))
invisible(dev.off())
cat("\nWritten placebo_time_summary.csv, placebo_time_monthly.csv, checks_21_placebo_time.txt, figures/placebo_time.png in", out_dir, "\n")
