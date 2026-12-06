# =====================================================================
# 23_placebo_space_cp111.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 4, step 4.2b: placebo in space on the CP111 impact (rule in
# docs/pre_registered_choices.md, section 11, written before this script).
# USED in the paper (group decision of 9 November 2026) as a check of the
# CP111 result, not as a test. To be disclosed: the decision to run it came
# after seeing the TOTAL results, and the decision to use it after seeing
# its result.
#
#   Each of the 14 pool countries in the EU since before 2004 becomes, in turn, the
#   fictitious treated unit in January 2023, as in 22_placebo_space.R but with CP111:
#   - y = CP111 of the country (controls_groups_raw_inflation), one set of 12
#     means over the pre-period months; no impulse;
#   - controls = group panel of the actual estimate (deseas_std) without the
#     series of the country; Croatia is never among the controls;
#   - FarmTreat k = 14, std, estimated up to Dec 2022 (function of 18_farmtreat.R).
#   Croatia: Phase 3 estimate (hr_deseas_2blocks, January 2017 impulse),
#   checked against the impact in farmtreat_summary.csv.
#   Statistic: |impact Jan 2023| / pre RMSE (Croatia: pre without Jan 2017).
#   Reading: rank of Croatia among 15; p = (1 + #placebos >= Croatia) / 15.
#
# Input:  data/processed/controls_groups/controls_groups_{deseas_std,raw_inflation}.rds
#         data/processed/croatia/hr_deseas_2blocks.rds, data/processed/support/calendar.rds
#         output/phase3_estimation/farmtreat_summary.csv (check A)
# Output: output/phase4_robustness/placebo_space_cp111_summary.csv
#         output/phase4_robustness/figures/placebo_space_cp111.png
#         output/phase4_robustness/checks_23_placebo_space_cp111.txt
# Run from the repository root. Time: less than a minute.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "phase4_robustness")
dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
read_proc <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

f18 <- new.env()
for (x in parse("R/phase3_estimation/18_farmtreat.R", keep.source = FALSE)) {
  if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("farmtreat")))
    eval(x, envir = f18)
}
stopifnot(exists("farmtreat", envir = f18, inherits = FALSE))
k_ft <- 14L
countries <- c("AT", "BE", "DE", "DK", "EL", "ES", "FI", "FR", "IE", "IT", "LU", "NL", "PT", "SE")

# --- Data -------------------------------------------------------------------------------------
ctrl  <- read_proc("controls_groups", "controls_groups_deseas_std.rds")
raw   <- read_proc("controls_groups", "controls_groups_raw_inflation.rds")
hr    <- read_proc("croatia", "hr_deseas_2blocks.rds")
cal   <- read_proc("support", "calendar.rds")
dates <- as.Date(ctrl$time)
stopifnot(identical(as.Date(raw$time), dates), identical(as.Date(hr$time), dates),
          identical(as.Date(cal$time), dates))
Z_all <- as.matrix(ctrl[, -1])
country_col <- substr(colnames(Z_all), 1, 2)
pre  <- which(dates <= last_pre)
post <- which(dates >= treatment_date & dates <= sample_end)
stopifnot(length(pre) == 216, length(post) == 36, !any(country_col == "HR"),
          all(paste0(countries, "_CP111") %in% names(raw)))
month <- as.integer(format(dates, "%m"))
imp17 <- cbind(imp17 = as.numeric(cal$impulse_CP111_2017 == 1))
stopifnot(sum(imp17) == 1, dates[imp17[, 1] == 1] == as.Date("2017-01-01"))

sink(file.path(out_dir, "checks_23_placebo_space_cp111.txt"), split = TRUE)
halt <- function(msg) { sink(); stop(msg, call. = FALSE) }
cat("=== Checks of 23_placebo_space_cp111.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n",
    "USED in the paper as a check, decided on 9/11/2026 after seeing the result ",
    "(pre_registered_choices.md, section 11)\n\n", sep = "")

# Impact and pre RMSE of a treated unit (pre_months: months over which the pre RMSE is computed)
estimate_unit <- function(y, Z, D = NULL, pre_months = pre) {
  ft <- f18$farmtreat(Z, y, pre, k_ft, TRUE, D)
  list(impact = y[post[1]] - ft$cf[post[1]],
       rmse_pre = sqrt(mean((y[pre_months] - ft$cf[pre_months])^2)), n_lasso = length(ft$theta))
}

