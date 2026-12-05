# =====================================================================
# 01_download_hicp.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# What it does:
#   1. downloads the monthly HICP indices (Eurostat, ECOICOP v2, 2025 = 100)
#      for the EU countries + Norway, Iceland, Switzerland
#   2. downloads the item weights (per mille, annual)
#   3. counts how many complete series there are at each COICOP level
#      -> these are N (controls), n0 (Croatian items) and T0 in the design document
#
# Output (folder data/raw/):
#   hicp_minr_I25.rds   raw monthly indices
#   hicp_iw.rds         item weights
#   counts.csv          N, n0, T0 by COICOP level
#
# First time: install.packages(c("hicp", "data.table"))
# Run from the repository root.
# =====================================================================

library(hicp)
library(data.table)

options(hicp.coicop.version = "ecoicop2.hicp",  # classification in use since February 2026
        hicp.coicop.prefix  = "CP",
        hicp.all.items.code = "TOTAL")

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

# --- Countries -------------------------------------------------------
# EU27 (note: in Eurostat Greece is "EL", not "GR")
eu27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
           "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
extra <- c("NO","IS","CH")              # robustness only
countries <- c(eu27, extra)

# Main donor pool: EU without Croatia (treated) and Bulgaria (euro since 2026)
donor <- setdiff(eu27, c("HR", "BG"))

# Download one country at a time: smaller requests, and if one fails we see which.
download_by_country <- function(id, filters, date.range) {
  pieces <- lapply(countries, function(g) {
    message("Downloading ", id, " for ", g, " ...")
    d <- tryCatch(
      hicp::data(id = id, filters = c(filters, list(geo = g)), date.range = date.range),
      error = function(e) { message("  error: ", conditionMessage(e)); NULL }
    )
    Sys.sleep(1)  # pause so as not to overload the Eurostat API
    d
  })
  empty <- countries[vapply(pieces, function(d) is.null(d) || nrow(d) == 0, logical(1))]
  list(data = rbindlist(pieces, fill = TRUE), empty = empty)
}

# --- 1. Monthly indices ----------------------------------------------
# If the file already exists (earlier download) it is simply reloaded.
# To force a new download, delete data/raw/hicp_minr_I25.rds.
file_indices <- "data/raw/hicp_minr_I25.rds"

if (file.exists(file_indices)) {
  hicp_raw <- readRDS(file_indices)
  message("Indices already downloaded: loaded from file (", nrow(hicp_raw), " rows)")
} else {
  res <- download_by_country("prc_hicp_minr", list(unit = "I25"), c("1996-01", "2025-12"))
  # Do not save an incomplete file: it would later be reloaded without anyone noticing.
  if (length(res$empty) > 0)
    stop("No indices for: ", paste(res$empty, collapse = ", "),
         ". Run the script again (the file was not saved).")
  hicp_raw <- res$data
  saveRDS(hicp_raw, file_indices)
  message("Indices saved: ", nrow(hicp_raw), " rows")
}

# --- 2. Item weights -------------------------------------------------
# A request with all countries together returned 404: one country at a time,
# from 2005 (start of our sample).
file_weights <- "data/raw/hicp_iw.rds"

if (file.exists(file_weights)) {
  weights_raw <- readRDS(file_weights)
  message("Weights already downloaded: loaded from file (", nrow(weights_raw), " rows)")
} else {
  res <- download_by_country("prc_hicp_iw", list(), c("2005", "2025"))
  if (length(res$empty) > 0)
    message("WARNING: no weights for ", paste(res$empty, collapse = ", "),
            " (datafilters(id = \"prc_hicp_iw\") lists the allowed filters)")
  weights_raw <- res$data
  saveRDS(weights_raw, file_weights)
  message("Weights saved: ", nrow(weights_raw), " rows")
}

# --- 3. Counts used to choose the COICOP level -----------------------
h <- copy(hicp_raw)
h[, values := as.numeric(values)]
if (!inherits(h$time, "Date")) h[, time := as.Date(paste0(time, "-01"))]  # "2005-01" -> date

# Only the all-items index and the COICOP items; special aggregates (FOOD, NRG, ...) are dropped
h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]+$", coicop18)]
h[, level := fcase(coicop18 == "TOTAL",  "0_total",
                   nchar(coicop18) == 4, "1_division",          # CP01
                   nchar(coicop18) == 5, "2_group",             # CP011
                   nchar(coicop18) == 6, "3_class",             # CP0111
                   nchar(coicop18) == 7, "4_subclass",          # CP01111
                   nchar(coicop18) == 8, "5_national_subclass")]  # CP011131

# One row per country-item-month: duplicates would mean a wrong filter
dup <- h[, .N, by = .(geo, coicop18, time)][N > 1]
if (nrow(dup) > 0) stop("Duplicate rows per country-item-month: check the filters")

# Since when do the Croatian series exist? If after 2005, move 'start'.
first_hr <- h[geo == "HR" & !is.na(values),
              .(first_observation = min(time), last = max(time), items = uniqueN(coicop18)),
              by = level]
setorder(first_hr, level)
print(first_hr)

start     <- as.Date("2005-01-01")
end_pre   <- as.Date("2022-12-01")  # last month before the euro
end_post  <- as.Date("2025-12-01")  # Bulgaria in the euro from 2026
months    <- seq(start, end_post, by = "month")
T0        <- length(seq(start, end_pre, by = "month"))

# A series is "complete" if it has no missing months between start and end_post
completeness <- h[time >= start & time <= end_post,
                  .(n_ok = sum(!is.na(values))), by = .(geo, coicop18, level)]
completeness[, complete := n_ok == length(months)]
completeness[, almost   := n_ok >= length(months) - 6]  # at most 6 missing months

counts <- completeness[, .(
    N_controls            = sum(complete & geo %in% donor),
    N_controls_with_extra = sum(complete & geo %in% c(donor, extra)),  # + NO, IS, CH
    n0_croatian_items     = sum(complete & geo == "HR"),
    N_controls_almost     = sum(almost & geo %in% donor)),
  by = level]
counts[, T0 := T0]
counts[, N_over_T0 := round(N_controls / T0, 1)]
setorder(counts, level)
print(counts)
fwrite(counts, "data/raw/counts.csv")

# Countries with few complete series at the group level (possible coverage problems)
print(completeness[level == "2_group", .(complete_groups = sum(complete), groups = .N),
                   by = geo][order(complete_groups)])

# Weight coverage: available years by country
if (nrow(weights_raw) > 0)
  print(weights_raw[, .(first_year = min(time), last_year = max(time), items = uniqueN(coicop18)),
                    by = geo][order(first_year)])
