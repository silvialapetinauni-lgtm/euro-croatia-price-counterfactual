# =============================================================================
# 04_placebo.R
# Placebo tests: in time (fake adoption in January 2017) and in space (14 EU
# countries as fake treated units), for TOTAL and for the impact on CP111.
# Run from the root of the replication package:  Rscript code/04_placebo.R
# =============================================================================

source("code/00_setup.R")

# Functions of an estimation step (only the assignments listed in 'names').
functions_of <- function(step, names) {
  env <- new.env()
  for (x in step_body("03_estimation.R", step)) {
    if (is.call(x) && identical(x[[1]], as.name("<-")) && is.name(x[[2]]) && as.character(x[[2]]) %in% names)
      eval(x, envir = env)
  }
  stopifnot(all(names %in% ls(env)))
  env
}
placebo_countries <- c("AT", "BE", "DE", "DK", "EL", "ES", "FI", "FR", "IE", "IT", "LU", "NL", "PT", "SE")
round6 <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}

# -----------------------------------------------------------------------------
# Placebo in time: fake adoption in January 2017, fake post period Jan 2017 -
# Dec 2019 (36 months), no data after Dec 2019; TOTAL, standardised version.
# Data treated as at the Dec 2016 origin of the CV. FarmTreat (k = 14): impact
# (t and p with the CV errors at h = 1 without that origin, n = 60), cumulated
# effect at 12 and 36 months and average effect, with the 109 blocks of the
# fake pre-treatment period. Bai-Wang: impact and average effect with HAC
# interval. Benchmark OLS: impact. Bai-Ng: descriptive only (rho_2 = 0.683 <
# 0.71 at that origin). The functions are those of the estimation steps.
# Checks: the placebo forecasts coincide with the CV forecasts at the Dec 2016
# origin; the Croatian data coincide with the CV actual values.
# Output: output/placebo/placebo_time_{summary,monthly}.csv, figures/placebo_time.png
# -----------------------------------------------------------------------------
step_placebo_time <- function() {
  out_dir <- file.path(path_output, "placebo")
  dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
  fbw <- functions_of("step_bai_wang", c("z95", "lag_nw", "hac_vcov", "lrv_nw", "pca_bw", "ols", "regime",
                                         "counterfactual", "var_factors", "bai_wang"))
  fft <- functions_of("step_farmtreat", c("farmtreat", "blocks", "q"))
  T1 <- 36L
  assign("T1", T1, envir = fft)
  k_ft <- 14L

  gr_raw  <- read_processed("controls_groups_raw")
  div_raw <- read_processed("controls_divisions_raw")
  hr_raw  <- read_processed("hr_inflation_raw")
  dates <- as.Date(gr_raw$time)
  o <- which(dates == as.Date("2016-12-01"))          # last month of the fake pre-treatment period
  e <- o + T1                                         # December 2019
  pre  <- 1:o
  post <- (o + 1):e
  stopifnot(o == 144, dates[e] == as.Date("2019-12-01"))
  month <- as.integer(format(dates[1:e], "%m"))
  year  <- as.integer(format(dates[1:e], "%Y"))

  # Controls: 12 monthly means on months 1..e, then standardisation on the same months
  deseason_ctrl <- function(X) {
    X <- X[1:e, , drop = FALSE]
    for (mm in 1:12) {
      sel <- month == mm
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    scale(X)
  }
  Z_g <- deseason_ctrl(as.matrix(gr_raw[, -1]))
  Z_d <- deseason_ctrl(as.matrix(div_raw[, -1]))
  # Croatia: two blocks, means on the fake pre-treatment months
  y_raw <- hr_raw$HR_TOTAL[1:e]
  block <- ifelse(year <= 2012, 1L, 2L)
  y <- y_raw
  for (b in 1:2) for (m in 1:12) {
    sel <- block == b & month == m
    y[sel] <- y_raw[sel] - mean(y_raw[sel & seq_len(e) <= o])
  }

  cv_fc <- as.data.table(readRDS(file.path(path_output, "cv", "cv_forecasts.rds")))[
    series == "TOTAL" & version == "std" & origin_date == as.Date("2016-12-01")]
  errors <- fread(file.path(path_output, "cv", "cv_errors.csv"))[series == "TOTAL" & version == "std" & h == 1 & used == TRUE]
  rot_cv <- fread(file.path(path_output, "cv", "cv_bai_ng_rotation.csv"))[
    series == "TOTAL" & version == "std" & as.Date(origin_date) == as.Date("2016-12-01")]
  cv_of <- function(m, kk = NULL) {
    d <- cv_fc[method == m]
    if (!is.null(kk)) d <- d[k == kk]
    d[order(h)]
  }

  ft <- fft$farmtreat(Z_g, y, pre, k_ft, TRUE)
  bw <- fbw$bai_wang(fbw$pca_bw(Z_d, k_divisions), y, pre, post)
  cv_ft <- cv_of("FarmTreat", k_ft); cv_bw <- cv_of("BaiWang_pre"); cv_ols <- cv_of("OLS_benchmark")
  cv_bn <- cv_of("BaiNg_reest")
  checks <- c(farmtreat_equals_cv = max(abs(ft$cf[post] - cv_ft$forecast)) < 1e-8,
              bai_wang_equals_cv  = max(abs(bw$monthly$counterfactual_pre - cv_bw$forecast)) < 1e-8,
              croatia_equals_cv   = max(abs(y[post] - cv_ft$actual)) < 1e-6,
              data_cut_dec2019    = nrow(Z_g) == e && nrow(Z_d) == e && length(y) == e)
  print(checks)
  stopifnot(all(checks))

  eff <- y[post] - ft$cf[post]
  cum <- cumsum(eff)
  B   <- fft$blocks(y[pre] - ft$cf[pre])
  Bc  <- t(apply(B, 1, cumsum))
  stopifnot(all(dim(B) == c(109, 36)))
  p_bl <- (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1)
  monthly <- data.table(series = "TOTAL", version = "std", method = "FarmTreat", month = dates[post], h = seq_len(T1),
                        observed = y[post], counterfactual = ft$cf[post], effect = eff,
                        band_low = eff - fft$q(B, 0.975), band_high = eff - fft$q(B, 0.025),
                        cumulated = cum, cum_band_low = cum - fft$q(Bc, 0.975),
                        cum_band_high = cum - fft$q(Bc, 0.025), cum_p_blocks = p_bl)

  errors_without <- function(m, kk = NULL) {
    d <- errors[method == m & as.Date(origin_date) != as.Date("2016-12-01")]
    if (!is.null(kk)) d <- d[k == kk]
    d$level_error
  }
  impact_test <- function(method, effect, err) {
    rmse <- sqrt(mean(err^2))
    data.table(method = method, quantity = "impact_jan2017", estimate = effect, rmse_cv_h1 = rmse,
               threshold = fbw$z95 * rmse, t = effect / rmse, n_cv_errors = length(err),
               p_value = (1 + sum(abs(err) >= abs(effect))) / (length(err) + 1), p_method = "empirical on the CV")
  }
  e_ft <- errors_without("FarmTreat", k_ft); e_bw <- errors_without("BaiWang_pre"); e_ols <- errors_without("OLS_benchmark")
  stopifnot(length(e_ft) == 60, length(e_bw) == 60, length(e_ols) == 60)
  imp <- rbind(impact_test("FarmTreat", eff[1], e_ft),
               impact_test("BaiWang_pre", y[post[1]] - bw$monthly$counterfactual_pre[1], e_bw),
               impact_test("OLS_benchmark", cv_ols$actual[1] - cv_ols$forecast[1], e_ols))

  se_bw <- sqrt(bw$average$v_reg + bw$average$v_f)
  rho2 <- rot_cv$cc2
  stopifnot(length(rho2) == 1)
  summary_tab <- rbind(
    imp,
    data.table(method = "FarmTreat", quantity = c("cumulated_dec2017", "cumulated_dec2019"), estimate = cum[c(12, 36)],
               band_low = monthly$cum_band_low[c(12, 36)], band_high = monthly$cum_band_high[c(12, 36)],
               p_value = p_bl[c(12, 36)], n_cv_errors = NA_integer_, p_method = "109 blocks of the fake pre period"),
    data.table(method = "FarmTreat", quantity = "average_effect_36m", estimate = cum[36] / T1,
               band_low = monthly$cum_band_low[36] / T1, band_high = monthly$cum_band_high[36] / T1,
               p_value = p_bl[36], p_method = "109 blocks of the fake pre period (cumulated / 36)"),
    data.table(method = "BaiWang_pre", quantity = "average_effect_36m", estimate = bw$average$estimate,
               band_low = bw$average$estimate - fbw$z95 * se_bw, band_high = bw$average$estimate + fbw$z95 * se_bw,
               p_value = 2 * pnorm(-abs(bw$average$estimate / se_bw)), p_method = "HAC"),
    data.table(method = "BaiNg_reest", quantity = c("impact_jan2017", "average_effect_36m"),
               estimate = c(cv_bn$actual[1] - cv_bn$forecast[1], mean(cv_bn$actual - cv_bn$forecast)),
               p_method = paste0("descriptive: rho2 = ", round(rho2, 3), " < 0.71")),
    fill = TRUE)
  # Reading: "no effect found" for each quantity
  summary_tab[, no_effect := NA_character_]
  summary_tab[quantity == "impact_jan2017" & !grepl("descriptive", p_method),
              no_effect := fifelse(abs(t) < fbw$z95 & p_value >= 0.05, "yes", "no")]
  summary_tab[grepl("cumulated", quantity) | (quantity == "average_effect_36m" & !grepl("descriptive", p_method)),
              no_effect := fifelse(grepl("blocks", p_method), fifelse(p_value >= 0.05, "yes", "no"),
                                   fifelse(band_low <= 0 & band_high >= 0, "yes", "no"))]
  # Actual estimates (post Jan 2023 - Dec 2025) next to the placebo
  actual_res <- fread(file.path(path_output, "estimation", "main_results.csv"))[series == "TOTAL"]
  ft_s <- fread(file.path(path_output, "estimation", "farmtreat_summary.csv"))[series == "TOTAL" & version == "std"]
  actual_of <- function(m, q) {
    q3 <- c(impact_jan2017 = "impact_jan2023", cumulated_dec2017 = "cumulated_dec2023",
            cumulated_dec2019 = "cumulated_dec2025", average_effect_36m = "average_effect_36m")[[q]]
    v <- actual_res[method == m & outcome == q3, effect]
    if (!length(v) && m == "FarmTreat") v <- ft_s[quantity == q3, estimate]
    if (length(v)) v[1] else NA_real_
  }
  summary_tab[, actual_estimate := mapply(actual_of, method, quantity)]
  setcolorder(summary_tab, c("method", "quantity", "estimate", "actual_estimate", "rmse_cv_h1", "threshold", "t",
                             "n_cv_errors", "p_value", "band_low", "band_high", "p_method", "no_effect"))
  print(summary_tab[, .(method, quantity, estimate, actual_estimate, t, p_value, no_effect)], digits = 3)
  fwrite(round6(copy(summary_tab)), file.path(out_dir, "placebo_time_summary.csv"))
  fwrite(round6(copy(monthly)), file.path(out_dir, "placebo_time_monthly.csv"))

  actual <- fread(file.path(path_output, "estimation", "farmtreat_monthly.csv"))[series == "TOTAL" & version == "std"][order(h)]
  blue <- "#2a78d6"; orange <- "#eb6834"; ink2 <- "#52514e"
  png(file.path(out_dir, "figures", "placebo_time.png"), width = 1500, height = 820, res = 160)
  par(mar = c(4.2, 4.5, 3, 1), col.axis = ink2, fg = ink2)
  yl <- range(monthly$cum_band_low, monthly$cum_band_high, actual$cum_band_low, actual$cum_band_high)
  plot(1:36, actual$cumulated, type = "n", ylim = yl, xlab = "months after (placebo) adoption",
       ylab = "percentage points", main = "FarmTreat, TOTAL: cumulated effect, true and placebo",
       adj = 0, font.main = 1, col.main = "#0b0b0b")
  polygon(c(1:36, 36:1), c(actual$cum_band_low, rev(actual$cum_band_high)), col = "#2a78d633", border = NA)
  polygon(c(1:36, 36:1), c(monthly$cum_band_low, rev(monthly$cum_band_high)), col = "#eb683433", border = NA)
  abline(h = 0, col = ink2)
  lines(1:36, actual$cumulated, col = blue, lwd = 2.4)
  lines(1:36, monthly$cumulated, col = orange, lwd = 2.4, lty = 2)
  legend("topleft", bty = "n", cex = 0.85, lwd = 2.4, lty = c(1, 2), col = c(blue, orange),
         legend = c("true: euro in January 2023 (95% band)", "placebo: January 2017 (95% band)"))
  invisible(dev.off())
}

# -----------------------------------------------------------------------------
# Placebo in space, FarmTreat (k = 14, standardised), TOTAL. Each of the 14
# donor countries that joined the EU before 2004 is treated in turn as if it
# had adopted the euro in January 2023: its TOTAL series deseasonalised with
# one set of pre-treatment monthly means; controls = the group panel of the
# main estimate without that country's series (Croatia is never a control).
# Statistic: RMSE of the post-treatment effects / RMSE of the pre-treatment
# residuals; rank of Croatia among the 15 units, p = (1 + #placebos with a
# ratio >= Croatia) / 15. Impact and cumulated effect are descriptive.
# Output: output/placebo/placebo_space_{summary,monthly}.csv, figures/placebo_space.png
# -----------------------------------------------------------------------------
step_placebo_space <- function() {
  out_dir <- file.path(path_output, "placebo")
  dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
  fft <- functions_of("step_farmtreat", "farmtreat")
  k_ft <- 14L
  ctrl  <- read_processed("controls_groups_std")
  bench <- read_processed("benchmark_TOTAL_raw")
  hr    <- read_processed("hr_deseasonalised")
  dates <- as.Date(ctrl$time)
  Z_all <- as.matrix(ctrl[, -1])
  country_col <- substr(colnames(Z_all), 1, 2)
  pre  <- which(dates <= last_pre)
  post <- which(dates >= treatment_date & dates <= sample_end)
  stopifnot(length(pre) == 216, length(post) == 36, all(placebo_countries %in% country_col), !any(country_col == "HR"))
  month <- as.integer(format(dates, "%m"))

  estimate_unit <- function(y, Z) {
    ft  <- fft$farmtreat(Z, y, pre, k_ft, TRUE)
    res <- y[pre] - ft$cf[pre]
    eff <- y[post] - ft$cf[post]
    list(eff = eff, rmse_pre = sqrt(mean(res^2)), rmse_post = sqrt(mean(eff^2)), n_lasso = length(ft$theta))
  }
  hr_est <- estimate_unit(hr$HR_TOTAL, Z_all)
  ft_m <- fread(file.path(path_output, "estimation", "farmtreat_monthly.csv"))[series == "TOTAL" & version == "std"][order(h)]
  stopifnot(max(abs(hr_est$eff - ft_m$effect)) < 1e-5)

  placebo <- lapply(placebo_countries, function(p) {
    yr <- bench[[paste0(p, "_TOTAL")]]
    y  <- yr
    for (m in 1:12) {
      sel <- month == m
      y[sel] <- yr[sel] - mean(yr[sel & seq_along(yr) %in% pre])
    }
    stopifnot(max(abs(tapply(y[pre], month[pre], mean))) < 1e-10)
    keep <- country_col != p
    stopifnot(sum(!keep) > 0, !any(country_col[keep] == p))
    c(list(country = p), estimate_unit(y, Z_all[, keep, drop = FALSE]))
  })

  row <- function(name, s) data.table(unit = name, rmse_pre = s$rmse_pre, rmse_post = s$rmse_post,
                                      ratio = s$rmse_post / s$rmse_pre, impact_jan2023 = s$eff[1],
                                      cumulated_dec2025 = sum(s$eff), n_lasso = s$n_lasso)
  summary_tab <- rbind(row("HR", hr_est), rbindlist(lapply(placebo, function(s) row(s$country, s))))
  summary_tab[, rank := frank(-ratio, ties.method = "min")]
  setorder(summary_tab, rank)
  p_hr <- (1 + sum(summary_tab[unit != "HR", ratio] >= summary_tab[unit == "HR", ratio])) / 15
  rank_hr <- summary_tab[unit == "HR", rank]
  summary_tab[, p_croatia := fifelse(unit == "HR", p_hr, NA_real_)]
  print(summary_tab, digits = 3)
  cat("Croatia: rank", rank_hr, "of 15; p =", round(p_hr, 3), "\n")

  monthly <- rbind(data.table(unit = "HR", month = dates[post], h = seq_along(post), effect = hr_est$eff),
                   rbindlist(lapply(placebo, function(s) data.table(unit = s$country, month = dates[post],
                                                                    h = seq_along(post), effect = s$eff))))
  monthly[, cumulated := cumsum(effect), by = unit]
  fwrite(round6(copy(summary_tab)), file.path(out_dir, "placebo_space_summary.csv"))
  fwrite(round6(copy(monthly)), file.path(out_dir, "placebo_space_monthly.csv"))

  blue <- "#2a78d6"; grey <- "#9a9993"; ink2 <- "#52514e"
  png(file.path(out_dir, "figures", "placebo_space.png"), width = 2000, height = 760, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1), col.axis = ink2, fg = ink2)
  plot(dates[post], monthly[unit == "HR", cumulated], type = "n", ylim = range(monthly$cumulated), xlab = "",
       ylab = "percentage points", main = "A. Cumulated effect: Croatia and 14 placebos", adj = 0,
       font.main = 1, col.main = "#0b0b0b")
  abline(h = 0, col = ink2)
  for (p in placebo_countries) lines(dates[post], monthly[unit == p, cumulated], col = grey, lwd = 1)
  lines(dates[post], monthly[unit == "HR", cumulated], col = blue, lwd = 2.6)
  legend("topleft", legend = c("Croatia", "placebo countries (EU before 2004)"), col = c(blue, grey),
         lwd = c(2.6, 1), bty = "n", cex = 0.85)
  ord <- summary_tab[order(ratio)]
  barplot(ord$ratio, horiz = TRUE, names.arg = ord$unit, las = 1, border = NA,
          col = ifelse(ord$unit == "HR", blue, grey), xlab = "RMSE post / RMSE pre",
          main = paste0("B. Post/pre RMSE ratio: Croatia ", rank_hr, " of 15"), adj = 0, font.main = 1,
          col.main = "#0b0b0b", cex.names = 0.8)
  invisible(dev.off())
}