# --- A. Croatia --------------------------------------------------------------------------------
hr_est <- estimate_unit(hr$HR_CP111, Z_all, imp17, pre_months = setdiff(pre, which(imp17[, 1] == 1)))
imp_phase3 <- fread(file.path(path_output, "phase3_estimation", "farmtreat_summary.csv"))[
  series == "CP111" & version == "std" & quantity == "impact_jan2023", estimate]
cA <- abs(hr_est$impact - imp_phase3)
cat("A. Croatian impact redone against farmtreat_summary.csv: difference", format(cA, digits = 2), "\n")
okA <- cA < 1e-5
if (!okA) halt("The Croatian impact does not match Phase 3.")

# --- Placebo -----------------------------------------------------------------------------------------
cC <- numeric(0); cB <- list()
placebo <- lapply(countries, function(p) {
  yr <- raw[[paste0(p, "_CP111")]]
  y  <- yr
  for (m in 1:12) {
    sel <- month == m
    y[sel] <- yr[sel] - mean(yr[sel & seq_along(yr) %in% pre])
  }
  cC[p] <<- max(abs(tapply(y[pre], month[pre], mean)))
  keep <- country_col != p
  cB[[p]] <<- data.table(country = p, removed = sum(!keep), country_still_in = any(country_col[keep] == p))
  c(list(country = p), estimate_unit(y, Z_all[, keep, drop = FALSE]))
})
cB <- rbindlist(cB)
okB <- length(placebo) == 14 && all(cB$removed > 0) && !any(cB$country_still_in)
okC <- max(cC) < 1e-10
cat("B. Series of the country removed from the controls (14 countries):", okB, "\n")
cat("C. Pre-period means by month equal to zero after deseasonalisation:", okC, "\n\n")
if (!(okB && okC)) halt("Checks B or C failed.")

# --- Summary ------------------------------------------------------------------------------------------
row <- function(name, s) data.table(unit = name, impact_jan2023 = s$impact, rmse_pre = s$rmse_pre,
                                    normalised_impact = abs(s$impact) / s$rmse_pre, n_lasso = s$n_lasso)
summary_tab <- rbind(row("HR", hr_est), rbindlist(lapply(placebo, function(s) row(s$country, s))))
summary_tab[, rank := frank(-normalised_impact, ties.method = "min")]
setorder(summary_tab, rank)
s_hr <- summary_tab[unit == "HR", normalised_impact]
p_hr <- (1 + sum(summary_tab[unit != "HR", normalised_impact] >= s_hr)) / 15
rank_hr <- summary_tab[unit == "HR", rank]
summary_tab[, p_croatia := fifelse(unit == "HR", p_hr, NA_real_)]
cat("Placebo in space, CP111 impact (decreasing order of |impact| / pre RMSE)\n")
print(summary_tab, row.names = FALSE, digits = 3)
cat("\nCroatia: rank", rank_hr, "of 15; p =", round(p_hr, 3), "(minimum 1/15 = 0.067)\n")
cat("\nSummary of the checks: A =", okA, "| B =", okB, "| C =", okC, "\n")
sink()

num <- names(summary_tab)[sapply(summary_tab, is.double)]
fwrite(copy(summary_tab)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "placebo_space_cp111_summary.csv"))

# --- Figure -------------------------------------------------------------------------------------------
blue <- "#2a78d6"; grey <- "#9a9993"; ink2 <- "#52514e"
png(file.path(out_dir, "figures", "placebo_space_cp111.png"), width = 2000, height = 760, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1), col.axis = ink2, fg = ink2)
o1 <- summary_tab[order(impact_jan2023)]
barplot(o1$impact_jan2023, horiz = TRUE, names.arg = o1$unit, las = 1, border = NA, cex.names = 0.8,
        col = ifelse(o1$unit == "HR", blue, grey), xlab = "percentage points",
        main = "A. Restaurants and cafes: impact in January 2023", adj = 0, font.main = 1, col.main = "#0b0b0b")
abline(v = 0, col = ink2)
o2 <- summary_tab[order(normalised_impact)]
barplot(o2$normalised_impact, horiz = TRUE, names.arg = o2$unit, las = 1, border = NA, cex.names = 0.8,
        col = ifelse(o2$unit == "HR", blue, grey), xlab = "|impact| / pre-treatment RMSE",
        main = paste0("B. Normalised impact: Croatia ", rank_hr, " of 15"), adj = 0, font.main = 1,
        col.main = "#0b0b0b")
invisible(dev.off())
cat("\nWritten placebo_space_cp111_summary.csv and figures/placebo_space_cp111.png in", out_dir, "\n")
