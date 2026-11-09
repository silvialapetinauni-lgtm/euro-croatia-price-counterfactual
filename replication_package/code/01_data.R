# =============================================================================
# 01_data.R
# Data: download from Eurostat, transformations, factor diagnostics.
# Run from the root of the replication package:  Rscript code/01_data.R
# =============================================================================

source("code/00_setup.R")

# -----------------------------------------------------------------------------
# Download of the monthly HICP indices (Eurostat prc_hicp_minr, ECOICOP v2,
# 2025 = 100) for the EU27, Norway, Iceland and Switzerland, one country at a
# time. If data/raw/hicp_minr_I25.rds already exists it is re-used.
# Also counts the complete series at each ECOICOP level (N, n0, T0).
# Output: data/raw/hicp_minr_I25.rds, output/data/series_counts.csv
# -----------------------------------------------------------------------------
step_download <- function() {
  index_file <- file.path(path_raw, "hicp_minr_I25.rds")
  if (file.exists(index_file)) {
    hicp_raw <- readRDS(index_file)
    message("Indices already downloaded: ", nrow(hicp_raw), " rows")
  } else {
    if (!requireNamespace("hicp", quietly = TRUE)) install.packages("hicp", repos = "https://cloud.r-project.org")
    library(hicp)
    options(hicp.coicop.version = "ecoicop2.hicp", hicp.coicop.prefix = "CP",
            hicp.all.items.code = "TOTAL")
    countries <- c(eu27, extra_countries)
    pieces <- lapply(countries, function(g) {
      message("Downloading prc_hicp_minr for ", g)
      d <- tryCatch(hicp::data(id = "prc_hicp_minr", filters = list(unit = "I25", geo = g),
                               date.range = c("1996-01", "2025-12")),
                    error = function(e) { message("  error: ", conditionMessage(e)); NULL })
      Sys.sleep(1)
      d
    })
    empty <- countries[vapply(pieces, function(d) is.null(d) || nrow(d) == 0, logical(1))]
    if (length(empty) > 0)
      stop("No data for: ", paste(empty, collapse = ", "), ". Run the script again.")
    hicp_raw <- rbindlist(pieces, fill = TRUE)
    saveRDS(hicp_raw, index_file)
  }

  # Complete series (no missing month in Jan 2005 - Dec 2025) by ECOICOP level
  h <- copy(as.data.table(hicp_raw))
  h[, values := as.numeric(values)]
  if (!inherits(h$time, "Date")) h[, time := as.Date(paste0(time, "-01"))]
  h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]+$", coicop18)]
  h[, level := fcase(coicop18 == "TOTAL", "0_total", nchar(coicop18) == 4, "1_division",
                     nchar(coicop18) == 5, "2_group", nchar(coicop18) == 6, "3_class",
                     nchar(coicop18) == 7, "4_subclass", nchar(coicop18) == 8, "5_national_subclass")]
  stopifnot(nrow(h[, .N, by = .(geo, coicop18, time)][N > 1]) == 0)
  months <- seq(sample_start, sample_end, by = "month")
  T0 <- length(seq(sample_start, last_pre, by = "month"))
  complete <- h[time >= sample_start & time <= sample_end,
                .(complete = sum(!is.na(values)) == length(months)), by = .(geo, coicop18, level)]
  counts <- complete[, .(N_controls = sum(complete & geo %in% donor_countries),
                         N_controls_with_extra = sum(complete & geo %in% c(donor_countries, extra_countries)),
                         n0_croatian_items = sum(complete & geo == "HR")), by = level]
  counts[, `:=`(T0 = T0, N_over_T0 = round(N_controls / T0, 1))]
  setorder(counts, level)
  dir.create(file.path(path_output, "data"), recursive = TRUE, showWarnings = FALSE)
  fwrite(counts, file.path(path_output, "data", "series_counts.csv"))
  print(counts)
}

