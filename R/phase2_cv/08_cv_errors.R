# =====================================================================
# 08_cv_errors.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 2, step 2.4 (first part) of the outline (design document v2.14, Sec. 10):
# from the monthly errors of the CV forecasts (script 07) to the error on the
# price level and the RMSE, origin by origin and on average.
#
#   1. Error on the level after h months = sum of the first h monthly errors
#      (actual - forecast), within each origin x series x method x k x version.
#      h = 1, 12, 36 are kept.
#   2. CP111 (restaurants and cafes): for each h the origins in which January
#      2017 (VAT on restaurants from 13% to 25%) falls within the first h
#      forecast months are excluded (filter on the month column).
#      60 / 49 / 36 origins remain at h = 1 / 12 / 36. TOTAL: always 61.
#   3. RMSE = square root of the mean over origins of the squared error, and RMSE
#      relative to the OLS benchmark (same series, version and h): below 1 the
#      method beats the benchmark.
#   4. Figure: error at h = 12 by origin (TOTAL, std).
#
# Why the sum of the monthly errors is the error on the level: the monthly
# changes are 100 * Delta log P (script 03). Summing the first h changes
# gives 100 * (log P_{o+h} - log P_o), i.e. how much the price has risen
# (in %, approximately) since the origin. Forecast and actual start from the same
# level P_o, so
#   sum(actual - forecast) = 100 * (log P_actual_{o+h} - log P_forecast_{o+h}),
# the percentage gap between the actual and the forecast price after h months.
# The seasonal means cancel out: when going back from the deseasonalised series
# to the level they are added back equally to actual and forecast. A small
# monthly error that always has the same sign weighs a lot on the level, and
# that is what matters for the effect of the euro on prices.
#
# Input:  output/phase2_cv/cv_forecasts.csv.gz (script 07, format in R/phase2_cv/README.md;
#         fread reads the .gz if R.utils is installed)
# Output: output/phase2_cv/cv_errors.csv      (errors origin by origin)
#         output/phase2_cv/cv_rmse.csv        (RMSE and relative RMSE)
#         output/phase2_cv/figures/error_h12_by_origin.png
#         output/phase2_cv/checks_cv_errors.txt (checks of the report)
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase2_cv")
fig_dir <- file.path(out_dir, "figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

horizons  <- c(1, 12, 36)
vat_month <- as.IDate("2017-01-01")

fc <- fread(file.path(out_dir, "cv_forecasts.csv.gz"))
fc[, `:=`(origin_date = as.IDate(origin_date), month = as.IDate(month))]
# Expected rows: 61 origins x 2 series x 2 versions x 36 months x (OLS, Bai and Wang,
# 2 Bai and Ng, PCR and FarmTreat for k = 1..cv_k_max)
expected_rows <- 61 * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max)
stopifnot(nrow(fc) == expected_rows, !anyNA(fc$forecast), !anyNA(fc$actual))

# --- 1-2. Error on the level and January 2017 filter ---------------------------
key <- c("origin", "origin_date", "series", "method", "panel", "k", "version")
setorderv(fc, c(key, "h"))
fc[, `:=`(err_level = cumsum(actual - forecast),
          # TRUE from when January 2017 has entered the forecast months
          vat_2017 = cumsum(month == vat_month) > 0),
   by = key]

err <- fc[h %in% horizons, c(key, "h", "month", "err_level", "vat_2017"), with = FALSE]
setnames(err, "month", "month_h")
# For TOTAL January 2017 is not a problem: always kept
err[, used := series == "TOTAL" | !vat_2017]
fwrite(copy(err)[, err_level := round(err_level, 6)], file.path(out_dir, "cv_errors.csv"))

# --- 3. RMSE and RMSE relative to the benchmark ----------------------------------
rmse <- err[used == TRUE, .(n_origins = .N, rmse = sqrt(mean(err_level^2))),
            by = .(series, method, panel, k, version, h)]
bench <- rmse[method == "OLS_benchmark", .(series, version, h, rmse_bench = rmse)]
rmse <- merge(rmse, bench, by = c("series", "version", "h"))
rmse[, rmse_rel := rmse / rmse_bench][, rmse_bench := NULL]
setcolorder(rmse, c("series", "method", "panel", "k", "version", "h"))
setorder(rmse, series, version, method, k, h)
fwrite(copy(rmse)[, `:=`(rmse = round(rmse, 6), rmse_rel = round(rmse_rel, 6))],
       file.path(out_dir, "cv_rmse.csv"))

# --- 4. Figure: error at h = 12 by origin (TOTAL, std) ---------------------------
fig <- err[series == "TOTAL" & version == "std" & h == 12 &
           (method %in% c("OLS_benchmark", "BaiWang_pre") | (method == "PCR" & k == 14))]
