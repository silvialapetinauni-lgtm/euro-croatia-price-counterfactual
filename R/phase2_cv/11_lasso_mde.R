# =====================================================================
# 11_lasso_mde.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 2, step 2.6 of the outline, with the k chosen in step 2.5 (script 10:
# k = 14 in the std version, k = 21 in the nostd one, for PCR and FarmTreat).
#
#   1. FarmTreat lasso (TOTAL and CP111, std and nostd, at the chosen k):
#      - in how many of the 61 origins it selects at least one series;
#      - which series and how often, with a readable name (country + ECOICOP v2
#        group);
#      - how far the FarmTreat forecast is from the PCR one:
#        on average per month and on the level (sum of the first h months) at h = 12 and 36.
#        All 61 origins are used for CP111 too: it is a difference between
#        two forecasts, not an error, and January 2017 does not affect it.
#   2. Minimum detectable effect (MDE) = 2.8 x RMSE on the level (80% power,
#      two-sided 5% test: 1.96 + 0.84 = 2.8), for each method, series and
#      h = 1, 12, 36 (impact, December 2023, December 2025). std version in
#      the text, nostd in the appendix. For Bai and Ng two RMSEs side by side,
#      without choosing: (a) all origins; (b) only the origins up to June 2018,
#      where the tall and the wide PCA see the same factors.
#      CV RMSEs only (pre-euro data): no Croatian data after 2022.
#
# Input:  output/phase2_cv/lasso_selection_cv.csv, cv_forecasts.rds   (script 07)
#         output/phase2_cv/cv_rmse.csv, cv_errors.csv                  (script 08)
#         output/phase2_cv/choose_k.csv                                (script 10)
# Output: output/phase2_cv/tables/lasso_summary.csv     (origins with a selection, FarmTreat - PCR)
#         output/phase2_cv/tables/lasso_series.csv      (selected series and frequency)
#         output/phase2_cv/tables/mde.csv               (MDE, all versions and samples)
#         output/phase2_cv/tables/mde_std.tex, mde_nostd.tex, lasso_series_std.tex
# Run from the repository root, after 07, 08 and 10.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase2_cv")
tab_dir <- file.path(out_dir, "tables")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

z_mde     <- 2.8                         # 1.96 + 0.84
end_sub   <- as.IDate("2018-06-01")      # last origin of the Bai and Ng subsample
n_origins <- 61

k_cv <- unique(fread(file.path(out_dir, "choose_k.csv"))[, .(version, k_chosen)])
stopifnot(nrow(k_cv) == 2, !anyNA(k_cv$k_chosen))
k_of <- setNames(k_cv$k_chosen, k_cv$version)

# --- Readable names ------------------------------------------------------------------
# Donor-pool countries (Eurostat codes) and ECOICOP v2 groups (COICOP 2018,
# 2025 = 100) used in the group panel, with their official English names
# (checked on 28 October 2026). The name becomes "Country, Official name".
countries <- c(AT = "Austria", BE = "Belgium", CY = "Cyprus", CZ = "Czechia", DE = "Germany",
               DK = "Denmark", EE = "Estonia", EL = "Greece", ES = "Spain", FI = "Finland",
               FR = "France", HU = "Hungary", IE = "Ireland", IT = "Italy", LT = "Lithuania",
               LU = "Luxembourg", LV = "Latvia", MT = "Malta", NL = "Netherlands", PL = "Poland",
               PT = "Portugal", RO = "Romania", SE = "Sweden", SI = "Slovenia", SK = "Slovakia")