# -----------------------------------------------------------------------------
# Transformations.
#   1. monthly inflation 100 * Delta log P, Jan 2005 - Dec 2025 (252 months);
#   2. Croatia (TOTAL, CP111): monthly seasonal means in two blocks (2005-2012,
#      2013-2022), estimated on the pre-treatment period only; the post period
#      uses the second block; for CP111 January 2017 (VAT on restaurants raised
#      from 13% to 25%) is excluded from the January means;
#   3. controls (groups, divisions) and benchmark: one set of 12 monthly means
#      over the whole sample (the controls are not treated);
#   4. controls standardised (main version) or only centred (comparison).
# Output: data/processed/*.rds (wide format, one row per month)
# -----------------------------------------------------------------------------
step_transform <- function() {
  hr_ids <- c("HR_TOTAL", "HR_CP111")
  first_level <- as.Date("2004-12-01")
  expected <- c(groups = 1113, divisions = 325, benchmark_TOTAL = 25, benchmark_CP111 = 25)

  h <- as.data.table(readRDS(file.path(path_raw, "hicp_minr_I25.rds")))
  h[, values := as.numeric(values)]
  if (!inherits(h$time, "Date")) h[, time := as.Date(paste0(time, "-01"))]
  h <- h[geo %in% c(donor_countries, "HR") & time >= first_level & time <= sample_end]
  h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]{2,3}$", coicop18)]
  h[, id := paste(geo, coicop18, sep = "_")]
  level_months <- seq(first_level, sample_end, by = "month")

  # A series is kept if all 253 index levels are present and positive
  comp <- h[, .(n_ok = sum(!is.na(values)), n_nonpos = sum(!is.na(values) & values <= 0)),
            by = .(id, geo, coicop18)]
  comp[, complete := n_ok == length(level_months) & n_nonpos == 0]
  panel_def <- list(
    groups          = comp[geo %in% donor_countries & grepl("^CP[0-9]{3}$", coicop18)],
    divisions       = comp[geo %in% donor_countries & grepl("^CP[0-9]{2}$", coicop18)],
    benchmark_TOTAL = comp[geo %in% donor_countries & coicop18 == "TOTAL"],
    benchmark_CP111 = comp[geo %in% donor_countries & coicop18 == "CP111"])
  panels <- lapply(panel_def, function(d) sort(d[complete == TRUE, id]))
  stopifnot(sum(comp$id %in% hr_ids) == 2, all(comp[id %in% hr_ids, complete]))
  for (p in names(expected)) if (length(panels[[p]]) != expected[[p]])
    message("Note: panel ", p, " has ", length(panels[[p]]), " complete series (expected ", expected[[p]], ")")

  # 1. Monthly inflation
  all_ids <- unique(c(hr_ids, unlist(panels)))
  w <- dcast(h[id %in% all_ids], time ~ id, value.var = "values")
  setorder(w, time)
  stopifnot(identical(w$time, level_months))
  L <- as.matrix(w[, ..all_ids])
  infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
  dates <- w$time[-1]
  TT    <- nrow(infl)
  month <- as.integer(format(dates, "%m"))
  year  <- as.integer(format(dates, "%Y"))
  pre   <- dates <= last_pre
  block <- ifelse(year <= 2012, 1L, 2L)          # Croatian seasonal block (post -> 2)
  vat_2017 <- dates == as.Date("2017-01-01")

  # 2. Croatia: seasonal means in two blocks, pre-treatment months only
  hr_means <- function(y, s) {
    excl <- if (s == "HR_CP111") vat_2017 else rep(FALSE, TT)
    rbindlist(lapply(1:2, function(b) data.table(
      series = s, block = b, month = 1:12,
      mean = sapply(1:12, function(m) mean(y[pre & block == b & month == m & !excl])))))
  }
  hr_seasonal <- rbindlist(lapply(hr_ids, function(s) hr_means(infl[, s], s)))
  hr_raw <- infl[, hr_ids]
  hr_deseas <- hr_raw
  for (s in hr_ids) {
    mu <- hr_seasonal[series == s]
    hr_deseas[, s] <- hr_raw[, s] - mu$mean[match(paste(block, month), paste(mu$block, mu$month))]
  }

  # 3. Controls and benchmark: 12 monthly means over the whole sample
  deseasonalise <- function(X) {
    for (m in 1:12) {
      sel <- month == m
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    X
  }
  raw <- lapply(panels, function(ids) infl[, ids, drop = FALSE])
  deseas <- lapply(raw, deseasonalise)

  # 4. Standardisation of the controls only
  std <- lapply(deseas[c("groups", "divisions")], function(X)
    sweep(sweep(X, 2, colMeans(X)), 2, apply(X, 2, sd), "/"))

  wide <- function(X) data.table(time = dates, X)
  calendar <- data.table(time = dates, year = year, month = month, post = dates > last_pre,
                         hr_block = block, impulse_CP111_2017 = as.integer(vat_2017))
  files <- list(
    hr_inflation_raw         = wide(hr_raw),
    hr_deseasonalised        = wide(hr_deseas),
    hr_seasonal_means        = hr_seasonal,
    controls_groups_raw      = wide(raw$groups),
    controls_groups_nostd    = wide(deseas$groups),
    controls_groups_std      = wide(std$groups),
    controls_divisions_raw   = wide(raw$divisions),
    controls_divisions_nostd = wide(deseas$divisions),
    controls_divisions_std   = wide(std$divisions),
    benchmark_TOTAL_raw      = wide(raw$benchmark_TOTAL),
    benchmark_TOTAL_deseasonalised = wide(deseas$benchmark_TOTAL),
    benchmark_CP111_deseasonalised = wide(deseas$benchmark_CP111),
    calendar                 = calendar,
    series_list = rbindlist(lapply(names(panels), function(p) data.table(panel = p, series = panels[[p]]))))
  for (n in names(files)) saveRDS(files[[n]], file.path(path_processed, paste0(n, ".rds")))

  # Checks
  set.seed(1)
  placebo_means <- rbindlist(lapply(hr_ids, function(s) {
    y <- infl[, s]; y[!pre] <- rnorm(sum(!pre), sd = 10); hr_means(y, s) }))
  checks <- c(
    "252 months, 216 pre and 36 post"     = all(sapply(files[sapply(files, function(d) "time" %in% names(d))],
                                                   function(d) nrow(d) == 252 && sum(d$time <= last_pre) == 216)),
    "no missing values"                   = !any(sapply(files, anyNA)),
    "panel sizes as expected"             = all(sapply(names(expected), function(p) length(panels[[p]]) == expected[[p]])),
    "Croatian means unchanged with random post-treatment data" = identical(placebo_means$mean, hr_seasonal$mean),
    "standardised controls: mean 0, sd 1" = all(sapply(std, function(X)
      max(abs(colMeans(X))) < 1e-10 && max(abs(apply(X, 2, sd) - 1)) < 1e-10)))
  print(checks)
  stopifnot(all(checks))
}

