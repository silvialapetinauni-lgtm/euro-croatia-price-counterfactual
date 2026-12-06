# =====================================================================
# 22_placebo_space.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 4, step 4.2: placebo in space (rule in docs/pre_registered_choices.md,
# section 10, written before this script). TOTAL, std version, FarmTreat.
#
#   Each of the 14 pool countries in the EU since before 2004 becomes, in turn, the
#   fictitious treated unit in January 2023:
#   - y = TOTAL of the country (benchmark_TOTAL_raw_inflation), deseasonalised
#     with a single set of 12 means over the pre-period months (Jan 2005 - Dec 2022);
#   - controls = group panel of the actual estimate (deseas_std), without the
#     series of the country; Croatia is never among the controls (option A);
#   - FarmTreat k = 14, std, estimated up to Dec 2022 (function of 18_farmtreat.R).
#   Statistic: post RMSE / pre RMSE. Croatia: the Phase 3 estimate, redone
#   with the same function and checked against farmtreat_monthly.csv.
#   Reading: rank of Croatia among 15; p = (1 + #placebos >= Croatia) / 15.
#   Impact and cumulative at Dec 2025 descriptive only.
#
# Checks (if one fails the script stops):
#   A. Croatia redone = farmtreat_monthly.csv (post-period effects);
#   B. for each country: all and only its series removed, no Croatian series in the
#      controls, 14 countries;
#   C. y of the country: pre-period means by month equal to zero after deseasonalisation.
#
# Input:  data/processed/controls_groups/controls_groups_deseas_std.rds
#         data/processed/benchmark/benchmark_TOTAL_raw_inflation.rds
#         data/processed/croatia/hr_deseas_2blocks.rds
#         output/phase3_estimation/farmtreat_monthly.csv (check A)
#         R/phase3_estimation/18_farmtreat.R (only the farmtreat function)
# Output: output/phase4_robustness/placebo_space_summary.csv
#         output/phase4_robustness/placebo_space_monthly.csv
#         output/phase4_robustness/figures/placebo_space.png
#         output/phase4_robustness/checks_22_placebo_space.txt
# Run from the repository root. Time: less than a minute.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "phase4_robustness")
dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- farmtreat() from 18_farmtreat.R (definition only) -------------------------------
f18 <- new.env()
for (x in parse("R/phase3_estimation/18_farmtreat.R", keep.source = FALSE)) {
  if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("farmtreat")))
    eval(x, envir = f18)
}
stopifnot(exists("farmtreat", envir = f18, inherits = FALSE))
k_ft <- 14L
countries <- c("AT", "BE", "DE", "DK", "EL", "ES", "FI", "FR", "IE", "IT", "LU", "NL", "PT", "SE")

# --- Data ------------------------------------------------------------------------------------
ctrl  <- read_proc("controls_groups", "controls_groups_deseas_std.rds")
bench <- read_proc("benchmark", "benchmark_TOTAL_raw_inflation.rds")
hr    <- read_proc("croatia", "hr_deseas_2blocks.rds")
dates <- as.Date(ctrl$time)
stopifnot(identical(as.Date(bench$time), dates), identical(as.Date(hr$time), dates))
Z_all <- as.matrix(ctrl[, -1])
country_col <- substr(colnames(Z_all), 1, 2)
pre  <- which(dates <= last_pre)
post <- which(dates >= treatment_date & dates <= sample_end)
stopifnot(length(pre) == 216, length(post) == 36, all(countries %in% country_col), !any(country_col == "HR"))
month <- as.integer(format(dates, "%m"))