stopifnot(setequal(names(countries), donor_countries))
items <- c(
  CP011 = "Food", CP012 = "Non-alcoholic beverages",
  CP013 = "Services for processing primary goods for food and non-alcoholic beverages",
  CP021 = "Alcoholic beverages", CP023 = "Tobacco",
  CP031 = "Clothing", CP032 = "Footwear",
  CP041 = "Actual rentals for housing", CP043 = "Maintenance, repair and security of the dwelling",
  CP044 = "Water supply and miscellaneous services relating to the dwelling",
  CP045 = "Electricity, gas and other fuels",
  CP051 = "Furniture, furnishings and loose carpets", CP052 = "Household textiles",
  CP053 = "Household appliances", CP054 = "Glassware, tableware and household utensils",
  CP055 = "Tools and equipment for house and garden",
  CP056 = "Goods and services for routine household maintenance",
  CP061 = "Medicines and health products", CP062 = "Outpatient care services",
  CP063 = "Inpatient care services", CP064 = "Other health services",
  CP071 = "Purchase of vehicles", CP072 = "Operation of personal transport equipment",
  CP073 = "Passenger transport services", CP074 = "Transport services of goods",
  CP081 = "Information and communication equipment", CP082 = "Software excluding games",
  CP083 = "Information and communication services",
  CP091 = "Recreational durables", CP092 = "Other recreational goods",
  CP093 = "Garden products and pets", CP094 = "Recreational services",
  CP095 = "Cultural goods", CP096 = "Cultural services", CP097 = "Newspapers, books and stationery",
  CP098 = "Package holidays",
  CP101 = "Early childhood and primary education", CP102 = "Secondary education",
  CP103 = "Post-secondary non-tertiary education", CP104 = "Tertiary education",
  CP105 = "Education not defined by level",
  CP111 = "Food and beverage serving services", CP112 = "Accommodation services",
  CP121 = "Insurance", CP122 = "Financial services",
  CP131 = "Personal care", CP132 = "Other personal effects", CP133 = "Social protection",
  CP139 = "Other services")
panel_items <- unique(sub("^[A-Z]{2}_", "",
  fread(file.path(path_processed, "support", "series_list.csv"))[panel == "groups", series]))
stopifnot(all(panel_items %in% names(items)))
series_name <- function(id) {
  v <- sub("^[A-Z]{2}_", "", id)
  paste0(countries[sub("_.*", "", id)], ", ", items[v])
}

# --- 1. FarmTreat lasso ----------------------------------------------------------------
las <- fread(file.path(out_dir, "lasso_selection_cv.csv"))
las <- las[k == k_of[version]]
stopifnot(nrow(las) == n_origins * 2 * 2)

sel_series <- las[n_selected > 0, .(id = unlist(strsplit(selected_series, ";"))),
                  by = .(series, version, origin)]
freq <- sel_series[, .(origins = .N), by = .(series, version, id)]
freq[, `:=`(origin_share = origins / n_origins, name = series_name(id), k = k_of[version])]
setorder(freq, series, -version, -origins, id)
setcolorder(freq, c("series", "version", "k", "id", "name", "origins", "origin_share"))
fwrite(copy(freq)[, origin_share := round(origin_share, 3)], file.path(tab_dir, "lasso_series.csv"))

# FarmTreat - PCR difference (full-precision forecasts)
fc <- as.data.table(readRDS(file.path(out_dir, "cv_forecasts.rds")))
fc <- fc[method %in% c("PCR", "FarmTreat") & k == k_of[version]]
dd <- dcast(fc, series + version + origin + h ~ method, value.var = "forecast")
setorder(dd, series, version, origin, h)
dd[, `:=`(d = FarmTreat - PCR), ][, d_lev := cumsum(d), by = .(series, version, origin)]
diff_or <- dd[, .(mean_abs_month = mean(abs(d)), lev_h12 = d_lev[h == 12], lev_h36 = d_lev[h == 36]),
              by = .(series, version, origin)]
diff_or <- merge(diff_or, las[, .(series, version, origin, n_selected)],
                 by = c("series", "version", "origin"))

summary_las <- diff_or[, .(
  k = k_of[version[1]],
  origins_with_selection = sum(n_selected > 0),
  origin_share = mean(n_selected > 0),
  series_per_origin_min = if (any(n_selected > 0)) min(n_selected[n_selected > 0]) else 0L,
  series_per_origin_max = max(n_selected),
  diff_mean_abs_month = mean(mean_abs_month),
  diff_mean_abs_month_if_selection = if (any(n_selected > 0)) mean(mean_abs_month[n_selected > 0]) else 0,
  diff_lev_h12_mean_abs = mean(abs(lev_h12)), diff_lev_h12_max_abs = max(abs(lev_h12)),
  diff_lev_h36_mean_abs = mean(abs(lev_h36)), diff_lev_h36_max_abs = max(abs(lev_h36))),
  by = .(series, version)]
