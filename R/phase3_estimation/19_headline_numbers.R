# =====================================================================
# 19_headline_numbers.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 3, step 3.5: the three headline numbers (design document, Sec. 9
# "Croatian outcomes" and "From the effect on inflation to the effect on the level";
# choices in docs/pre_registered_choices.md, sections 1, 2, 4, 5, 7 and 8). Std version,
# percentage points on the price level.
#
# TOTAL
#   A. impact in January 2023 (main test, section 5):
#      FarmTreat k = 14; t = effect / h = 1 RMSE of the CV;
#      empirical p = (1 + #{|e| >= |effect|}) / (n + 1), n = 61 errors;
#      robustness: OLS benchmark and Bai and Wang pre, each with its own errors;
#      comparison: Bai and Ng (re-estimated and tall-wide) only if rho2 >= 0.71, only
#      the effect, without a test (section 7.1: "impact as a comparison").
#   B. cumulative at December 2023 and C. at December 2025: FarmTreat, with band and
#      p-value from the blocks of 36 months of pre-period residuals (already computed by
#      18_farmtreat.R, section 8; not recomputed here).
#   D. average effect over the 36 months of Bai and Wang and Bai and Ng with their
#      interval, as already produced by 14_bai_wang.R and 15_bai_ng.R
#      (not used for the cumulative effect).
# CP111
#   impact in January 2023 (section 4), as for TOTAL with n = 60 errors (without
#   the window containing January 2017); robustness OLS and Bai and Wang.
#   Cumulative effect descriptive only, for the appendix: FarmTreat path (k = 14,
#   std). 18_farmtreat.R saves only the impact for CP111, so the path is
#   recomputed here with the same farmtreat() function and the same data as
#   script 18 (taken from its code, not rewritten), checking that the
#   month of January 2023 matches farmtreat_summary.csv. No band.
#
# No new estimate for TOTAL: everything is read from the outputs of 14, 15, 17, 18
# and from the CV errors of script 08. No other inference.
#
# Checks (if one fails the script stops):
#   1. CV errors at h = 1: 61 for TOTAL, 60 for CP111 (only the December 2016
#      origin excluded, with h = 1 in January 2017), for each method;
#   2. RMSE recomputed from the errors = cv_rmse.csv;
#   3. thresholds 1.96 x RMSE = design document (0.47 / 0.51 / 0.46; 0.65 / 0.72 / 0.66)
#      within 0.006 points (Bai and Wang on TOTAL: 0.455);
#   4. t and p of FarmTreat and Bai and Wang = those already saved by 18 and 14;
#   5. FarmTreat cumulative = sum of the monthly effects; December 2023 and
#      December 2025 = farmtreat_summary.csv;
#   6. rho2 (TOTAL std) read from rho_diagnostics.csv, for the Bai and Ng rule;
#   7. CP111: January 2023 of the recomputed path = impact of 18_farmtreat.R.
#
# Input:  output/phase2_cv/cv_errors.csv, output/phase2_cv/cv_rmse.csv
#         output/phase3_estimation/farmtreat_{monthly,summary}.csv  (18_farmtreat.R)
#         output/phase3_estimation/bai_wang_summary.csv             (14_bai_wang.R)
#         output/phase3_estimation/bai_ng_summary.csv               (15_bai_ng.R)
#         output/phase3_estimation/benchmark_ols_monthly.csv        (17_benchmark_ols.R)
#         output/phase3_estimation/rho_diagnostics.csv              (13_rho_diagnostics.R)
#         R/phase3_estimation/18_farmtreat.R (function and data, only for the CP111 path)
# Output: output/phase3_estimation/headline_numbers_summary.csv
#         output/phase3_estimation/headline_numbers_cumulative.csv
#         output/phase3_estimation/checks_19_headline_numbers.txt
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase3_estimation")
cv_dir  <- file.path(path_output, "phase2_cv")
read_out <- function(f) fread(file.path(out_dir, f))
z975 <- qnorm(0.975)                         # as in 14_bai_wang.R and 18_farmtreat.R
k_ft <- 14L                                  # FarmTreat std (pre_registered_choices.md, section 1)
jan23 <- as.Date("2023-01-01")

