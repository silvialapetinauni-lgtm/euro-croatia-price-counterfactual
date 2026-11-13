# =============================================================================
# 04_placebo.R
# Placebo tests: in time (fake adoption in January 2017) and in space (14 EU
# countries as fake treated units), for TOTAL and for the impact on CP111.
# =============================================================================

# --- 1. Placebo in time: fake adoption in January 2017 -----------------------------------
# Fake pre-treatment period Jan 2005 - Dec 2016, fake post period Jan 2017 - Dec 2019; no data
# after Dec 2019 (data as at the Dec 2016 origin of the CV). TOTAL, standardised version.
o <- which(dates == as.Date("2016-12-01")); e <- o + horizon
pre_p <- 1:o; post_p <- (o + 1):e
y_p <- hr_deseason("TOTAL", o)[1:e]
Zg_p <- scale(deseason_ctrl(ctrl_raw$groups, e))
Zd_p <- scale(deseason_ctrl(ctrl_raw$divisions, e))

ft_p <- farmtreat_path(farmtreat(Zg_p, y_p, pre_p, k_cv[["std"]], TRUE)$cf, y_p, pre_p, post_p)   # 109 blocks
bw_p <- bai_wang(pca_bw(Zd_p, k_div), y_p, pre_p, post_p)
cv_p <- cv_fc[origin_date == as.Date("2016-12-01") & series == "TOTAL" & version == "std" & h == 1]
cv_bn_p <- cv_fc[origin_date == as.Date("2016-12-01") & series == "TOTAL" & version == "std" & method == "BaiNg_reest"]
placebo_impact <- function(meth, effect, kk = NA) {
  e <- cv_err[series == "TOTAL" & version == "std" & h == 1 & method == meth & (is.na(kk) | k == kk) &
              origin_date != as.Date("2016-12-01"), level_error]                  # 60 CV errors
  rmse <- sqrt(mean(e^2))
  data.table(method = meth, quantity = "impact_jan2017", estimate = effect, t = effect / rmse,
             p_value = (1 + sum(abs(e) >= abs(effect))) / (length(e) + 1))
}
placebo_time <- rbind(
  placebo_impact("FarmTreat", ft_p$effect[1], k_cv[["std"]]),
  placebo_impact("BaiWang_pre", y_p[post_p[1]] - bw_p$monthly$counterfactual[1]),
  placebo_impact("OLS_benchmark", cv_p[method == "OLS_benchmark", actual - forecast]),
  ft_p[h %in% c(12, 36), .(method = "FarmTreat", quantity = ifelse(h == 12, "cumulated_dec2017", "cumulated_dec2019"),
                           estimate = cumulated, p_value = cum_p, band_low = cum_low, band_high = cum_high)],
  data.table(method = "BaiWang_pre", quantity = "average_effect_36m", estimate = bw_p$average[["estimate"]],
             p_value = p_normal(bw_p$average[["estimate"]] / bw_p$average[["se"]]),
             band_low = bw_p$average[["estimate"]] - z95 * bw_p$average[["se"]],
             band_high = bw_p$average[["estimate"]] + z95 * bw_p$average[["se"]]),
  # Bai-Ng only descriptive: its rotation condition fails at this origin
  data.table(method = "BaiNg (descriptive)", quantity = c("impact_jan2017", "average_effect_36m"),
             estimate = c(cv_bn_p$actual[1] - cv_bn_p$forecast[1], mean(cv_bn_p$actual - cv_bn_p$forecast))),
  fill = TRUE)
cat("\nPlacebo in time (January 2017), TOTAL; rho_2 of Bai-Ng at this origin =",
    round(cv_rot[origin_date == as.Date("2016-12-01") & series == "TOTAL" & version == "std", cc2], 3), "\n")
print(placebo_time, digits = 3)
fwrite(placebo_time[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)], "output/tables/placebo_time.csv")

png("output/figures/placebo_time.png", width = 1500, height = 820, res = 160)
par(mar = c(4.2, 4.5, 3, 1))
plot(1:36, ft$std$cumulated, type = "n", ylim = range(ft_p$cum_low, ft_p$cum_high, ft$std$cum_low, ft$std$cum_high),
     xlab = "months after (placebo) adoption", ylab = "percentage points",
     main = "FarmTreat, TOTAL: cumulated effect, true and placebo", adj = 0, font.main = 1)
polygon(c(1:36, 36:1), c(ft$std$cum_low, rev(ft$std$cum_high)), col = "#2a78d633", border = NA)
polygon(c(1:36, 36:1), c(ft_p$cum_low, rev(ft_p$cum_high)), col = "#eb683433", border = NA)
abline(h = 0, col = "grey50")
lines(1:36, ft$std$cumulated, col = "#2a78d6", lwd = 2.4)
lines(1:36, ft_p$cumulated, col = "#eb6834", lwd = 2.4, lty = 2)
legend("topleft", c("true: euro in January 2023 (95% band)", "placebo: January 2017 (95% band)"),
       col = c("#2a78d6", "#eb6834"), lwd = 2.4, lty = c(1, 2), bty = "n", cex = 0.85)
invisible(dev.off())

