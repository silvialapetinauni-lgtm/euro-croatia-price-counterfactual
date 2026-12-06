# =====================================================================
# 05_cv_dummies_standardisation.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Official cross-validation (same scheme as 04_compare_levels.R and v2.8:
# 61 origins, expanding window, error on the log level at h = 1, 12, 36)
# used for two open decisions in Section 5.5 of the design document:
#
#   A. Dummies for the Croatian series
#      CP111: step from 2013 + January 2017 impulse (design) against
#             alternatives without the step and with all of 2017 out of the
#             estimation (VAT pass-through over several months);
#      TOTAL: two sets of means (design) against one set, and an impulse in
#             May 2012 (increase in electricity and gas tariffs).
#   B. Standardisation of the controls before the PCA: yes (design)
#      against no (mean 0 only), for TOTAL and CP111.
#
# Controls: groups (k = 3, Bai and Ng) and divisions (k = 2). Croatia: pre
# period only, everything recomputed at each origin. A Croatian dummy enters
# only if its date falls in the estimation window; in the forecast the
# impulse is 0 and the step is 1. The Croatian seasonal means exclude the
# months with an impulse.
#
# Input:  data/raw/hicp_minr_I25.rds
# Output: output/phase1_transformation_choices/seasonality_standardisation/cv_*.csv and cv_summary.txt
# First time: install.packages(c("data.table", "glmnet"))
# Run from the repository root. Time: about 10 minutes.
# =====================================================================

library(data.table)
library(glmnet)

out_dir <- "output/phase1_transformation_choices/seasonality_standardisation"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

eu27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
           "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
donor <- setdiff(eu27, c("HR", "BG"))
series_hr <- c("TOTAL", "CP111")
dec04     <- as.Date("2004-12-01")
end_pre   <- as.Date("2022-12-01")
end_post  <- as.Date("2025-12-01")
k_max  <- 15
cv_init <- 120
cv_h   <- 36
H      <- c(1, 12, 36)
k_bn   <- c(group = 3, division = 2)    # Bai and Ng k for each level (v2.10)

# --- Panels (identical to 04_compare_levels.R) -----------------------
h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
h[, values := as.numeric(values)]
h[, time := as.Date(paste0(time, "-01"))]
h <- h[geo %in% c(donor, "HR") & time >= dec04 & time <= end_post]
h[, level := fcase(coicop18 == "TOTAL",            "total",
                   grepl("^CP[0-9]{2}$", coicop18), "division",
                   grepl("^CP[0-9]{3}$", coicop18), "group",
                   default = NA_character_)]
h <- h[!is.na(level)]
h[, id := paste(geo, coicop18, sep = "_")]
level_months <- seq(dec04, end_post, by = "month")
comp <- h[, .(complete = .N == length(level_months) && all(!is.na(values) & values > 0)),
          by = .(id, geo, coicop18, level)]
ctrl <- list(
  division = comp[complete & geo %in% donor & level == "division", id],
  group    = comp[complete & geo %in% donor & level == "group",    id])
id_hr <- paste0("HR_", series_hr)
bench_ids <- lapply(setNames(series_hr, series_hr), function(s)
  comp[complete & geo %in% donor & coicop18 == s, id])
all_ids <- unique(c(unlist(ctrl), id_hr, unlist(bench_ids)))
w <- dcast(h[id %in% all_ids], time ~ id, value.var = "values")
setorder(w, time)
L <- as.matrix(w[, ..all_ids])
infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
dates <- w$time[-1]
TT    <- nrow(infl)
T0    <- sum(dates <= end_pre)
month <- as.integer(format(dates, "%m"))
year  <- as.integer(format(dates, "%Y"))
stopifnot(TT == 252, T0 == 216, !anyNA(infl))
cat("Controls: divisions =", length(ctrl$division), "- groups =", length(ctrl$group), "\n")

deseas <- function(X, use) {
  X <- as.matrix(X)
  for (m in 1:12) {
    sel <- month == m
    mu  <- colMeans(X[use & sel, , drop = FALSE])
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, mu)
  }
  X
}
t_of <- function(d) which(dates == as.Date(d))

