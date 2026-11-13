# =============================================================================
# 01_data.R
# Setup, data and transformations.
# =============================================================================

library(data.table)
library(glmnet)

dir.create("output/tables",  recursive = TRUE, showWarnings = FALSE)
dir.create("output/figures", recursive = TRUE, showWarnings = FALSE)

# --- Parameters ---------------------------------------------------------------------
eu27 <- c("AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HR",
          "HU", "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK")
donors <- setdiff(eu27, c("HR", "BG"))       # Croatia is treated; Bulgaria adopted the euro in 2026
last_pre    <- as.Date("2022-12-01")         # pre-treatment: Jan 2005 - Dec 2022 (216 months)
first_post  <- as.Date("2023-01-01")         # post-treatment: Jan 2023 - Dec 2025 (36 months)
sample_end  <- as.Date("2025-12-01")
cv_window   <- 120                           # rolling CV: first estimation window (months)
horizon     <- 36                            # rolling CV: forecast horizon (months)
k_max       <- 40                            # PCR and FarmTreat: k = 1, ..., 40
k_div       <- 2                             # Bai-Wang and Bai-Ng (division panel)

# --- Download -------------------------------------------------------------------------
# Eurostat prc_hicp_minr: monthly HICP, ECOICOP version 2, index 2025 = 100.
# The file in data/raw is re-used; delete it to download the data again.
raw_file <- "data/raw/hicp_minr_I25.rds"
if (!file.exists(raw_file)) {
  if (!requireNamespace("hicp", quietly = TRUE)) install.packages("hicp", repos = "https://cloud.r-project.org")
  options(hicp.coicop.version = "ecoicop2.hicp", hicp.coicop.prefix = "CP", hicp.all.items.code = "TOTAL")
  dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
  hicp_raw <- rbindlist(lapply(c(eu27, "NO", "IS", "CH"), function(g) {
    Sys.sleep(1)
    hicp::data(id = "prc_hicp_minr", filters = list(unit = "I25", geo = g), date.range = c("1996-01", "2025-12"))
  }), fill = TRUE)
  saveRDS(hicp_raw, raw_file)
}
h <- as.data.table(readRDS(raw_file))
h[, values := as.numeric(values)]
if (!inherits(h$time, "Date")) h[, time := as.Date(paste0(time, "-01"))]
h <- h[geo %in% c(donors, "HR") & time >= as.Date("2004-12-01") & time <= sample_end]
h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]{2,3}$", coicop18)]
h[, id := paste(geo, coicop18, sep = "_")]

# --- Panels ---------------------------------------------------------------------------
# A series is kept if all 253 index levels (Dec 2004 - Dec 2025) are present and positive.
complete <- h[, .(ok = sum(!is.na(values) & values > 0) == 253), by = .(id, geo, coicop18)][ok == TRUE]
panels <- list(
  groups    = sort(complete[geo %in% donors & grepl("^CP[0-9]{3}$", coicop18), id]),
  divisions = sort(complete[geo %in% donors & grepl("^CP[0-9]{2}$", coicop18), id]),
  TOTAL     = sort(complete[geo %in% donors & coicop18 == "TOTAL", id]),
  CP111     = sort(complete[geo %in% donors & coicop18 == "CP111", id]))
stopifnot(lengths(panels) == c(1113, 325, 25, 25), c("HR_TOTAL", "HR_CP111") %in% complete$id)
cat("Control series: groups", length(panels$groups), "- divisions", length(panels$divisions), "\n")

# --- Monthly inflation: 100 * Delta log P, Jan 2005 - Dec 2025 -------------------------------
w <- dcast(h[id %in% c("HR_TOTAL", "HR_CP111", unlist(panels))], time ~ id, value.var = "values")
setorder(w, time)
P <- as.matrix(w[, -1])
infl <- 100 * (log(P[-1, ]) - log(P[-nrow(P), ]))
dates <- w$time[-1]
month <- as.integer(format(dates, "%m"))
year  <- as.integer(format(dates, "%Y"))
pre   <- which(dates <= last_pre)
post  <- which(dates >= first_post)
vat17 <- dates == as.Date("2017-01-01")        # VAT on restaurants raised from 13% to 25%
stopifnot(length(dates) == 252, length(pre) == 216, length(post) == 36)

