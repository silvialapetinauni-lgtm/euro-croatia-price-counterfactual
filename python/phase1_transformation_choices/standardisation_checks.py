"""
Standardising the controls before the PCA: is it needed? (design document, Section 5.5)

All series are in the same unit (percentage points per month), but they do not
have the same variability. Here the PCA on the controls is compared when they are
  (a) standardised: mean 0 and variance 1 (choice of the design document);
  (b) not standardised: mean 0 only (PCA on the covariance matrix).

Checks:
  1. dispersion of the standard deviations (which series are the most volatile);
  2. explained variance and number of factors (Bai and Ng ICp2, Ahn and Horenstein);
  3. concentration of the loadings: how many series and which divisions "make" each
     factor (effective number of series = 1 / sum of squared weights);
  4. how similar the two factor spaces are (canonical correlations);
  5. R2 of the Croatian series (TOTAL, CP111) on the factors in the pre period.
The cross-validation (the decisive criterion) is in R/phase1_transformation_choices/05_cv_dummies_standardisation.R.

Figures in output/phase1_transformation_choices/seasonality_standardisation/figures/standardisation_*.png; tables in
output/phase1_transformation_choices/seasonality_standardisation/standardisation.txt.
Usage, from the repository root:  python3 python/phase1_transformation_choices/standardisation_checks.py
Packages: numpy, pandas, pyreadr, matplotlib.
"""

import os
import numpy as np
import pandas as pd
import pyreadr
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

FIG = "output/phase1_transformation_choices/seasonality_standardisation/figures/"
OUT = "output/phase1_transformation_choices/seasonality_standardisation/"
os.makedirs(FIG, exist_ok=True)
os.makedirs(OUT, exist_ok=True)

DONOR = ["AT", "BE", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HU",
         "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"]
DIV_NAMES = {"CP01": "Food", "CP02": "Alcohol and tobacco", "CP03": "Clothing",
             "CP04": "Housing and energy", "CP05": "Furnishings", "CP06": "Health",
             "CP07": "Transport", "CP08": "Communication", "CP09": "Recreation",
             "CP10": "Education", "CP11": "Restaurants and hotels", "CP12": "Insurance and finance",
             "CP13": "Personal care and other"}
C_STD, C_RAW, C_3 = "#2a78d6", "#eb6834", "#1baf7a"
INK, MUTED, GRID = "#0b0b0b", "#52514e", "#e4e3df"
plt.rcParams.update({"font.size": 10, "axes.edgecolor": MUTED, "axes.labelcolor": INK,
                     "xtick.color": MUTED, "ytick.color": MUTED, "axes.grid": True,
                     "grid.color": GRID, "grid.linewidth": 0.6, "axes.spines.top": False,
                     "axes.spines.right": False, "figure.dpi": 130, "savefig.bbox": "tight",
                     "lines.linewidth": 1.4})
out = []


def say(*a):
    s = " ".join(str(x) for x in a)
    print(s)
    out.append(s)


# --- Data (as in 04_compare_levels.R) ----------------------------------
h = pyreadr.read_r("data/raw/hicp_minr_I25.rds")[None]
h["time"] = pd.to_datetime(h["time"] + "-01")
h = h[(h.time >= "2004-12-01") & (h.time <= "2025-12-01") & h.geo.isin(DONOR + ["HR"])]
h = h[(h.coicop18 == "TOTAL") | h.coicop18.str.fullmatch(r"CP\d{2,3}")]
h["id"] = h.geo + "_" + h.coicop18
W = h.pivot(index="time", columns="id", values="values").sort_index()
ok = W.notna().all() & (W > 0).all()
W = W.loc[:, ok]
infl = 100 * np.log(W).diff().iloc[1:]
date = infl.index
month = date.month.values
TT, T0 = len(date), int((date <= "2022-12-01").sum())
pre = np.arange(TT) < T0


def deseas(X):
    X = X.copy()
    for m in range(1, 13):
        X[month == m] -= X[month == m].mean(axis=0)
    return X


ctrl = {}
for lv, pat in [("groups", r"[A-Z]{2}_CP\d{3}"), ("divisions", r"[A-Z]{2}_CP\d{2}")]:
    cols = [c for c in infl.columns if pd.Series(c).str.fullmatch(pat).iloc[0] and c[:2] in DONOR]
    ctrl[lv] = pd.DataFrame(deseas(infl[cols].values), index=date, columns=cols)