# --- Croatian specifications ---------------------------------------------
# two_sets: seasonal means 2005-12 / 2013-22; step: from 2013; impulses: dates
months17 <- sprintf("2017-%02d-01", 1:12)
specs <- list(
  TOTAL = list(
    design_two_sets          = list(two_sets = TRUE,  step = FALSE, impulses = character(0)),
    one_set                  = list(two_sets = FALSE, step = FALSE, impulses = character(0)),
    two_sets_impulse_may12   = list(two_sets = TRUE,  step = FALSE, impulses = "2012-05-01"),
    two_sets_impulse_jan17   = list(two_sets = TRUE,  step = FALSE, impulses = "2017-01-01"),
    two_sets_shape_only      = list(two_sets = TRUE,  step = FALSE, impulses = character(0),
                                    shape_only = TRUE)),
  CP111 = list(
    design_step_jan17        = list(two_sets = FALSE, step = TRUE,  impulses = "2017-01-01"),
    jan17                    = list(two_sets = FALSE, step = FALSE, impulses = "2017-01-01"),
    jan_feb_jun17            = list(two_sets = FALSE, step = FALSE,
                                    impulses = c("2017-01-01", "2017-02-01", "2017-06-01")),
    all_2017                 = list(two_sets = FALSE, step = FALSE, impulses = months17),
    step_all_2017            = list(two_sets = FALSE, step = TRUE,  impulses = months17),
    no_dummy                 = list(two_sets = FALSE, step = FALSE, impulses = character(0))))

hr_prep <- function(s, sp, o) {
  y   <- infl[, paste0("HR_", s)]
  imp <- sapply(sp$impulses, t_of)
  imp <- imp[imp <= o]
  est <- seq_len(TT) <= o
  excluded <- seq_len(TT) %in% imp
  out <- y
  regimes <- if (sp$two_sets) list(year < 2013, year >= 2013) else list(rep(TRUE, TT))
  for (reg in regimes) {
    mu <- sapply(1:12, function(m) mean(y[reg & month == m & est & !excluded]))
    # shape_only: the break changes only the shape of the seasonality (monthly means
    # minus their mean), not the level; the level stays that of the whole pre period
    if (isTRUE(sp$shape_only)) mu <- mu - mean(mu) + mean(y[est & !excluded])
    for (m in 1:12) out[reg & month == m] <- y[reg & month == m] - mu[m]
  }
  D <- matrix(0, TT, 0)
  if (sp$step) D <- cbind(D, step = as.numeric(year >= 2013))
  for (i in imp) D <- cbind(D, as.numeric(seq_len(TT) == i))
  list(y = out, D = D, n_imp = length(imp))
}

lasso_bic <- function(Xe, ye, Xf) {
  fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100)
  n   <- length(ye)
  rss <- (1 - fit$dev.ratio) * fit$nulldev
  bic <- n * log(rss / n) + fit$df * log(n)
  bic[fit$df > n / 4] <- Inf
  j <- which.min(bic)
  drop(predict(fit, Xf, s = fit$lambda[j]))
}

# --- Cross-validation ----------------------------------------------------
origins <- cv_init:(T0 - cv_h)
rows <- list()
t0 <- Sys.time()
for (l in names(ctrl)) {
  Xraw <- infl[, ctrl[[l]]]
  for (o in origins) {
    e   <- o + cv_h
    use <- seq_len(TT) <= e
    Xd  <- deseas(Xraw, use)[1:e, ]
    for (std in c("standardised", "not_standardised")) {
      Z  <- scale(Xd, center = TRUE, scale = std == "standardised")
      sv <- svd(Z, nu = k_max, nv = k_max)
      for (s in series_hr) for (nm in names(specs[[s]])) {
        sp <- specs[[s]][[nm]]
        if (std == "not_standardised" && !grepl("^design", nm)) next
        pr <- hr_prep(s, sp, o)
        y  <- pr$y[1:e]
        D  <- pr$D[1:e, , drop = FALSE]
        Df <- D
        if (ncol(D) > 0) {
          Df[(o + 1):e, ] <- 0
          if (sp$step) Df[(o + 1):e, "step"] <- D[(o + 1):e, "step"]
        }
        # windows with months of 2017 to forecast (for CP111)
        m17 <- which(year == 2017)
        store <- function(method, k, pred) {
          err <- cumsum(y[(o + 1):e] - pred)[H]
          rows[[length(rows) + 1]] <<- data.table(
            level = l, standardisation = std, series = s, spec = nm, method = method,
            k = k, origin = o, h = H, error = err,
            jan17_in_forecast = sapply(H, function(hh) any(m17[1] > o & m17[1] <= o + hh)),
            months2017_in_forecast = sapply(H, function(hh) any(m17 > o & m17 <= o + hh)))
        }
        for (k in 1:k_max) {
          Fk <- sv$u[, 1:k, drop = FALSE] * sqrt(e)
          X  <- cbind(1, Fk, D)
          Xf <- cbind(1, Fk, Df)
          b  <- lm.fit(X[1:o, , drop = FALSE], y[1:o])$coefficients
          b[is.na(b)] <- 0
          pred <- drop(Xf[(o + 1):e, , drop = FALSE] %*% b)
          store("PCR", k, pred)
          if (k == k_bn[[l]]) {
            res <- y[1:o] - drop(X[1:o, , drop = FALSE] %*% b)
            Uid <- Z - sv$u[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], nrow = k) %*%
                       t(sv$v[, 1:k, drop = FALSE])
            store("FarmTreat", k, pred + lasso_bic(Uid[1:o, ], res, Uid[(o + 1):e, ]))
          }
        }
      }
    }
  }
  cat("CV completed:", l, "-", format(Sys.time() - t0), "\n")
}
cv <- rbindlist(rows)
fwrite(cv, file.path(out_dir, "cv_errors.csv"))