# Controls and benchmark: 12 monthly means over the whole sample (the controls are not treated)
deseasonalise <- function(X) {
  for (m in 1:12) X[month == m, ] <- sweep(X[month == m, , drop = FALSE], 2, colMeans(X[month == m, , drop = FALSE]))
  X
}
ctrl_raw <- lapply(panels[c("groups", "divisions")], function(ids) infl[, ids])
ctrl <- lapply(ctrl_raw, function(X) {
  X <- deseasonalise(X)
  list(std = scale(X), nostd = scale(X, scale = FALSE))   # standardised (main) or only centred
})
bench_raw <- infl[, panels$TOTAL]
bench <- list(TOTAL = deseasonalise(infl[, panels$TOTAL]), CP111 = deseasonalise(infl[, panels$CP111]))

# Croatia: monthly seasonal means in two blocks (2005-2012, 2013-2022), estimated on the
# pre-treatment months only; the post period uses the second block. For CP111, January
# 2017 is excluded from the January means.
block <- ifelse(year <= 2012, 1L, 2L)
hr_raw <- infl[, c("HR_TOTAL", "HR_CP111")]
colnames(hr_raw) <- c("TOTAL", "CP111")
hr <- hr_raw
for (s in colnames(hr)) {
  use <- dates <= last_pre & !(s == "CP111" & vat17)
  for (b in 1:2) for (m in 1:12) {
    sel <- block == b & month == m
    hr[sel, s] <- hr_raw[sel, s] - mean(hr_raw[sel & use, s])
  }
}

# --- Factor structure of the controls (appendix) ------------------------------------------------
scree <- rbindlist(lapply(names(ctrl), function(p) rbindlist(lapply(c("std", "nostd"), function(v) {
  ev <- svd(ctrl[[p]][[v]], nu = 0, nv = 0)$d^2
  data.table(panel = p, version = v, factor = 1:10, variance_share = ev[1:10] / sum(ev))
}))))
cat("\nVariance explained by the first five factors (%):\n")
print(dcast(scree[factor <= 5, .(panel, version, factor, share = round(100 * variance_share, 1))],
            panel + version ~ factor, value.var = "share"))

# Ratio of the first two eigenvalues over rolling windows of 5 and 10 years
ctrl_deseas <- lapply(ctrl_raw, deseasonalise)
eig_ratio <- rbindlist(lapply(names(ctrl), function(p) rbindlist(lapply(c("std", "nostd"), function(v)
  rbindlist(lapply(c(60, 120), function(win) rbindlist(lapply(win:252, function(t) {
    X <- ctrl_deseas[[p]][(t - win + 1):t, ]
    e <- svd(if (v == "std") scale(X) else scale(X, scale = FALSE), nu = 0, nv = 0)$d^2
    data.table(panel = p, version = v, window = win / 12, end = dates[t], ratio = e[1] / e[2])
  }))))))))

png("output/figures/scree_plot.png", width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (p in c("divisions", "groups")) {
  a <- scree[panel == p]
  plot(1:10, 100 * a[version == "std", variance_share], type = "b", pch = 16, col = "#1f5fa8",
       ylim = c(0, 100 * max(a$variance_share)), xlab = "component", ylab = "variance explained (%)",
       main = if (p == "groups") "Groups" else "Divisions")
  lines(1:10, 100 * a[version == "nostd", variance_share], type = "b", pch = 17, col = "#c0392b")
  legend("topright", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"), pch = c(16, 17),
         lty = 1, bty = "n")
}
invisible(dev.off())

png("output/figures/eigenvalue_ratio.png", width = 1600, height = 1100, res = 160)
par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
for (p in c("divisions", "groups")) for (v in c("std", "nostd")) {
  r <- eig_ratio[panel == p & version == v]
  plot(r[window == 5, end], r[window == 5, ratio], type = "l", col = "#1f5fa8", lwd = 1.5, ylim = range(r$ratio),
       xlab = "end of window", ylab = "eigenvalue 1 / eigenvalue 2",
       main = paste(if (p == "groups") "Groups" else "Divisions", "-",
                    if (v == "std") "standardised" else "non-standardised"))
  lines(r[window == 10, end], r[window == 10, ratio], col = "#c0392b", lwd = 1.5)
  abline(v = as.Date("2021-01-01"), lty = 2, col = "grey40")
  legend("topleft", c("5-year window", "10-year window"), col = c("#1f5fa8", "#c0392b"), lwd = 1.5, bty = "n")
}
invisible(dev.off())