say(f"Controls: groups {ctrl['groups'].shape[1]}, divisions {ctrl['divisions'].shape[1]}; T = {TT}")


def hr_deseas(s):
    y = infl["HR_" + s].values.copy()
    year = date.year.values
    excl = np.zeros(TT, bool)
    if s == "CP111":
        excl[date == "2017-01-01"] = True
    regimes = [year < 2013, year >= 2013] if s == "TOTAL" else [np.ones(TT, bool)]
    o = y.copy()
    for reg in regimes:
        for m in range(1, 13):
            ss = reg & (month == m)
            o[ss] = y[ss] - y[ss & pre & ~excl].mean()
    return o


# --- 1. Dispersion of the standard deviations ----------------------------------
say("\n=== 1. Standard deviations of the deseasonalised monthly changes (p.p.) ===")
for lv, X in ctrl.items():
    sd = X.std(ddof=1)
    q = sd.quantile([0.1, 0.5, 0.9])
    say(f"{lv:<10} p10 {q[0.1]:.2f}  median {q[0.5]:.2f}  p90 {q[0.9]:.2f}  "
        f"p90/p10 {q[0.9]/q[0.1]:.1f}  max/min {sd.max()/sd.min():.0f}  "
        f"share of total variance from the 5% most volatile series: "
        f"{(sd**2).nlargest(int(0.05*len(sd))).sum()/(sd**2).sum():.0%}")
    say("   10 most volatile: " + ", ".join(f"{i} {v:.2f}" for i, v in sd.nlargest(10).items()))
    say("   10 least volatile: " + ", ".join(f"{i} {v:.2f}" for i, v in sd.nsmallest(10).items()))
    by_div = sd.groupby([c.split("_")[1][:4] for c in sd.index]).median().sort_values(ascending=False)
    say("   median by division: " + ", ".join(f"{k} {v:.2f}" for k, v in by_div.items()))

# --- PCA in the two cases --------------------------------------------------
def pca(X, std, k=15):
    Z = X - X.mean(axis=0)
    if std:
        Z = Z / X.std(axis=0, ddof=1)
    U, s, Vt = np.linalg.svd(Z.values, full_matrices=False)
    ev = s ** 2
    return dict(Z=Z, U=U, s=s, V=Vt.T, ev=ev, F=U[:, :k] * np.sqrt(TT))


def bai_ng(P, kmax=15):
    N = P["Z"].shape[1]
    tot = (P["s"] ** 2).sum()
    Vk = np.array([(P["s"][k:] ** 2).sum() / (N * TT) for k in range(kmax + 1)])
    if True:  # ICp2 on the matrix used (for the non-standardised case the scale matters only through the log)
        pen = np.arange(kmax + 1) * (N + TT) / (N * TT) * np.log(min(N, TT))
    icp2 = np.argmin(np.log(Vk) + pen)
    ah = int(np.argmax(P["ev"][:kmax] / P["ev"][1:kmax + 1])) + 1
    return icp2, ah


P = {(lv, std): pca(X, std) for lv, X in ctrl.items() for std in [True, False]}
lab = {True: "standardised", False: "not standardised"}

say("\n=== 2. Explained variance and number of factors ===")
for lv in ctrl:
    for std in [True, False]:
        p = P[(lv, std)]
        sh = p["ev"] / p["ev"].sum()
        k1, k2 = bai_ng(p)
        say(f"{lv:<10} {lab[std]:<19} share of the first 1/2/3/5 factors: "
            f"{sh[0]:.1%} / {sh[:2].sum():.1%} / {sh[:3].sum():.1%} / {sh[:5].sum():.1%}   "
            f"k Bai-Ng ICp2 = {k1}, k Ahn-Horenstein = {k2}")

# --- 3. Concentration of the loadings --------------------------------------
say("\n=== 3. Who makes the factors: effective number of series and main divisions ===")
say("Weight of a series in a factor = loading^2 / sum of loadings^2 (sums to 1).")
say("Effective number of series = 1 / sum of weights^2 (N if all weigh the same).")
conc = []
for lv in ctrl:
    cols = ctrl[lv].columns
    divs = np.array([c.split("_")[1][:4] for c in cols])
    for std in [True, False]:
        V = P[(lv, std)]["V"]
        for j in range(3):
            wgt = V[:, j] ** 2 / (V[:, j] ** 2).sum()
            neff = 1 / (wgt ** 2).sum()
            top = pd.Series(wgt, index=cols).nlargest(5)
            dv = pd.Series(wgt).groupby(divs).sum().sort_values(ascending=False)
            conc.append(dict(level=lv, std=lab[std], factor=j + 1, neff=neff,
                             **{d: dv.get(d, 0) for d in DIV_NAMES}))
            say(f"{lv:<10} {lab[std]:<19} f{j+1}: effective N {neff:6.0f} of {len(cols)}; "
                f"divisions {dv.index[0]} {dv.iloc[0]:.0%}, {dv.index[1]} {dv.iloc[1]:.0%}, "
                f"{dv.index[2]} {dv.iloc[2]:.0%}; top series: " + ", ".join(top.index[:3]))