sink(file.path(out_dir, "checks_22_placebo_space.txt"), split = TRUE)
halt <- function(msg) { sink(); stop(msg, call. = FALSE) }
cat("=== Checks of 22_placebo_space.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# One treated unit: post-period effects and post RMSE / pre RMSE ratio
estimate_unit <- function(y, Z) {
  ft  <- f18$farmtreat(Z, y, pre, k_ft, TRUE)
  res <- y[pre] - ft$cf[pre]
  eff <- y[post] - ft$cf[post]
  list(eff = eff, rmse_pre = sqrt(mean(res^2)), rmse_post = sqrt(mean(eff^2)), n_lasso = length(ft$theta))
}

# --- A. Croatia: Phase 3 estimate ----------------------------------------------------------------
hr_est <- estimate_unit(hr$HR_TOTAL, Z_all)
ft_m <- fread(file.path(path_output, "phase3_estimation", "farmtreat_monthly.csv"))[series == "TOTAL" & version == "std"][order(h)]
cA <- max(abs(hr_est$eff - ft_m$effect))
cat("A. Croatia redone against farmtreat_monthly.csv: max difference", format(cA, digits = 2), "\n")
okA <- cA < 1e-5
if (!okA) halt("The Croatian estimate does not match Phase 3.")

# --- Placebo: 14 countries --------------------------------------------------------------------------------
cB <- list(); cC <- numeric(0)
placebo <- lapply(countries, function(p) {
  yr <- bench[[paste0(p, "_TOTAL")]]
  y  <- yr
  for (m in 1:12) {                                  # a single set of means, over the pre-period months
    sel <- month == m
    y[sel] <- yr[sel] - mean(yr[sel & seq_along(yr) %in% pre])
  }
  cC[p] <<- max(abs(tapply(y[pre], month[pre], mean)))
  keep <- country_col != p
  cB[[p]] <<- data.table(country = p, removed = sum(!keep), remaining = sum(keep),
                         country_still_in = any(country_col[keep] == p), croatia = any(country_col[keep] == "HR"))
  c(list(country = p), estimate_unit(y, Z_all[, keep, drop = FALSE]))
})
cB <- rbindlist(cB)
cat("\nB. Series removed from the controls for each country\n")
print(cB, row.names = FALSE)
okB <- length(placebo) == 14 && all(cB$removed > 0) && !any(cB$country_still_in) && !any(cB$croatia) &&
  all(cB$removed + cB$remaining == ncol(Z_all))
cat("   outcome:", okB, "\n")
cat("C. Pre-period means by month after deseasonalisation (max |mean|):", format(max(cC), digits = 2), "\n")
okC <- max(cC) < 1e-10
cat("   outcome:", okC, "\n\n")
if (!(okB && okC)) halt("Checks B or C failed.")

# --- Summary ----------------------------------------------------------------------------------------
row <- function(name, s) data.table(unit = name, rmse_pre = s$rmse_pre, rmse_post = s$rmse_post,
                                    ratio = s$rmse_post / s$rmse_pre, impact_jan2023 = s$eff[1],
                                    cumulative_dec2025 = sum(s$eff), n_lasso = s$n_lasso)
summary_tab <- rbind(row("HR", hr_est), rbindlist(lapply(placebo, function(s) row(s$country, s))))
summary_tab[, rank := frank(-ratio, ties.method = "min")]
setorder(summary_tab, rank)
r_hr <- summary_tab[unit == "HR", ratio]
p_hr <- (1 + sum(summary_tab[unit != "HR", ratio] >= r_hr)) / 15
rank_hr <- summary_tab[unit == "HR", rank]
cat("Placebo in space, FarmTreat, TOTAL std (decreasing order of the post RMSE / pre RMSE ratio)\n")
print(summary_tab, row.names = FALSE, digits = 3)
cat("\nCroatia: rank", rank_hr, "of 15; p =", round(p_hr, 3), "(minimum 1/15 = 0.067)\n")
cat("\nSummary of the checks: A =", okA, "| B =", okB, "| C =", okC, "\n")
sink()

monthly <- rbind(data.table(unit = "HR", month = dates[post], h = seq_along(post), effect = hr_est$eff),
                 rbindlist(lapply(placebo, function(s) data.table(unit = s$country, month = dates[post],
                                                                  h = seq_along(post), effect = s$eff))))
monthly[, cumulative := cumsum(effect), by = unit]
summary_tab[, `:=`(p_croatia = fifelse(unit == "HR", p_hr, NA_real_))]

round_dt <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}
fwrite(round_dt(copy(summary_tab)), file.path(out_dir, "placebo_space_summary.csv"))
fwrite(round_dt(copy(monthly)),     file.path(out_dir, "placebo_space_monthly.csv"))

# --- Figure: cumulative paths (A) and RMSE ratio (B) --------------------------------------------------
blue <- "#2a78d6"; grey <- "#9a9993"; ink2 <- "#52514e"
png(file.path(out_dir, "figures", "placebo_space.png"), width = 2000, height = 760, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1), col.axis = ink2, fg = ink2)
yl <- range(monthly$cumulative)
plot(dates[post], monthly[unit == "HR", cumulative], type = "n", ylim = yl, xlab = "",
     ylab = "percentage points", main = "A. Cumulated effect: Croatia and 14 placebos", adj = 0,
     font.main = 1, col.main = "#0b0b0b")
abline(h = 0, col = ink2)
for (p in countries) lines(dates[post], monthly[unit == p, cumulative], col = grey, lwd = 1)
lines(dates[post], monthly[unit == "HR", cumulative], col = blue, lwd = 2.6)
legend("topleft", legend = c("Croatia", "placebo countries (EU before 2004)"), col = c(blue, grey),
       lwd = c(2.6, 1), bty = "n", cex = 0.85)
ord <- summary_tab[order(ratio)]
bp <- barplot(ord$ratio, horiz = TRUE, names.arg = ord$unit, las = 1, border = NA,
              col = ifelse(ord$unit == "HR", blue, grey), xlab = "RMSE post / RMSE pre",
              main = paste0("B. Post/pre RMSE ratio: Croatia ", rank_hr, " of 15"), adj = 0, font.main = 1,
              col.main = "#0b0b0b", cex.names = 0.8)
invisible(dev.off())

cat("\nWritten placebo_space_summary.csv, placebo_space_monthly.csv, figures/placebo_space.png in", out_dir, "\n")