setorder(summary_las, series, -version)
col_dbl <- names(summary_las)[sapply(summary_las, is.double)]
fwrite(copy(summary_las)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
       file.path(tab_dir, "lasso_summary.csv"))

# --- 2. Minimum detectable effect --------------------------------------------------------
methods <- data.table(
  method = c("OLS_benchmark", "FarmTreat", "PCR", "BaiWang_pre", "BaiNg_tw", "BaiNg_reest"),
  specification = c("OLS benchmark", "FarmTreat, groups", "PCR, groups",
                    "Bai and Wang pre, divisions, $k = 2$", "Bai and Ng tall-wide, divisions, $k = 2$",
                    "Bai and Ng with re-estimation, divisions, $k = 2$"))
k_ok <- function(method, k, version)
  fifelse(method %in% c("PCR", "FarmTreat"), k == k_of[version],
          fifelse(method == "OLS_benchmark", is.na(k), k == k_bai_wang))

rm_all <- fread(file.path(out_dir, "cv_rmse.csv"))[method %in% methods$method]
rm_all <- rm_all[k_ok(method, k, version) %in% TRUE, .(series, method, k, version, h, n_origins, rmse)]
rm_all[, sample := "all"]
err <- fread(file.path(out_dir, "cv_errors.csv"))[used == TRUE & method %in% methods$method]
err <- err[k_ok(method, k, version) %in% TRUE & as.IDate(origin_date) <= end_sub]
rm_sub <- err[, .(n_origins = .N, rmse = sqrt(mean(err_level^2))), by = .(series, method, k, version, h)]
rm_sub[, sample := "to_jun2018"]
mde <- rbind(rm_all, rm_sub)
mde[, `:=`(mde = z_mde * rmse, mde_per_month = z_mde * rmse / h)]
mde[, method := factor(method, methods$method)]
setorder(mde, version, series, sample, method, h)
setcolorder(mde, c("version", "series", "method", "k", "sample", "h", "n_origins", "rmse", "mde", "mde_per_month"))
col_dbl <- c("rmse", "mde", "mde_per_month")
fwrite(copy(mde)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
       file.path(tab_dir, "mde.csv"))

