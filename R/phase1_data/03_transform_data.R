# =====================================================================
# 03_transform_data.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Data transformations as set out in the design document (v2.11, sections
# "Transformations and seasonality" and "Standardisation"). Data only:
# no PCA, diagnostics, CV or estimation.
#
#   1. monthly changes 100 * Delta log P (Jan 2005 - Dec 2025, 252 months)
#   2. HR_TOTAL and HR_CP111: two-block seasonal means (2005-2012,
#      2013-2022) estimated on the pre-treatment period only; the post period
#      uses block 2; for CP111, January 2017 (VAT change for restaurants) is
#      excluded from the January mean
#   3. controls (groups, divisions) and benchmark: a single set of 12 means
#      over the whole 2005-2025 sample
#   4. standardisation of the controls only (std and nostd versions)
#
# Input:  data/raw/hicp_minr_I25.rds
# Output: data/processed/*.rds and *.csv (wide format, one row per month),
#         in the subfolders croatia/, controls_groups/, controls_divisions/,
#         benchmark/, support/
# First time: install.packages("data.table")
# Run from the repository root.
# =====================================================================

library(data.table)

out_dir <- "data/processed"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# --- Parameters (as in 01_download_hicp.R and 05_cv_...) --------------
eu27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
           "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
donor <- setdiff(eu27, c("HR", "BG"))          # 25 control countries
id_hr <- c("HR_TOTAL", "HR_CP111")
dec04     <- as.Date("2004-12-01")             # first level
end_pre   <- as.Date("2022-12-01")
end_post  <- as.Date("2025-12-01")
expected  <- c(groups = 1113, divisions = 325, benchmark_TOTAL = 25, benchmark_CP111 = 25)

# --- Reading and completeness -----------------------------------------
h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
h[, values := as.numeric(values)]
h[, time := as.Date(paste0(time, "-01"))]
h <- h[geo %in% c(donor, "HR") & time >= dec04 & time <= end_post]
h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]{2,3}$", coicop18)]
h[, id := paste(geo, coicop18, sep = "_")]
level_months <- seq(dec04, end_post, by = "month")

# Completeness for each country x item pair: all 253 levels present and positive
comp <- h[, .(n_ok  = sum(!is.na(values)),
              n_neg = sum(!is.na(values) & values <= 0)),
          by = .(id, geo, coicop18)]
comp[, complete := n_ok == length(level_months) & n_neg == 0]
comp[, reason := fifelse(n_ok < length(level_months),
                         paste0(length(level_months) - n_ok, " missing months out of ", length(level_months)),
                         fifelse(n_neg > 0, paste0(n_neg, " non-positive values"), ""))]

# Panels: one ECOICOP level at a time, control countries only
panel_def <- list(
  groups          = comp[geo %in% donor & grepl("^CP[0-9]{3}$", coicop18)],
  divisions       = comp[geo %in% donor & grepl("^CP[0-9]{2}$", coicop18)],
  benchmark_TOTAL = comp[geo %in% donor & coicop18 == "TOTAL"],
  benchmark_CP111 = comp[geo %in% donor & coicop18 == "CP111"])
panels <- lapply(panel_def, function(d) sort(d[complete == TRUE, id]))

if (!all(comp[id %in% id_hr, complete]) || sum(comp$id %in% id_hr) != 2)
  stop("The Croatian series HR_TOTAL / HR_CP111 are not complete")

for (p in names(expected)) if (length(panels[[p]]) != expected[[p]])
  message("WARNING: panel ", p, ": found ", length(panels[[p]]),
          " complete series, expected ", expected[[p]])

# --- 1. Monthly changes -----------------------------------------------
all_ids <- unique(c(id_hr, unlist(panels)))
w <- dcast(h[id %in% all_ids], time ~ id, value.var = "values")
setorder(w, time)
stopifnot(identical(w$time, level_months))
L <- as.matrix(w[, ..all_ids])
infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
dates <- w$time[-1]
TT    <- nrow(infl)
month <- as.integer(format(dates, "%m"))
year  <- as.integer(format(dates, "%Y"))
pre   <- dates <= end_pre
block <- ifelse(year <= 2012, 1L, 2L)         # Croatian block (post -> 2)
vat_t <- dates == as.Date("2017-01-01")