conc = pd.DataFrame(conc)
conc.to_csv(OUT + "standardisation_concentration.csv", index=False)

# --- 4. Similarity of the factor spaces ----------------------------------------
say("\n=== 4. Canonical correlations between standardised and non-standardised factors (1 = same space) ===")
for lv in ctrl:
    for k in [2, 3, 5]:
        A = P[(lv, True)]["U"][:, :k]
        B = P[(lv, False)]["U"][:, :k]
        cc = np.linalg.svd(A.T @ B, compute_uv=False)
        say(f"{lv:<10} k = {k}: " + ", ".join(f"{c:.2f}" for c in cc))

# --- 5. R2 of the Croatian series in the pre period ------------------------------
say("\n=== 5. R2 of the Croatian series (pre) on the first k factors ===")
for lv, ks in [("groups", [3, 5, 14]), ("divisions", [2, 3, 5])]:
    for s in ["TOTAL", "CP111"]:
        y = hr_deseas(s)[pre]
        row = []
        for std in [True, False]:
            for k in ks:
                X = np.column_stack([np.ones(T0), P[(lv, std)]["F"][pre, :k]])
                e = y - X @ np.linalg.lstsq(X, y, rcond=None)[0]
                row.append(f"{lab[std][:3]} k={k}: {1 - e.var() / y.var():.2f}")
        say(f"{lv:<10} {s:<6} " + "  ".join(row))

# =========================== FIGURES ========================================
# Figure 1: indices and changes of 4 German items, before and after standardisation
examples = [("DE_CP045", "Electricity, gas and fuels"), ("DE_CP072", "Fuels and vehicle use"),
            ("DE_CP041", "Rents"), ("DE_CP111", "Restaurants and cafes")]
examples = [(i, n) for i, n in examples if i in W.columns]
cols4 = [C_STD, C_RAW, C_3, "#6250d6"]
fig, ax = plt.subplots(3, 1, figsize=(10, 10), sharex=True)
for (i, n), c in zip(examples, cols4):
    lvl = W[i] / W[i].iloc[0] * 100
    ax[0].plot(lvl.index, lvl.values, color=c, label=n)
    x = ctrl["groups"][i]
    ax[1].plot(date, x.values, color=c, lw=0.9)
    ax[2].plot(date, ((x - x.mean()) / x.std()).values, color=c, lw=0.9)
ax[0].set_title("HICP indices (December 2004 = 100): same unit, different paths", loc="left")
ax[1].set_title("Deseasonalised monthly changes, in percentage points (not standardised)", loc="left")
ax[2].set_title("The same changes standardised (mean 0, standard deviation 1)", loc="left")
ax[0].legend(frameon=False, ncol=2)
ax[1].set_ylabel("p.p. per month")
ax[2].set_ylabel("standard deviations")
fig.suptitle("Germany, 4 ECOICOP control groups", x=0.01, ha="left", fontsize=12, color=INK)
fig.savefig(FIG + "standardisation_1_examples.png")
plt.close(fig)

# Figure 2: distribution of the standard deviations
fig, ax = plt.subplots(1, 2, figsize=(11, 4), sharey=False)
for a, lv in zip(ax, ["groups", "divisions"]):
    sd = ctrl[lv].std()
    bins = np.logspace(np.log10(sd.min() * 0.9), np.log10(sd.max() * 1.1), 40)
    a.hist(sd, bins=bins, color=C_STD, edgecolor="white", linewidth=0.8)
    a.set_xscale("log")
    ticks = [0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10]
    a.set_xticks(ticks)
    a.set_xticklabels([f"{t:g}" for t in ticks])
    a.minorticks_off()
    a.set_xlabel("monthly standard deviation (p.p., log scale)")
    a.set_ylabel("number of series")
    top = a.get_ylim()[1]
    for (q, t), hgt in zip([(0.1, "p10"), (0.5, "median"), (0.9, "p90")], [0.97, 0.89, 0.97]):
        v = sd.quantile(q)
        a.axvline(v, color=MUTED, lw=1, ls="--")
        a.text(v * 1.04, top * hgt, f"{t} {v:.2f}", color=INK, fontsize=8,
               va="top", bbox=dict(facecolor="white", edgecolor="none", pad=1))
    a.set_title(f"Controls: {lv} (N = {len(sd)}), max/min = {sd.max()/sd.min():.0f}", loc="left")