# -----------------------------------------------------------------------------
# Factor structure of the controls (appendix), division and group panels,
# standardised and non-standardised:
#   1. scree plot and strength of the first five factors (R2 of each series on
#      each factor; number of series, countries and items loading on it);
#   2. correlation of the residuals after k = 2, 3, 4 factors, within and
#      between countries;
#   3. stability of the loadings: generalised correlation (Pelger and Xiong,
#      2022) between PCAs on 2005-2020 and 2021-2025 (reference: 2005-2012
#      against 2013-2020);
#   4. regime change (Ahn and Luciani, 2024): ratio of the first to the second
#      eigenvalue over rolling windows of 5 and 10 years.
# Output: output/data/factor_diagnostics/*.csv and figures/*.png
# -----------------------------------------------------------------------------
step_factor_diagnostics <- function() {
  out_dir <- file.path(path_output, "data", "factor_diagnostics")
  fig_dir <- file.path(out_dir, "figures")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  cal  <- read_processed("calendar")
  year <- cal$year
  panels   <- c(divisions = "divisions", groups = "groups")
  versions <- c(std = "standardised", nostd = "non-standardised")

  read_panel <- function(panel, v) {
    d <- read_processed(paste0("controls_", panel, "_", v))
    stopifnot(identical(d$time, cal$time))
    as.matrix(d[, -1])
  }
  prepare <- function(X, v) if (v == "std") scale(X) else scale(X, scale = FALSE)
  gen_corr <- function(L1, L2)
    sum(diag(solve(crossprod(L1), crossprod(L1, L2)) %*% solve(crossprod(L2), crossprod(L2, L1))))

  strength <- residuals <- stability <- regime <- eigen_tab <- list()
  for (panel in panels) for (v in names(versions)) {
    X  <- prepare(read_panel(panel, v), v)
    TT <- nrow(X)
    ids <- colnames(X)
    country <- sub("_.*", "", ids)
    item <- sub("^[A-Z]{2}_", "", ids)
    division <- substr(item, 1, 4)
    sv <- svd(X, nu = 10, nv = 10)
    ev <- sv$d^2
    key <- paste(panel, v)
    eigen_tab[[key]] <- data.table(panel = panel, version = versions[[v]], factor = 1:10,
                                   variance_share = ev[1:10] / sum(ev), ratio_next = ev[1:10] / ev[2:11])

    # 1. Strength: R2 of each series on factor j alone
    Fj <- sv$u[, 1:5] * sqrt(TT)
    r2 <- cor(Fj, X)^2
    strength[[key]] <- rbindlist(lapply(1:5, function(j) {
      r <- r2[j, ]; sel <- r > 0.05
      pc <- tapply(r, country, sum); pd <- tapply(r, division, sum)
      data.table(panel = panel, version = versions[[v]], factor = j, variance_share = ev[j] / sum(ev),
                 series_R2_above_005 = sum(sel), share_series = mean(sel),
                 countries = uniqueN(country[sel]), mean_R2 = mean(r),
                 top_country = names(which.max(pc)), top_country_share = max(pc) / sum(r),
                 top_division = names(which.max(pd)), top_division_share = max(pd) / sum(r))
    }))

    # 2. Residual correlation after k factors
    same_country  <- outer(country, country, "==")
    same_division <- outer(division, division, "==")
    residuals[[key]] <- rbindlist(lapply(2:4, function(k) {
      E <- X - sv$u[, 1:k] %*% diag(sv$d[1:k], nrow = k) %*% t(sv$v[, 1:k])
      C <- abs(cor(E)); diag(C) <- NA
      m <- function(sel) mean(C[sel], na.rm = TRUE)
      data.table(panel = panel, version = versions[[v]], k = k,
                 same_country = m(same_country), different_countries = m(!same_country),
                 same_country_same_division = if (panel == "groups") m(same_country & same_division) else NA_real_,
                 same_country_other_division = if (panel == "groups") m(same_country & !same_division) else NA_real_,
                 other_country_same_division = if (panel == "groups") m(!same_country & same_division) else NA_real_)
    }), fill = TRUE)

    # 3. Stability of the loadings
    Xr <- read_panel(panel, v)
    loadings <- function(rows, k) {
      s <- svd(prepare(Xr[rows, ], v), nu = 0, nv = k)
      s$v[, 1:k, drop = FALSE] %*% diag(s$d[1:k], nrow = k)
    }
    periods <- list("reference: 2005-2012 vs 2013-2020" = list(year <= 2012, year >= 2013 & year <= 2020),
                    "2005-2020 vs 2021-2025"            = list(year <= 2020, year >= 2021))
    stability[[key]] <- rbindlist(lapply(names(periods), function(p) rbindlist(lapply(1:5, function(k)
      data.table(panel = panel, version = versions[[v]], comparison = p, k = k,
                 generalised_correlation = gen_corr(loadings(periods[[p]][[1]], k),
                                                    loadings(periods[[p]][[2]], k)))))))

    # 4. Regime change: rolling windows of 60 and 120 months ending in month t
    regime[[key]] <- rbindlist(lapply(c(60, 120), function(w) rbindlist(lapply(w:TT, function(t) {
      e <- svd(prepare(Xr[(t - w + 1):t, ], v), nu = 0, nv = 0)$d^2
      data.table(panel = panel, version = versions[[v]], window_years = w / 12,
                 window_end = cal$time[t], ratio_ev1_ev2 = e[1] / e[2], share_ev1 = e[1] / sum(e))
    }))))
  }
  strength  <- rbindlist(strength);  residuals <- rbindlist(residuals)
  regime    <- rbindlist(regime);    eigen_tab <- rbindlist(eigen_tab)
  stability <- rbindlist(stability)[, share_of_k := generalised_correlation / k]
  regime_summary <- regime[, .(mean_to_2020 = mean(ratio_ev1_ev2[window_end < as.Date("2021-01-01")]),
                               mean_from_2021 = mean(ratio_ev1_ev2[window_end >= as.Date("2021-01-01")]),
                               maximum = max(ratio_ev1_ev2),
                               month_of_maximum = window_end[which.max(ratio_ev1_ev2)],
                               value_dec_2025 = ratio_ev1_ev2[.N]),
                           by = .(panel, version, window_years)]

  png(file.path(fig_dir, "scree_plot.png"), width = 1600, height = 650, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
  for (pn in panels) {
    a <- eigen_tab[panel == pn]
    plot(1:10, 100 * a[version == "standardised", variance_share], type = "b", pch = 16, col = "#1f5fa8",
         ylim = c(0, 100 * max(a$variance_share)), xlab = "component", ylab = "variance explained (%)",
         main = if (pn == "groups") "Groups" else "Divisions")
    lines(1:10, 100 * a[version == "non-standardised", variance_share], type = "b", pch = 17, col = "#c0392b")
    legend("topright", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"),
           pch = c(16, 17), lty = 1, bty = "n")
  }
  invisible(dev.off())

  png(file.path(fig_dir, "eigenvalue_ratio.png"), width = 1600, height = 1100, res = 160)
  par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
  for (pn in panels) for (vn in versions) {
    r <- regime[panel == pn & version == vn]
    plot(r[window_years == 5, window_end], r[window_years == 5, ratio_ev1_ev2], type = "l",
         col = "#1f5fa8", lwd = 1.5, ylim = range(r$ratio_ev1_ev2), xlab = "end of window",
         ylab = "eigenvalue 1 / eigenvalue 2",
         main = paste(if (pn == "groups") "Groups" else "Divisions", "-", vn))
    lines(r[window_years == 10, window_end], r[window_years == 10, ratio_ev1_ev2], col = "#c0392b", lwd = 1.5)
    abline(v = as.Date("2021-01-01"), lty = 2, col = "grey40")
    legend("topleft", c("5-year window", "10-year window"), col = c("#1f5fa8", "#c0392b"), lwd = 1.5, bty = "n")
  }
  invisible(dev.off())

  fwrite(eigen_tab, file.path(out_dir, "eigenvalues.csv"))
  fwrite(strength,  file.path(out_dir, "factor_strength.csv"))
  fwrite(residuals, file.path(out_dir, "residual_correlation.csv"))
  fwrite(stability, file.path(out_dir, "loading_stability.csv"))
  fwrite(regime,    file.path(out_dir, "eigenvalue_ratio_rolling.csv"))
  fwrite(regime_summary, file.path(out_dir, "eigenvalue_ratio_summary.csv"))
}

run_step(step_download)
run_step(step_transform)
run_step(step_factor_diagnostics)
