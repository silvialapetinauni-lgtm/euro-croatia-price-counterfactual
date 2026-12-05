"""
Phase 3, step 3.6: step or ramp? (design document, Sec. 9 "Persistence: step or ramp?")

Visual comparison and table, ONLY with numbers already produced by steps 3.1-3.4
(no new estimate, no new test). TOTAL, standardised version.

Figure (output/phase3_estimation/figures/persistence_TOTAL.png), two panels:
  A. observed Croatian monthly inflation (hr_deseas_2blocks) and counterfactuals of
     the four methods, January 2023 - December 2025 (percentage points per month):
     FarmTreat (k = 14), Bai and Ng (re-estimated), Bai and Wang (pre counterfactual),
     OLS benchmark;
  B. cumulative effect on the price level (sum of the monthly effects since January
     2023): FarmTreat with the 95% band from the 181 blocks (18_farmtreat.R, section 8
     of pre_registered_choices.md); Bai and Ng (theta), Bai and Wang (tau*, systematic
     effect) and OLS only as descriptive lines, without bands: they are not used for the
     cumulative effect (minimum detectable effect 11-12 points, pre_registered_choices.md
     section 1).
  Reading: step = jump in January and then a flat cumulative; ramp = cumulative that
  keeps rising.

Table (output/phase3_estimation/persistence_summary.csv): the three tools of the
joint reading in the design document, copied from the existing outputs:
  FarmTreat: impact, cumulative at Dec 2023 and Dec 2025, average effect (cumulative / 36);
  Bai and Wang: a(1) - a(0) and average effect over the 36 months;
  Bai and Ng (re-estimated): average effect over the 36 months.

Check: the FarmTreat cumulative recomputed as the sum of the monthly effects
matches the one in farmtreat_monthly.csv (if not, the script stops).

Input:  output/phase3_estimation/{farmtreat_monthly,farmtreat_summary,bai_ng_monthly,
        bai_ng_summary,bai_wang_monthly,bai_wang_summary,benchmark_ols_monthly}.csv
Usage, from the repository root:  python3 python/phase3_estimation/20_persistence.py
Packages: numpy, pandas, matplotlib.
"""

import os
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.dates as mdates

OUT = "output/phase3_estimation"
FIG = os.path.join(OUT, "figures")
os.makedirs(FIG, exist_ok=True)


def read(name):
    return pd.read_csv(os.path.join(OUT, name))


# --- Data (TOTAL, std) -------------------------------------------------------------
ft = read("farmtreat_monthly.csv").query("series == 'TOTAL' and version == 'std'").sort_values("h")
bn = read("bai_ng_monthly.csv").query("series == 'TOTAL' and version == 'std' and method == 'reest'").sort_values("month")
bw = read("bai_wang_monthly.csv").query("series == 'TOTAL' and version == 'std'").sort_values("month")
ols = read("benchmark_ols_monthly.csv").query("series == 'TOTAL'").sort_values("month")
ft_s = read("farmtreat_summary.csv").query("series == 'TOTAL' and version == 'std'").set_index("quantity")
bw_s = read("bai_wang_summary.csv").query("series == 'TOTAL' and version == 'std'").set_index("quantity")
bn_s = read("bai_ng_summary.csv").query("series == 'TOTAL' and version == 'std' and method == 'reest'").set_index("quantity")

months = ft["month"].tolist()
for name, d in [("Bai and Ng", bn), ("Bai and Wang", bw), ("OLS", ols)]:
    if d["month"].tolist() != months or len(months) != 36:
        raise SystemExit(f"Post-period months differ between FarmTreat and {name}: no figure.")
if np.max(np.abs(ft["observed"].values - bn["observed"].values)) > 1e-6:
    raise SystemExit("Observed inflation differs between FarmTreat and Bai and Ng.")

diff = np.max(np.abs(np.cumsum(ft["effect"].values) - ft["cumulative"].values))
print(f"Check: max |sum of the effects - cumulative| of FarmTreat = {diff:.1e}")
if diff > 1e-4:
    raise SystemExit("FarmTreat cumulative inconsistent: no figure.")

dates = pd.to_datetime(ft["month"]).values
counterfactuals = {
    "FarmTreat": ft["counterfactual"].values,
    "Bai and Ng": bn["counterfactual"].values,
    "Bai and Wang": bw["counterfactual_pre"].values,
    "Benchmark OLS": ols["ols_forecast"].values,
}
effects = {
    "FarmTreat": ft["effect"].values,
    "Bai and Ng": bn["theta"].values,
    "Bai and Wang": bw["tau_star"].values,
    "Benchmark OLS": ols["effect"].values,
}