# -----------------------------------------------------------------------------
# Placebo in space on the impact for restaurants and cafes (CP111), FarmTreat
# (k = 14, standardised), the same 14 countries and the same controls as the
# placebo for TOTAL. Croatia with the January 2017 impulse. Statistic:
# |impact in January 2023| / pre-treatment RMSE; rank of Croatia among 15.
# Output: output/placebo/placebo_space_cp111_summary.csv, figures/placebo_space_cp111.png
# -----------------------------------------------------------------------------
step_placebo_space_cp111 <- function() {
  out_dir <- file.path(path_output, "placebo")
  fft <- functions_of("step_farmtreat", "farmtreat")
  k_ft <- 14L
  ctrl <- read_processed("controls_groups_std")
  raw  <- read_processed("controls_groups_raw")
  hr   <- read_processed("hr_deseasonalised")
  cal  <- read_processed("calendar")
  dates <- as.Date(ctrl$time)
  Z_all <- as.matrix(ctrl[, -1])
  country_col <- substr(colnames(Z_all), 1, 2)
  pre  <- which(dates <= last_pre)
  post <- which(dates >= treatment_date & dates <= sample_end)
  stopifnot(all(paste0(placebo_countries, "_CP111") %in% names(raw)))
  month <- as.integer(format(dates, "%m"))
  vat17 <- cbind(vat17 = as.numeric(cal$impulse_CP111_2017 == 1))

  estimate_unit <- function(y, Z, D = NULL, pre_months = pre) {
    ft <- fft$farmtreat(Z, y, pre, k_ft, TRUE, D)
    list(impact = y[post[1]] - ft$cf[post[1]],
         rmse_pre = sqrt(mean((y[pre_months] - ft$cf[pre_months])^2)), n_lasso = length(ft$theta))
  }
  hr_est <- estimate_unit(hr$HR_CP111, Z_all, vat17, pre_months = setdiff(pre, which(vat17[, 1] == 1)))
  imp_main <- fread(file.path(path_output, "estimation", "farmtreat_summary.csv"))[
    series == "CP111" & version == "std" & quantity == "impact_jan2023", estimate]
  stopifnot(abs(hr_est$impact - imp_main) < 1e-5)

  placebo <- lapply(placebo_countries, function(p) {
    yr <- raw[[paste0(p, "_CP111")]]
    y  <- yr
    for (m in 1:12) {
      sel <- month == m
      y[sel] <- yr[sel] - mean(yr[sel & seq_along(yr) %in% pre])
    }
    stopifnot(max(abs(tapply(y[pre], month[pre], mean))) < 1e-10)
    keep <- country_col != p
    c(list(country = p), estimate_unit(y, Z_all[, keep, drop = FALSE]))
  })
  row <- function(name, s) data.table(unit = name, impact_jan2023 = s$impact, rmse_pre = s$rmse_pre,
                                      normalised_impact = abs(s$impact) / s$rmse_pre, n_lasso = s$n_lasso)
  summary_tab <- rbind(row("HR", hr_est), rbindlist(lapply(placebo, function(s) row(s$country, s))))
  summary_tab[, rank := frank(-normalised_impact, ties.method = "min")]
  setorder(summary_tab, rank)
  p_hr <- (1 + sum(summary_tab[unit != "HR", normalised_impact] >= summary_tab[unit == "HR", normalised_impact])) / 15
  rank_hr <- summary_tab[unit == "HR", rank]
  summary_tab[, p_croatia := fifelse(unit == "HR", p_hr, NA_real_)]
  print(summary_tab, digits = 3)
  fwrite(round6(copy(summary_tab)), file.path(out_dir, "placebo_space_cp111_summary.csv"))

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
}

run_step(step_placebo_time)
run_step(step_placebo_space)
run_step(step_placebo_space_cp111)