# --- 2. Croatia: two-block seasonal means, pre-treatment only ---------
# Returns the 24 means (series, block, month); 'y' is the raw series
hr_means <- function(y, s) {
  excl <- if (s == "HR_CP111") vat_t else rep(FALSE, TT)
  rbindlist(lapply(1:2, function(b) data.table(
    series = s, block = b, month = 1:12,
    mean = sapply(1:12, function(m) mean(y[pre & block == b & month == m & !excl])))))
}
hr_seas_means <- rbindlist(lapply(id_hr, function(s) hr_means(infl[, s], s)))

# Each month subtracts the mean of its calendar month and of its block
hr_raw    <- infl[, id_hr]
hr_deseas <- hr_raw
for (s in id_hr) {
  mu <- hr_seas_means[series == s]
  hr_deseas[, s] <- hr_raw[, s] - mu$mean[match(paste(block, month), paste(mu$block, mu$month))]
}

# --- 3. Controls and benchmark: 12 means over the whole sample --------
deseas_full <- function(X) {
  for (m in 1:12) {
    sel <- month == m
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
raw    <- lapply(panels, function(ids) infl[, ids, drop = FALSE])
deseas <- lapply(raw, deseas_full)

# --- 4. Standardisation: controls only --------------------------------
std <- list(); sd_tab <- list()
for (p in c("groups", "divisions")) {
  X  <- deseas[[p]]
  mu <- colMeans(X)
  sg <- apply(X, 2, sd)
  std[[p]] <- sweep(sweep(X, 2, mu), 2, sg, "/")
  sd_tab[[p]] <- data.table(panel = p, series = colnames(X), mean = mu, sd = sg)
}
sd_tab <- rbindlist(sd_tab)

# --- Saving -------------------------------------------------------------
wide <- function(X) data.table(time = dates, X)
# Each file goes into the subfolder of its group (see data/processed/README.md)
subfolder <- function(name) fcase(startsWith(name, "hr_"),                 "croatia",
                                  startsWith(name, "controls_groups"),     "controls_groups",
                                  startsWith(name, "controls_divisions"),  "controls_divisions",
                                  startsWith(name, "benchmark_"),          "benchmark",
                                  default = "support")
save_both <- function(d, name) {
  dir_f <- file.path(out_dir, subfolder(name))
  dir.create(dir_f, showWarnings = FALSE)
  saveRDS(d, file.path(dir_f, paste0(name, ".rds")))
  fwrite(d, file.path(dir_f, paste0(name, ".csv")))
}

calendar <- data.table(time = dates, year = year, month = month,
                       post = dates > end_pre, block_hr = block,
                       impulse_CP111_2017 = as.integer(vat_t))

series_list <- rbindlist(lapply(names(panels), function(p)
  data.table(panel = p, series = panels[[p]])))
dropped <- rbindlist(lapply(names(panel_def), function(p)
  panel_def[[p]][complete == FALSE, .(panel = p, series = id, reason)]))
setorder(dropped, panel, series)

files_out <- list(
  hr_raw_inflation                 = wide(hr_raw),
  hr_deseas_2blocks                = wide(hr_deseas),
  hr_seasonal_means_2blocks        = hr_seas_means,
  controls_groups_deseas_nostd     = wide(deseas$groups),
  controls_groups_deseas_std       = wide(std$groups),
  controls_divisions_deseas_nostd  = wide(deseas$divisions),
  controls_divisions_deseas_std    = wide(std$divisions),
  controls_groups_raw_inflation    = wide(raw$groups),
  controls_divisions_raw_inflation = wide(raw$divisions),
  benchmark_TOTAL_deseas           = wide(deseas$benchmark_TOTAL),
  # TOTAL of the 25 countries, not deseasonalised: for the placebo in space (design document, Sec. 5)
  benchmark_TOTAL_raw_inflation    = wide(raw$benchmark_TOTAL),
  benchmark_CP111_deseas           = wide(deseas$benchmark_CP111),
  calendar                         = calendar,
  control_standard_deviations      = sd_tab,
  series_list                      = series_list,
  series_dropped                   = dropped)
for (n in names(files_out)) save_both(files_out[[n]], n)

# The READMEs of data/processed/ and its subfolders are written by hand:
# update them if a file changes.
n_p <- sapply(panels, length)
cat("Run on", format(Sys.Date(), "%d/%m/%Y"), "\n",
    file = file.path(out_dir, "support", "run_date.txt"))

# --- Final checks -------------------------------------------------------
check <- function(name, ok) cat(sprintf("[%s] %s\n", if (isTRUE(ok)) "OK" else "NO", name))
cat("\n===== CHECKS =====\n")

# 1. Rows and NAs
wide_files <- names(files_out)[sapply(files_out, function(d) "time" %in% names(d))]
rows_ok <- all(sapply(files_out[wide_files], function(d)
  nrow(d) == 252 && sum(d$time <= end_pre) == 216 && sum(d$time > end_pre) == 36))
check(sprintf("1a. 252 months (216 pre, 36 post) in %d wide files", length(wide_files)), rows_ok)
check("1b. no NA in any file", !any(sapply(files_out, anyNA)))

# 2. Counts
for (p in names(expected))
  check(sprintf("2. %s: %d series (expected %d)", p, n_p[[p]], expected[[p]]), n_p[[p]] == expected[[p]])
cat("   dropped series by panel:\n"); print(dropped[, .N, by = panel])

# 3. Firewall: post replaced with random numbers -> identical means
set.seed(1)
fw <- rbindlist(lapply(id_hr, function(s) {
  y <- infl[, s]; y[!pre] <- rnorm(sum(!pre), sd = 10); hr_means(y, s) }))
check(sprintf("3. firewall: Croatian means unchanged with a random post period (max diff = %g)",
              max(abs(fw$mean - hr_seas_means$mean))), identical(fw$mean, hr_seas_means$mean))

# 4. January 2017 excluded from the CP111 mean
y111 <- infl[, "HR_CP111"]
with_17    <- mean(y111[pre & block == 2 & month == 1])
without_17 <- hr_seas_means[series == "HR_CP111" & block == 2 & month == 1, mean]
cat(sprintf("   HR_CP111, January block 2: without 2017 = %.4f, with 2017 = %.4f\n", without_17, with_17))
check("4. January 2017 excluded (means differ)", !isTRUE(all.equal(without_17, with_17)))
check("4b. January 2017 stays in the deseasonalised series",
      !is.na(hr_deseas[vat_t, "HR_CP111"]) && hr_deseas[vat_t, "HR_CP111"] != hr_raw[vat_t, "HR_CP111"])

# 5. Means and sd
for (p in c("groups", "divisions")) {
  check(sprintf("5. %s std: mean ~0 (max |m| = %.1e), sd ~1 (max |sd-1| = %.1e)", p,
                max(abs(colMeans(std[[p]]))), max(abs(apply(std[[p]], 2, sd) - 1))),
        max(abs(colMeans(std[[p]]))) < 1e-10 && max(abs(apply(std[[p]], 2, sd) - 1)) < 1e-10)
  check(sprintf("5. %s nostd: mean ~0 (max |m| = %.1e)", p, max(abs(colMeans(deseas[[p]])))),
        max(abs(colMeans(deseas[[p]]))) < 1e-10)
}

# 6. Same columns in the same order
for (p in c("groups", "divisions"))
  check(sprintf("6. %s: columns std = nostd = raw, same order", p),
        identical(names(files_out[[paste0("controls_", p, "_deseas_std")]]),
                  names(files_out[[paste0("controls_", p, "_deseas_nostd")]])) &&
        identical(names(files_out[[paste0("controls_", p, "_deseas_std")]]),
                  names(files_out[[paste0("controls_", p, "_raw_inflation")]])))

# 6b. Raw benchmark TOTAL: same columns as the deseasonalised one, and deseasonalising it reproduces it
check("6b. benchmark_TOTAL_raw_inflation: same columns as benchmark_TOTAL_deseas and deseas(raw) = deseas",
      identical(names(files_out$benchmark_TOTAL_raw_inflation), names(files_out$benchmark_TOTAL_deseas)) &&
      isTRUE(all.equal(deseas_full(raw$benchmark_TOTAL), deseas$benchmark_TOTAL)))

# 7. Croatian seasonal means
cat("\n7. Croatian seasonal means (percentage points):\n")
print(dcast(hr_seas_means, month ~ series + block, value.var = "mean"), digits = 3)
jan <- hr_seas_means[series == "HR_TOTAL" & month == 1, mean]
check(sprintf("7. HR_TOTAL January: block 1 = %.3f, block 2 = %.3f (expected + / -)", jan[1], jan[2]),
      jan[1] > 0 && jan[2] < 0)