# --- Figure ----------------------------------------------------------------------------
# Validated categorical palette (fixed order); a different line style for each method.
COL = {"FarmTreat": "#2a78d6", "Bai and Ng": "#eb6834", "Bai and Wang": "#1baf7a", "Benchmark OLS": "#eda100"}
LS = {"FarmTreat": "-", "Bai and Ng": "--", "Bai and Wang": "-.", "Benchmark OLS": ":"}
INK, INK2, GRID, SURF = "#0b0b0b", "#52514e", "#e4e3df", "#fcfcfb"

fig, axes = plt.subplots(1, 2, figsize=(13, 4.8), dpi=160)
fig.patch.set_facecolor("white")
for ax in axes:
    ax.set_facecolor(SURF)
    ax.grid(axis="y", color=GRID, lw=0.8)
    ax.axhline(0, color=INK2, lw=0.8)
    for side in ["top", "right"]:
        ax.spines[side].set_visible(False)
    for side in ["left", "bottom"]:
        ax.spines[side].set_color(INK2)
    ax.tick_params(colors=INK2)
    ax.xaxis.set_major_locator(mdates.YearLocator())
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y"))

ax = axes[0]
ax.plot(dates, ft["observed"].values, color=INK, lw=2.2, label="Croatia, observed")
for name, v in counterfactuals.items():
    ax.plot(dates, v, color=COL[name], lw=1.6, ls=LS[name], label=name)
ax.set_title("A. Monthly inflation: observed and counterfactuals", loc="left", color=INK, fontsize=11)
ax.set_ylabel("percentage points per month", color=INK2)
ax.legend(frameon=False, fontsize=8.5, ncol=2, loc="upper right")

ax = axes[1]
ax.fill_between(dates, ft["cum_band_low"].values, ft["cum_band_high"].values, color=COL["FarmTreat"],
                alpha=0.15, lw=0, label="FarmTreat, 95% band (blocks)")
for name, v in effects.items():
    c = np.cumsum(v)
    label = f"{name}: {c[-1]:.1f} in Dec 2025" + ("" if name == "FarmTreat" else " (descriptive)")
    ax.plot(dates, c, color=COL[name], lw=2.2 if name == "FarmTreat" else 1.6, ls=LS[name], label=label)
ax.set_title("B. Cumulated effect on the price level", loc="left", color=INK, fontsize=11)
ax.set_ylabel("percentage points", color=INK2)
ax.legend(frameon=False, fontsize=8.5, loc="upper left")

fig.tight_layout()
fig.savefig(os.path.join(FIG, "persistence_TOTAL.png"))
plt.close(fig)

# --- Table: only numbers already produced ----------------------------------------------------
def row(tool, quantity, unit, estimate, low, high, p, source):
    return dict(tool=tool, quantity=quantity, unit=unit, estimate=estimate,
                band_low=low, band_high=high, p_value=p, source=source)

rows = [
    row("FarmTreat", "impact_jan2023", "points on the level", ft_s.loc["impact_jan2023", "estimate"],
        np.nan, np.nan, ft_s.loc["impact_jan2023", "p_value"], "18_farmtreat.R (empirical p on the CV)"),
]
for q in ["cumulative_dec2023", "cumulative_dec2025"]:
    rows.append(row("FarmTreat", q, "points on the level", ft_s.loc[q, "estimate"], ft_s.loc[q, "band_low"],
                    ft_s.loc[q, "band_high"], ft_s.loc[q, "p_value"], "18_farmtreat.R (blocks)"))
q = "avg_effect_36_months"
rows.append(row("FarmTreat", q, "points per month", ft_s.loc[q, "estimate"], ft_s.loc[q, "band_low"],
                ft_s.loc[q, "band_high"], ft_s.loc[q, "p_value"], "18_farmtreat.R (cumulative / 36, blocks)"))
for q, u in [("diff_intercept_a1_minus_a0", "points per month"), ("avg_effect_36_months", "points per month")]:
    rows.append(row("Bai and Wang", q, u, bw_s.loc[q, "estimate"], bw_s.loc[q, "ci_low"], bw_s.loc[q, "ci_high"],
                    bw_s.loc[q, "p_value"], "14_bai_wang.R (HAC)"))
rows.append(row("Bai and Ng (re-estimated)", q, "points per month", bn_s.loc[q, "estimate"], bn_s.loc[q, "ci_low"],
                bn_s.loc[q, "ci_high"], bn_s.loc[q, "p_value"], "15_bai_ng.R (section 7.2 of pre_registered_choices.md)"))

tab = pd.DataFrame(rows)
num = ["estimate", "band_low", "band_high", "p_value"]
tab[num] = tab[num].astype(float).round(6)
tab.to_csv(os.path.join(OUT, "persistence_summary.csv"), index=False)
print(tab.to_string(index=False))
print(f"Written {OUT}/persistence_summary.csv and {FIG}/persistence_TOTAL.png")