# --- LaTeX tables ------------------------------------------------------------------------
fmt <- function(x, d = 1) formatC(x, format = "f", digits = d)
mde_row <- function(v, s, m, smp, label) {
  x <- mde[version == v & series == s & method == m & sample == smp][order(h)]
  paste0(label, " & ", paste(fmt(x$mde), collapse = " & "), " \\\\")
}
write_mde <- function(v) {
  kk <- k_of[[v]]
  body <- unlist(lapply(c("TOTAL", "CP111"), function(s) {
    s_name <- paste0("\\texttt{", s, "}")
    c(mde_row(v, s, "OLS_benchmark", "all", paste0(s_name, " & OLS benchmark")),
      mde_row(v, s, "FarmTreat", "all", paste0(" & FarmTreat, groups, $k = ", kk, "$")),
      mde_row(v, s, "PCR", "all", paste0(" & PCR, groups, $k = ", kk, "$")),
      mde_row(v, s, "BaiWang_pre", "all", " & Bai and Wang pre, divisions, $k = 2$"),
      mde_row(v, s, "BaiNg_tw", "all", " & Bai and Ng tall-wide (a)"),
      mde_row(v, s, "BaiNg_tw", "to_jun2018", " & Bai and Ng tall-wide (b)"),
      mde_row(v, s, "BaiNg_reest", "all", " & Bai and Ng with re-estimation (a)"),
      mde_row(v, s, "BaiNg_reest", "to_jun2018", " & Bai and Ng with re-estimation (b)"),
      "\\midrule")
  }))
  tex <- c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
           "\\begin{tabular}{llccc}", "\\toprule",
           "Series & Specification & Impact ($h=1$) & Dec.~2023 ($h=12$) & Dec.~2025 ($h=36$) \\\\",
           "\\midrule", body,
           "\\multicolumn{2}{l}{Reference: Eurostat, \\texttt{TOTAL}} & 0.04--0.18 & \\multicolumn{2}{c}{ECB: $\\lesssim 0.4$ on annual inflation} \\\\",
           "\\bottomrule", "\\end{tabular}",
           paste0("\\caption{Minimum detectable effect, $2.8 \\times$ CV RMSE (percentage points on the ",
                  "level; 80\\% power, 5\\% test), ",
                  if (v == "std") "standardised version" else "non-standardised version (appendix)",
                  ". $k$ of PCR and FarmTreat chosen by the CV; Bai and Ng on the divisions with $k = 2$. \\texttt{CP111} with two-block ",
                  "seasonality and without the windows containing January 2017. Bai and Ng: (a) RMSE on all ",
                  "61 origins; (b) only on the origins up to June 2018 (43 for \\texttt{TOTAL}; 42, 31 and 18 ",
                  "for \\texttt{CP111}), where the factors of the tall and the wide block coincide.}"),
           paste0("\\label{tab:mde-", v, "}"), "\\end{table}")
  writeLines(tex, file.path(tab_dir, paste0("mde_", v, ".tex")))
}
for (v in c("std", "nostd")) write_mde(v)

# Series selected by the lasso, std version
tex_las <- c("\\begin{table}[H]", "\\centering", "\\small", "\\begin{tabular}{l>{\\raggedright\\arraybackslash}p{10cm}r}", "\\toprule",
             "Croatian series & Series selected by the lasso & Origins (of 61) \\\\", "\\midrule")
for (s in c("TOTAL", "CP111")) {
  f <- freq[series == s & version == "std"]
  n_sel <- summary_las[series == s & version == "std", origins_with_selection]
  tex_las <- c(tex_las, paste0("\\texttt{", s, "} & at least one series & ", n_sel, " \\\\"),
               paste0(" & ", gsub("_", "\\\\_", f$id), ": ", f$name, " & ", f$origins, " \\\\"), "\\midrule")
}
tex_las[length(tex_las)] <- "\\bottomrule"
tex_las <- c(tex_las, "\\end{tabular}",
             paste0("\\caption{Series selected by the FarmTreat lasso in the CV, standardised version, $k = ",
                    k_of[["std"]], "$: number of origins (of 61) in which each series enters the model.}"),
             "\\label{tab:lasso-std}", "\\end{table}")
writeLines(tex_las, file.path(tab_dir, "lasso_series_std.tex"))

# --- Checks ------------------------------------------------------------------------------
# 1. frequencies consistent with n_selected
ok1 <- all(merge(sel_series[, .N, by = .(series, version, origin)],
                 las[n_selected > 0, .(series, version, origin, n_selected)])[, N == n_selected])
# 2. MDE on all origins = 2.8 x RMSE of cv_rmse.csv; expected origins in the subsample
ok2 <- nrow(mde[sample == "all"]) == 2 * 2 * 6 * 3 &&
       identical(sort(unique(mde[sample == "to_jun2018" & series == "TOTAL", n_origins])), 43L) &&
       identical(mde[sample == "to_jun2018" & series == "CP111" & method == "PCR" & version == "std"][order(h), n_origins],
                 c(42L, 31L, 18L))
# 3. FarmTreat = PCR + lasso: where the lasso selects nothing the two forecasts coincide
ok3 <- diff_or[n_selected == 0, max(mean_abs_month)] < 1e-10
cat("Checks 11: 1 (frequencies) =", ok1, "| 2 (MDE, origins) =", ok2,
    "| 3 (FarmTreat = PCR without selection) =", ok3, "\n")
stopifnot(ok1, ok2, ok3)