summarise_cv <- function(d) d[, .(rmse = sqrt(mean(error^2)), bias = mean(error),
                                  share_positive_errors = mean(error > 0), n_origins = .N),
                              by = .(level, standardisation, series, spec, method, k, h)]
rmse <- rbind(
  summarise_cv(cv)[, windows := "all"],
  summarise_cv(cv[jan17_in_forecast == FALSE])[, windows := "without_jan17_in_forecast"],
  summarise_cv(cv[months2017_in_forecast == FALSE])[, windows := "without_months2017_in_forecast"])
fwrite(rmse, file.path(out_dir, "cv_rmse.csv"))

# --- Summary ---------------------------------------------------------------
sink(file.path(out_dir, "cv_summary.txt"), split = TRUE)
cat("=== CV: RMSE (mean bias) of the log level, 61 origins ===\n")
cat("k = Bai and Ng k (groups 3, divisions 2). Bias > 0: the model underestimates the level.\n")
for (met in c("PCR", "FarmTreat")) for (win in c("all", "without_jan17_in_forecast",
                                                  "without_months2017_in_forecast")) {
  d <- rmse[standardisation == "standardised" & windows == win & method == met &
            k == k_bn[level]]
  d[, cell := sprintf("%.2f (%+.2f)", rmse, bias)]
  cat("\n--- A. Dummies |", met, "| Bai and Ng k | windows:", win, "---\n")
  print(dcast(d, series + spec ~ level + paste0("h", h), value.var = "cell"), row.names = FALSE)
}
cat("\nNumber of origins by windows (CP111, h = 12): ",
    paste(rmse[series == "CP111" & h == 12 & spec == "all_2017" & method == "PCR" & k == 3 &
               level == "group" & standardisation == "standardised",
               paste(windows, n_origins)], collapse = "; "), "\n")

cat("\n--- B. Standardisation: design specification, windows without January 2017 for CP111 ---\n")
B <- rmse[grepl("^design", spec) & method == "PCR" &
          ((series == "CP111" & windows == "without_jan17_in_forecast") |
           (series == "TOTAL" & windows == "all"))]
cat("\nBai and Ng k:\n")
print(dcast(B[k == k_bn[level]], level + series + h ~ standardisation,
            value.var = "rmse"), digits = 3)
cat("\nBest CV k (mean of TOTAL and CP111 at h = 12) for each case:\n")
best <- B[h == 12, .(mean = mean(rmse)), by = .(level, standardisation, k)][
  , .SD[which.min(mean)], by = .(level, standardisation)]
print(best, digits = 3)
print(merge(B, best[, .(level, standardisation, k)], by = c("level", "standardisation", "k"))[
  , .(level, standardisation, k, series, h, rmse = round(rmse, 3))])
cat("\nRMSE at h = 12 for k = 1..15 (PCR):\n")
print(dcast(B[h == 12], level + series + k ~ standardisation, value.var = "rmse"), digits = 3)
cat("\nFarmTreat (Bai and Ng k):\n")
print(dcast(rmse[grepl("^design", spec) & method == "FarmTreat" &
                 ((series == "CP111" & windows == "without_jan17_in_forecast") |
                  (series == "TOTAL" & windows == "all"))],
            level + series + h ~ standardisation, value.var = "rmse"), digits = 3)
sink()