fig_methods <- c(OLS_benchmark = "#7f7f7f", BaiWang_pre = "#c0392b", PCR = "#1f5fa8")
fig_labels  <- c("OLS benchmark", "Bai-Wang pre (divisions, k = 2)", "PCR (groups, k = 14)")
png(file.path(fig_dir, "error_h12_by_origin.png"), width = 1600, height = 800, res = 160)
par(mar = c(4, 4, 3, 1))
plot(range(fig$origin_date), range(fig$err_level), type = "n", xlab = "forecast origin",
     ylab = "error on the price level (pp)",
     main = "TOTAL, standardised: 12-month error by origin (actual - forecast)")
abline(h = 0, col = "grey40")
for (m in names(fig_methods)) {
  f <- fig[method == m][order(origin_date)]
  lines(f$origin_date, f$err_level, type = "o", pch = 16, cex = 0.6, col = fig_methods[m], lwd = 1.5)
}
legend("topleft", fig_labels, col = fig_methods, lwd = 1.5, pch = 16, bty = "n")
invisible(dev.off())

# --- Checks ------------------------------------------------------------------------
sink(file.path(out_dir, "checks_cv_errors.txt"), split = TRUE)
cat("=== Checks of 08_cv_errors.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

cat("1. Origins used by series and h (expected: TOTAL 61/61/61, CP111 60/49/36)\n")
n_or <- err[used == TRUE, .(n = uniqueN(origin)), by = .(series, h)]
print(dcast(n_or, series ~ paste0("h", h), value.var = "n"), row.names = FALSE)
ok1 <- identical(n_or[series == "TOTAL"][order(h), n], c(61L, 61L, 61L)) &&
       identical(n_or[series == "CP111"][order(h), n], c(60L, 49L, 36L)) &&
       all(rmse[series == "CP111", n_origins] == c(60, 49, 36)[match(rmse[series == "CP111", h], horizons)])
cat("   outcome:", if (ok1) "OK" else "FAILED", "\n\n")

cat("2. CP111: no error used contains January 2017 in the first h months\n")
excluded <- err[series == "CP111" & used == FALSE, .(first = min(origin_date), last = max(origin_date)), by = h]
print(excluded, row.names = FALSE)
ok2 <- !any(err[used == TRUE & series == "CP111", vat_2017]) &&
       all(excluded$last == as.IDate("2016-12-01"))
cat("   outcome:", if (ok2) "OK" else "FAILED", "\n\n")

cat("3. RMSE on the level, std version, comparison with design document v2.14\n")
expected <- rbind(
  data.table(series = "TOTAL", method = "OLS_benchmark", k = NA_integer_, h = horizons, expected = c(0.26, 0.92, 3.93)),
  data.table(series = "TOTAL", method = "BaiWang_pre",   k = 2L,  h = horizons, expected = c(0.23, 1.06, 4.07)),
  data.table(series = "TOTAL", method = "PCR",           k = 14L, h = horizons, expected = c(0.24, 0.41, 0.90)),
  data.table(series = "CP111", method = "OLS_benchmark", k = NA_integer_, h = horizons, expected = c(0.37, 1.19, 2.15)),
  data.table(series = "CP111", method = "BaiWang_pre",   k = 2L,  h = horizons, expected = c(0.34, 1.15, 3.91)),
  data.table(series = "CP111", method = "PCR",           k = 14L, h = horizons, expected = c(0.33, 1.24, 2.71)))
conf <- merge(expected, rmse[version == "std", .(series, method, k, h, rmse, rmse_rel)],
              by = c("series", "method", "k", "h"), all.x = TRUE, sort = FALSE)
conf[, ok := !is.na(rmse) & abs(round(rmse, 2) - expected) < 1e-9]
print(conf[, .(series, method, k, h, rmse = round(rmse, 3), expected, rmse_rel = round(rmse_rel, 3), ok)],
      row.names = FALSE)
ok3 <- all(conf$ok)
cat("   outcome:", if (ok3) "OK (all equal to the second decimal place)" else "FAILED", "\n\n")

cat("4. Relative RMSE of the benchmark = 1\n")
ok4 <- all(abs(rmse[method == "OLS_benchmark", rmse_rel] - 1) < 1e-12)
cat("   outcome:", if (ok4) "OK" else "FAILED", "\n\n")

cat("Summary: 1 =", ok1, "| 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4, "\n")
sink()

if (!ok3) stop("The RMSEs do not match design document v2.14: see checks_cv_errors.txt")
stopifnot(ok1, ok2, ok4)