# --- Input --------------------------------------------------------------------------------------
errors  <- fread(file.path(cv_dir, "cv_errors.csv"))
cv_rmse <- fread(file.path(cv_dir, "cv_rmse.csv"))
ft_m <- read_out("farmtreat_monthly.csv")
ft_s <- read_out("farmtreat_summary.csv")
bw_s <- read_out("bai_wang_summary.csv")
bn_s <- read_out("bai_ng_summary.csv")
ols_m <- read_out("benchmark_ols_monthly.csv")
rho  <- read_out("rho_diagnostics.csv")
ft_m[, month := as.Date(month)]
ols_m[, month := as.Date(month)]

sink(file.path(out_dir, "checks_19_headline_numbers.txt"), split = TRUE)
halt <- function(msg) { sink(); stop(msg, call. = FALSE) }
cat("=== Checks of 19_headline_numbers.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- 1-3. CV errors at h = 1 and thresholds ------------------------------------------------------
test_methods <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre")
threshold_design <- data.table(
  series = rep(c("TOTAL", "CP111"), each = 3),
  method = rep(test_methods, 2),
  threshold_design = c(0.47, 0.51, 0.46, 0.65, 0.72, 0.66))

err_h1 <- errors[h == 1 & version == "std" & method %in% test_methods &
                   (method != "FarmTreat" | k == k_ft)]
excluded <- err_h1[used == FALSE]
err_h1 <- err_h1[used == TRUE]

cv <- err_h1[, .(n_cv_errors = .N, cv_rmse_h1 = sqrt(mean(err_level^2)),
                 max_abs_err = max(abs(err_level))), by = .(series, method)]
cv <- merge(cv, cv_rmse[h == 1 & version == "std" & method %in% test_methods &
                          (method != "FarmTreat" | k == k_ft), .(series, method, rmse_file = rmse)],
            by = c("series", "method"))
cv <- merge(cv, threshold_design, by = c("series", "method"))
cv[, threshold := z975 * cv_rmse_h1]

cat("1-3. CV errors at h = 1 (std), RMSE and thresholds\n")
print(cv[, .(series, method, n_cv_errors, cv_rmse_h1, rmse_file, threshold, threshold_design, max_abs_err)],
      row.names = FALSE, digits = 4)
cat("   excluded by the January 2017 filter:\n")
print(excluded[, .(series, method, origin_date, month_h)], row.names = FALSE)
ok1 <- nrow(cv) == 6 &&
  all(cv[series == "TOTAL", n_cv_errors] == 61) && all(cv[series == "CP111", n_cv_errors] == 60) &&
  nrow(excluded) == 3 && all(excluded$series == "CP111") &&
  all(as.Date(excluded$month_h) == as.Date("2017-01-01"))
ok2 <- all(abs(cv$cv_rmse_h1 - cv$rmse_file) < 1e-5)
ok3 <- all(abs(cv$threshold - cv$threshold_design) < 0.006)
cat("   1 (61 errors TOTAL, 60 CP111):", ok1, "| 2 (RMSE = cv_rmse.csv):", ok2,
    "| 3 (thresholds = design document):", ok3, "\n\n")
if (!(ok1 && ok2 && ok3)) halt("CV errors or thresholds different from expected: no summary.")

# --- 6. rho2 for the Bai and Ng rule ----------------------------------------------------------------
rho2 <- rho[role == "rule" & series == "TOTAL" & version == "std", rho2]
if (length(rho2) != 1) halt("rho2 of the rule not found in rho_diagnostics.csv.")
use_bn <- rho2 >= 0.71
cat("6. rho2 (TOTAL std, rule):", rho2, "->", if (use_bn) "Bai and Ng as a comparison" else
      "Bai and Ng not used (appendix)", "\n\n")

# --- A. Impact effects, January 2023 -----------------------------------------------------------------
eff_imp <- rbind(
  data.table(series = "TOTAL", method = "FarmTreat",
             effect = ft_m[series == "TOTAL" & version == "std" & h == 1, effect]),
  data.table(series = "CP111", method = "FarmTreat",
             effect = ft_s[series == "CP111" & version == "std" & quantity == "impact_jan2023", estimate]),
  ols_m[month == jan23, .(series, method = "OLS_benchmark", effect)],
  bw_s[version == "std" & quantity == "impact_jan2023", .(series, method = "BaiWang_pre", effect = estimate)])
if (nrow(eff_imp) != 6 || anyNA(eff_imp$effect)) halt("Impact effects missing.")

imp <- merge(eff_imp, cv, by = c("series", "method"))
imp[, t := effect / cv_rmse_h1]
imp[, p_value := mapply(function(s, m, d) {
  e <- err_h1[series == s & method == m, err_level]
  (1 + sum(abs(e) >= abs(d))) / (length(e) + 1)
}, series, method, effect)]

# 4. t and p equal to those already saved (FarmTreat: script 18; Bai and Wang: script 14)
saved <- rbind(ft_s[version == "std" & quantity == "impact_jan2023", .(series, method = "FarmTreat", t, p_value)],
               bw_s[version == "std" & quantity == "impact_jan2023",
                    .(series, method = "BaiWang_pre", t = statistic, p_value)])
c4 <- merge(imp[, .(series, method, t, p_value)], saved, by = c("series", "method"),
            suffixes = c("", "_saved"))
cat("4. t and p recomputed against those of 18_farmtreat.R and 14_bai_wang.R\n")
print(c4, row.names = FALSE, digits = 6)
ok4 <- nrow(c4) == 4 && all(abs(c4$t - c4$t_saved) < 1e-5) &&
  all(abs(c4$p_value - c4$p_value_saved) < 1e-5)
cat("   outcome:", ok4, "\n\n")
if (!ok4) halt("t or p different from those already saved.")

role_of <- c(FarmTreat = "main", OLS_benchmark = "robustness", BaiWang_pre = "robustness")
imp[, `:=`(outcome = "impact_jan2023", role = role_of[method], p_method = "empirical on the CV",
           band_low = NA_real_, band_high = NA_real_,
           significant_t = ifelse(abs(t) >= z975, "yes", "no"),
           significant_p = ifelse(p_value < 0.05, "yes", "no"),
           note = paste0(n_cv_errors, " CV errors at h = 1; p = (1 + #{|e| >= |effect|}) / ",
                         n_cv_errors + 1))]

# Bai and Ng: only the effect, as a comparison, if rho2 >= 0.71 (pre_registered_choices.md, sections 2 and 7.1)
bn_imp <- data.table(series = "TOTAL", method = c("BaiNg_reest", "BaiNg_tw"),
                     outcome = "impact_jan2023", role = "comparison (descriptive)")
if (use_bn) {
  bn_j23 <- bn_s[series == "TOTAL" & version == "std" & quantity == "jan2023_observed_minus_counterfactual"]
  bn_imp[, effect := bn_j23$estimate[match(sub("BaiNg_", "", method), bn_j23$method)]]
  if (anyNA(bn_imp$effect)) halt("Bai and Ng effect in January 2023 missing in bai_ng_summary.csv.")
  bn_imp[, note := paste0("rho2 = ", format(rho2, nsmall = 4), " >= 0.71; effect only, no test (15_bai_ng.R)")]
} else {
  bn_imp[, effect := NA_real_]
  bn_imp[, note := paste0("rho2 = ", format(rho2, nsmall = 4), " < 0.71: Bai and Ng in the appendix")]
}

# --- B, C. FarmTreat cumulative effects (TOTAL), from the blocks of script 18 --------------------------------
tot <- ft_m[series == "TOTAL" & version == "std"][order(h)]
c5a <- max(abs(cumsum(tot$effect) - tot$cumulative))
cum <- tot[h %in% c(12, 36), .(series, method = "FarmTreat",
                                outcome = ifelse(h == 12, "cumulative_dec2023", "cumulative_dec2025"),
                                role = "main", effect = cumulative,
                                band_low = cum_band_low, band_high = cum_band_high,
                                p_value = cum_p_blocks, p_method = "pre-period blocks")]
c5 <- merge(cum[, .(outcome, effect, p_value)],
            ft_s[series == "TOTAL" & version == "std", .(outcome = quantity, estimate, p_saved = p_value)],
            by = "outcome")
cat("5. FarmTreat cumulative (TOTAL std): max |sum of the effects - cumulative| =", format(c5a, digits = 2), "\n")
print(c5, row.names = FALSE, digits = 6)
ok5 <- c5a < 1e-4 && nrow(c5) == 2 && all(abs(c5$effect - c5$estimate) < 1e-6) &&
  all(abs(c5$p_value - c5$p_saved) < 1e-6)
cat("   outcome:", ok5, "\n\n")
if (!ok5) halt("FarmTreat cumulative effects inconsistent with farmtreat_summary.csv.")
cum[, `:=`(significant_p = ifelse(p_value < 0.05, "yes", "no"),
           note = "95% band and p-value from the 181 blocks of 36 months of pre-period residuals (18_farmtreat.R)")]

# --- D. Average effect over the 36 months of Bai and Wang and Bai and Ng (read only) ----------------------------
avg <- rbind(
  bw_s[series == "TOTAL" & version == "std" & quantity == "avg_effect_36_months",
       .(series, method = "BaiWang_pre", effect = estimate, band_low = ci_low, band_high = ci_high, p_value,
         p_method = "HAC (14_bai_wang.R)", note = "95% CI; not used for the cumulative effect")],
  if (use_bn) bn_s[series == "TOTAL" & version == "std" & quantity == "avg_effect_36_months" &
                     method %in% c("reest", "tw"),
                   .(series, method = paste0("BaiNg_", method), effect = estimate, band_low = ci_low,
                     band_high = ci_high, p_value, p_method = "variance of section 7.2 (15_bai_ng.R)",
                     note = "95% CI; not used for the cumulative effect")])
avg[, `:=`(outcome = "avg_effect_36_months",
           role = ifelse(method == "BaiNg_tw", "comparison", "average effect"),
           significant_p = ifelse(p_value < 0.05, "yes", "no"))]

# --- Summary table -------------------------------------------------------------------------------
cols <- c("series", "outcome", "method", "role", "effect", "cv_rmse_h1", "threshold", "threshold_design",
          "t", "n_cv_errors", "p_value", "p_method", "band_low", "band_high",
          "significant_t", "significant_p", "note")
summary_tab <- rbind(imp, bn_imp, cum, avg, fill = TRUE)[, ..cols]
outcome_order <- c("impact_jan2023", "cumulative_dec2023", "cumulative_dec2025", "avg_effect_36_months")
method_order <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre", "BaiNg_reest", "BaiNg_tw")
summary_tab <- summary_tab[order(match(series, c("TOTAL", "CP111")), match(outcome, outcome_order),
                                 match(method, method_order))]

# --- 7. CP111: FarmTreat path (appendix, descriptive) ------------------------------------------
# Function and data from script 18, running only the part that precedes the
# checks (up to the definition of D_of), in a separate environment.
script18 <- parse("R/phase3_estimation/18_farmtreat.R", keep.source = FALSE)
is_def <- function(x, name) is.call(x) && identical(x[[1]], as.name("<-")) &&
  identical(x[[2]], as.name(name))
end18 <- which(sapply(script18, is_def, name = "D_of"))
if (length(end18) != 1) halt("Definition of D_of not found in 18_farmtreat.R.")
s18 <- new.env()
for (x in script18[seq_len(end18)]) eval(x, envir = s18)

ft_cp <- with(s18, farmtreat(Z$std, y_hr$CP111, pre, k_ft[["std"]], TRUE, imp17))
eff_cp <- s18$y_hr$CP111[s18$post] - ft_cp$cf[s18$post]
imp_cp_saved <- ft_s[series == "CP111" & version == "std" & quantity == "impact_jan2023", estimate]
c7 <- abs(eff_cp[1] - imp_cp_saved)
cat("7. CP111, January 2023 of the recomputed path against 18_farmtreat.R: difference", format(c7, digits = 2), "\n")
ok7 <- length(eff_cp) == 36 && s18$dates[s18$post[1]] == jan23 && c7 < 1e-6
cat("   outcome:", ok7, "\n\n")
if (!ok7) halt("CP111 path different from the impact of 18_farmtreat.R.")

cumulatives <- rbind(
  tot[, .(series, method = "FarmTreat", use = "main text (block bands)", month, h, effect, cumulative,
          cum_band_low, cum_band_high, cum_p_blocks)],
  data.table(series = "CP111", method = "FarmTreat", use = "appendix, descriptive only",
             month = s18$dates[s18$post], h = seq_along(eff_cp), effect = eff_cp, cumulative = cumsum(eff_cp),
             cum_band_low = NA_real_, cum_band_high = NA_real_, cum_p_blocks = NA_real_))

cat("Summary of the checks: 1 =", ok1, "| 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4,
    "| 5 =", ok5, "| 7 =", ok7, "\n")
sink()

# --- Save ----------------------------------------------------------------------------------------
round_dt <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}
fwrite(round_dt(copy(summary_tab)), file.path(out_dir, "headline_numbers_summary.csv"))
fwrite(round_dt(copy(cumulatives)), file.path(out_dir, "headline_numbers_cumulative.csv"))
cat("\nWritten headline_numbers_summary.csv, headline_numbers_cumulative.csv, checks_19_headline_numbers.txt in", out_dir, "\n")