fig.savefig(FIG + "standardisation_2_std_dev.png")
plt.close(fig)

# Figure 3: median standard deviation by division
fig, ax = plt.subplots(figsize=(8, 5))
sd = ctrl["groups"].std()
md = sd.groupby([c.split("_")[1][:4] for c in sd.index]).median().sort_values()
ax.barh([DIV_NAMES[d] for d in md.index], md.values, color=C_STD, height=0.6)
for yv, v in enumerate(md.values):
    ax.text(v, yv, f" {v:.2f}", va="center", color=INK, fontsize=8)
ax.set_xlabel("median standard deviation of the groups (p.p. per month)")
ax.set_title("How volatile each division is (groups of the 25 countries)", loc="left")
ax.grid(axis="y", visible=False)
fig.savefig(FIG + "standardisation_3_division_volatility.png")
plt.close(fig)

# Figure 4: explained variance (scree), standardised against not
fig, ax = plt.subplots(1, 2, figsize=(11, 4))
for a, lv in zip(ax, ["groups", "divisions"]):
    for std, c in [(True, C_STD), (False, C_RAW)]:
        ev = P[(lv, std)]["ev"]
        a.plot(range(1, 16), ev[:15] / ev.sum() * 100, color=c, marker="o", ms=4, label=lab[std])
    a.set_xlabel("principal component")
    a.set_ylabel("% of panel variance")
    a.set_title(f"Controls: {lv}", loc="left")
    a.legend(frameon=False)
fig.savefig(FIG + "standardisation_4_explained_variance.png")
plt.close(fig)

# Figure 5: which divisions the first 3 factors come from
for lv in ["groups", "divisions"]:
    fig, ax = plt.subplots(1, 3, figsize=(13, 5), sharey=True)
    divs = list(DIV_NAMES)
    for j in range(3):
        a = ax[j]
        ypos = np.arange(len(divs))
        for off, std, c in [(-0.2, True, C_STD), (0.2, False, C_RAW)]:
            r = conc[(conc.level == lv) & (conc["std"] == lab[std]) & (conc.factor == j + 1)].iloc[0]
            a.barh(ypos + off, [r[d] * 100 for d in divs], height=0.38, color=c,
                   label=f"{lab[std]} (eff. N {r.neff:.0f})")
        a.set_yticks(ypos)
        a.set_yticklabels([DIV_NAMES[d] for d in divs])
        a.invert_yaxis()
        a.set_xlabel("% of the factor")
        a.set_title(f"Factor {j+1}", loc="left")
        a.legend(frameon=False, fontsize=8, loc="lower right")
        a.grid(axis="y", visible=False)
    fig.suptitle(f"Weight of each division in the first 3 factors (controls: {lv})",
                 x=0.01, ha="left", fontsize=12, color=INK)
    fig.savefig(FIG + f"standardisation_5_factor_composition_{lv}.png")
    plt.close(fig)

# Figure 6: first factor over time
fig, ax = plt.subplots(2, 1, figsize=(10, 6), sharex=True)
for a, lv in zip(ax, ["groups", "divisions"]):
    for std, c in [(True, C_STD), (False, C_RAW)]:
        f = P[(lv, std)]["F"][:, 0]
        ref = P[(lv, True)]["F"][:, 0]
        f = f * np.sign(np.corrcoef(f, ref)[0, 1])
        a.plot(date, f, color=c, lw=1, label=lab[std])
    a.axvline(pd.Timestamp("2023-01-01"), color=MUTED, ls="--", lw=1)
    a.set_title(f"First factor, controls: {lv}", loc="left")
    a.legend(frameon=False, ncol=2)
fig.savefig(FIG + "standardisation_6_first_factor.png")
plt.close(fig)

with open(OUT + "standardisation.txt", "w") as fh:
    fh.write("\n".join(out) + "\n")
print("Figures saved in", FIG)
