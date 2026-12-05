# Shared project parameters (see docs/design_document.md).
# Every script runs source("R/config.R") instead of redefining these values.

# --- Paths ------------------------------------------------------------------
path_raw       <- "data/raw"
path_processed <- "data/processed"
path_output    <- "output"         # results: one subfolder per phase

# --- Data -------------------------------------------------------------------
dataset_hicp <- "prc_hicp_minr"  # ECOICOP v2, do NOT mix with prc_hicp_midx
unit_hicp    <- "I25"            # index, 2025 = 100

treated_country <- "HR"

# EU countries in the donor pool (excluding HR, treated, and BG, euro since 2026)
donor_countries <- c(
  "AT", "BE", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HU",
  "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"
)
# Robustness: non-EU countries that publish the HICP
donor_countries_extra <- c("NO", "IS", "CH")

# Aggregates to exclude (they duplicate information). Documentation only: the download
# (01) takes the single countries, so the variable is not used by any script.
excluded_aggregates <- c("EU", "EU27_2020", "EA", "EA19", "EA20", "EEA")

# --- Samples ----------------------------------------------------------------
sample_start    <- as.Date("2005-01-01")  # verified in Phase 1 (02_check_data.R)
treatment_date  <- as.Date("2023-01-01")
last_pre        <- as.Date("2022-12-01")  # T0
sample_end      <- as.Date("2025-12-01")  # end of post, BG joins the euro
last_pre_anticipation <- as.Date("2022-06-01")  # anticipation robustness: not done
                                                # (reduced Phase 4, 7/11/2026), not used

# --- Methods ----------------------------------------------------------------
bai_ng_kmax <- 15

# Rolling-origin cross-validation (pre-treatment only)
cv_initial_window <- 120  # months
cv_horizon        <- 36   # months, = T1
cv_k_max          <- 40   # PCR and FarmTreat on the groups: k = 1..cv_k_max (k is chosen by the CV).
                          # It was 20; raised to 40 in step 2.5 because in the nostd version the
                          # minimum was on the edge. 40 = 120 / 3: in the shortest estimation window
                          # (120 months) about 3 months remain per parameter of the Croatian regression.
k_bai_wang        <- 2    # Bai and Wang and Bai and Ng on the divisions: fixed k (Bai and Ng, IC_p2)

# Placebo in time: a single one, January 2017, with cv_horizon = 36 months of fictitious post
# (up to December 2019) and no data afterwards (docs/pre_registered_choices.md, section 9, decided on
# 7/11/2026). Used by 21_placebo_time.R and by the check in 02_check_data.R.
# (Up to design document v2.16 there were two 24-month placebos, January 2018 and January 2021.)
placebo_dates <- as.Date("2017-01-01")