# --- 2. Placebo in space: 14 EU countries (members before 2004) as fake treated units -----------------
# Each country is treated in turn as if it had adopted the euro in January 2023, with FarmTreat
# (k = 14, standardised): its series deseasonalised with one set of pre-treatment monthly means,
# the controls are the group panel without that country's series. Croatia's rank is computed
# on RMSE post / RMSE pre (TOTAL) and on |impact| / RMSE pre (CP111); p = rank / 15.
placebo_countries <- c("AT", "BE", "DE", "DK", "EL", "ES", "FI", "FR", "IE", "IT", "LU", "NL", "PT", "SE")
Z_all <- ctrl$groups$std
country_of <- substr(colnames(Z_all), 1, 2)
deseason_pre <- function(y) {
  for (m in 1:12) y[month == m] <- y[month == m] - mean(y[month == m & dates <= last_pre])
  y
}
fit_unit <- function(y, Z, D = NULL, pre_rmse = pre) {
  cf <- farmtreat(Z, y, pre, k_cv[["std"]], TRUE, D)$cf
  eff <- y[post] - cf[post]
  list(effect = eff, rmse_pre = sqrt(mean((y[pre_rmse] - cf[pre_rmse])^2)), rmse_post = sqrt(mean(eff^2)))
}
units_total <- c(list(HR = fit_unit(hr[, "TOTAL"], Z_all)),
                 setNames(lapply(placebo_countries, function(p)
                   fit_unit(deseason_pre(bench_raw[, paste0(p, "_TOTAL")]), Z_all[, country_of != p])), placebo_countries))
units_cp111 <- c(list(HR = fit_unit(hr[, "CP111"], Z_all, D_vat, setdiff(pre, which(vat17)))),
                 setNames(lapply(placebo_countries, function(p)
                   fit_unit(deseason_pre(ctrl_raw$groups[, paste0(p, "_CP111")]), Z_all[, country_of != p])), placebo_countries))

space <- rbindlist(lapply(names(units_total), function(u) data.table(
  unit = u, rmse_ratio = units_total[[u]]$rmse_post / units_total[[u]]$rmse_pre, impact_jan2023 = units_total[[u]]$effect[1],
  cumulated_dec2025 = sum(units_total[[u]]$effect),
  cp111_impact_jan2023 = units_cp111[[u]]$effect[1],
  cp111_normalised_impact = abs(units_cp111[[u]]$effect[1]) / units_cp111[[u]]$rmse_pre)))
space[, `:=`(rank_total = frank(-rmse_ratio, ties.method = "min"), rank_cp111 = frank(-cp111_normalised_impact, ties.method = "min"))]
setorder(space, rank_total)
cat("\nPlacebo in space. Croatia: rank", space[unit == "HR", rank_total], "of 15 for TOTAL (p =",
    round(space[unit == "HR", rank_total] / 15, 3), "); rank", space[unit == "HR", rank_cp111],
    "of 15 for the impact on CP111 (p =", round(space[unit == "HR", rank_cp111] / 15, 3), ")\n")
print(space, digits = 3)
fwrite(space[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)], "output/tables/placebo_space.csv")

col_of <- function(u) ifelse(u == "HR", "#2a78d6", "#9a9993")
png("output/figures/placebo_space.png", width = 2000, height = 760, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1))
cum_all <- sapply(units_total, function(x) cumsum(x$effect))
plot(dates[post], cum_all[, "HR"], type = "n", ylim = range(cum_all), xlab = "", ylab = "percentage points",
     main = "A. Cumulated effect: Croatia and 14 placebos", adj = 0, font.main = 1)
abline(h = 0, col = "grey50")
for (p in placebo_countries) lines(dates[post], cum_all[, p], col = "#9a9993")
lines(dates[post], cum_all[, "HR"], col = "#2a78d6", lwd = 2.6)
legend("topleft", c("Croatia", "placebo countries (EU before 2004)"), col = c("#2a78d6", "#9a9993"), lwd = c(2.6, 1),
       bty = "n", cex = 0.85)
x <- space[order(rmse_ratio)]
barplot(x$rmse_ratio, horiz = TRUE, names.arg = x$unit, las = 1, border = NA, col = col_of(x$unit), cex.names = 0.8,
        xlab = "RMSE post / RMSE pre", main = paste0("B. Post/pre RMSE ratio: Croatia ", space[unit == "HR", rank_total], " of 15"),
        adj = 0, font.main = 1)
invisible(dev.off())

png("output/figures/placebo_space_cp111.png", width = 2000, height = 760, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
x <- space[order(cp111_impact_jan2023)]
barplot(x$cp111_impact_jan2023, horiz = TRUE, names.arg = x$unit, las = 1, border = NA, col = col_of(x$unit),
        cex.names = 0.8, xlab = "percentage points", main = "A. Restaurants and cafes: impact in January 2023",
        adj = 0, font.main = 1)
abline(v = 0, col = "grey50")
x <- space[order(cp111_normalised_impact)]
barplot(x$cp111_normalised_impact, horiz = TRUE, names.arg = x$unit, las = 1, border = NA, col = col_of(x$unit),
        cex.names = 0.8, xlab = "|impact| / pre-treatment RMSE",
        main = paste0("B. Normalised impact: Croatia ", space[unit == "HR", rank_cp111], " of 15"), adj = 0, font.main = 1)
invisible(dev.off())
