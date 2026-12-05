"""
Checks on the transformations (design document v2.10, Section 5.5) - Sara and Memi.

Part A. Seasonality: Canova-Hansen (1995) test on the monthly changes of the
        log price of TOTAL and CP111 (Croatian pre period only) and of the controls.
        H0: stable deterministic seasonality (fixed monthly dummies).
        H1: changing seasonality / seasonal unit root.
        Complementary diagnostic: autocorrelation at lag 12 of Delta_12.
Part B. Dummies (impulses and steps) for the Croatian series:
        1. search for outliers in the residuals of the pre-period regression
           (t of the impulse month by month, Bonferroni threshold);
        2. impulse at the documented dates (VAT, price caps);
        3. breakdown by division of the anomalous months of TOTAL;
        4. break in the constant (Andrews sup-F) for TOTAL and CP111;
        5. how much the constant, loadings and counterfactual change with the dummies;
        6. cross-validation for CP111: 2013 step against 2017 VAT over several months.

Uses only the Croatian pre period (2005-2022). The controls are used over the
whole sample, as in the design document (they are not treated). No Croatian
post-period data enter the calculations.

Usage (from the repository root, like the R scripts):
      python3 python/phase1_transformation_choices/seasonality_dummy_checks.py
Output: output/phase1_transformation_choices/seasonality_standardisation/ ; summary in docs/phase1_transformation_choices/seasonality_dummy_checks.md
Packages: numpy, pandas, pyreadr.
"""

import sys
import numpy as np
import pandas as pd
import pyreadr

import os

RAW = "data/raw/"
OUT = "output/phase1_transformation_choices/seasonality_standardisation/"
os.makedirs(OUT, exist_ok=True)
f_hicp = sys.argv[1] if len(sys.argv) > 1 else RAW + "hicp_minr_I25.rds"
f_iw = sys.argv[2] if len(sys.argv) > 2 else RAW + "hicp_iw.rds"

DONOR = ["AT", "BE", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HU",
         "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"]
out = []


def say(*a):
    s = " ".join(str(x) for x in a)
    print(s)
    out.append(s)


# ---------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------
h = pyreadr.read_r(f_hicp)[None]
h["time"] = pd.to_datetime(h["time"] + "-01")
h = h[(h.time >= "2004-12-01") & (h.time <= "2025-12-01")]
h = h[h.geo.isin(DONOR + ["HR"])]
lev = np.where(h.coicop18 == "TOTAL", "total",
      np.where(h.coicop18.str.fullmatch(r"CP\d{2}"), "division",
      np.where(h.coicop18.str.fullmatch(r"CP\d{3}"), "group", "")))
h = h[lev != ""].assign(level=lev[lev != ""])
h["id"] = h.geo + "_" + h.coicop18
W = h.pivot(index="time", columns="id", values="values").sort_index()
assert len(W) == 253
infl_all = 100 * np.log(W).diff().iloc[1:]
date = infl_all.index
TT = len(date)
T0 = int((date <= "2022-12-01").sum())
month = date.month.values
year = date.year.values
assert TT == 252 and T0 == 216

meta = h.drop_duplicates("id").set_index("id")
complete = infl_all.columns[infl_all.notna().all() & (W > 0).all()]


def controls(level):
    ids = [c for c in complete if meta.loc[c, "geo"] in DONOR and meta.loc[c, "level"] == level]
    return infl_all[ids]


ctrl = {"groups": controls("group"), "divisions": controls("division")}
say(f"Complete controls: groups = {ctrl['groups'].shape[1]}, divisions = {ctrl['divisions'].shape[1]}")


def deseas(X, use):
    X = X.copy()
    for m in range(1, 13):
        sel = month == m
        X[sel] = X[sel] - X[use & sel].mean(axis=0)
    return X


def factors(X, k):
    Z = deseas(X.values, np.ones(TT, bool))
    Z = (Z - Z.mean(0)) / Z.std(0, ddof=1)
    U, s, Vt = np.linalg.svd(Z, full_matrices=False)
    F = U[:, :k] * np.sqrt(TT)          # normalisation F'F/T = I
    return F


FAC = {"groups (k=3)": factors(ctrl["groups"], 3), "divisions (k=2)": factors(ctrl["divisions"], 2)}

y_raw = {s: infl_all["HR_" + s].values for s in ["TOTAL", "CP111"]}
pre = np.arange(TT) < T0
t_vat = int(np.where(date == "2017-01-01")[0][0])


def hr_deseas(s, two_sets=None, drop_vat=None, excl_dates=(), shape_only=False):
    """Deseasonalisation of the design document: pre-period means only.
    TOTAL: two sets (2005-12 and 2013-22); CP111: one set, without Jan. 2017.
    excl_dates: other months to exclude from the means (impulses)."""
    two_sets = (s == "TOTAL") if two_sets is None else two_sets
    drop_vat = (s == "CP111") if drop_vat is None else drop_vat
    y = y_raw[s]
    excl = np.isin(date, pd.to_datetime(list(excl_dates)))
    if drop_vat:
        excl[t_vat] = True
    regimes = [year < 2013, year >= 2013] if two_sets else [np.ones(TT, bool)]
    out_y = y.copy()
    for reg in regimes:
        mu = np.array([y[reg & (month == m) & pre & ~excl].mean() for m in range(1, 13)])
        if shape_only:   # the break changes only the shape; the level is that of the whole pre period
            mu = mu - mu.mean() + y[pre & ~excl].mean()
        for m in range(1, 13):
            ss = reg & (month == m)
            out_y[ss] = y[ss] - mu[m - 1]
    return out_y


# ---------------------------------------------------------------------------
# Part A. Canova-Hansen
# ---------------------------------------------------------------------------
# Nyblom-Hansen critical values (Canova and Hansen 1995, Table 1) for degrees of freedom 1..12
CV = {0.10: [0.353, 0.610, 0.846, 1.07, 1.28, 1.49, 1.69, 1.89, 2.10, 2.29, 2.49, 2.69],
      0.05: [0.470, 0.749, 1.01, 1.24, 1.47, 1.68, 1.90, 2.11, 2.32, 2.54, 2.75, 2.96],
      0.01: [0.748, 1.07, 1.35, 1.60, 1.88, 2.12, 2.35, 2.59, 2.82, 3.05, 3.27, 3.51]}


def trig(t):
    cols, names = [], []
    for j in range(1, 6):
        cols += [np.cos(2 * np.pi * j * t / 12), np.sin(2 * np.pi * j * t / 12)]
        names += [f"{j}pi/6"] * 2
    cols.append(np.cos(np.pi * t))
    names.append("pi")
    return np.column_stack(cols), np.array(names)


def nw(V, m):
    T = len(V)
    O = V.T @ V / T
    for l in range(1, m + 1):
        G = V[l:].T @ V[:-l] / T
        O += (1 - l / (m + 1)) * (G + G.T)
    return O


def canova_hansen(y, X=None, lag1=True, m=None, freq=None):
    """Canova-Hansen L statistic. y: stationary series (monthly changes).
    X: additional regressors (factors, dummies); lag1: includes y_{t-1} as in CH (1995).
    freq: None = joint test on all 11 components; otherwise '1pi/6',...,'pi'."""
    t = np.arange(1, len(y) + 1)
    F, names = trig(t)
    Z = [np.ones(len(y))]
    if X is not None:
        Z.append(X)
    if lag1:
        Z.append(np.r_[np.nan, y[:-1]])
    Z = np.column_stack(Z + [F])
    ok = ~np.isnan(Z).any(1)
    Z, yy, F = Z[ok], y[ok], F[ok]
    T = len(yy)
    b = np.linalg.lstsq(Z, yy, rcond=None)[0]
    e = yy - Z @ b
    sel = np.ones(F.shape[1], bool) if freq is None else names == freq
    Fs = F[:, sel]
    m = int(round(T ** (1 / 3))) if m is None else m
    V = Fs * e[:, None]
    O = nw(V, m)
    S = np.cumsum(V, axis=0)
    L = np.einsum("ti,ij,tj->", S, np.linalg.inv(O), S) / T ** 2
    return L, int(sel.sum())


def stars(L, df):
    if L > CV[0.01][df - 1]:
        return "***"
    if L > CV[0.05][df - 1]:
        return "**"
    if L > CV[0.10][df - 1]:
        return "*"
    return ""


FREQS = ["1pi/6", "2pi/6", "3pi/6", "4pi/6", "5pi/6", "pi"]


def ch_row(label, y, X=None, m=None, lag1=True):
    L, df = canova_hansen(y, X, lag1=lag1, m=m)
    row = f"  {label:<46} L = {L:5.2f}{stars(L, df):<3} (df {df}, 5% c.v. {CV[0.05][df-1]})"
    worst = []
    for fq in FREQS:
        Lf, dff = canova_hansen(y, X, lag1=lag1, m=m, freq=fq)
        if Lf > CV[0.05][dff - 1]:
            worst.append(f"{fq}: {Lf:.2f}{stars(Lf, dff)}")
    row += "  | frequencies rejected at 5%: " + (", ".join(worst) if worst else "none")
    say(row)
    return L, df


say("\n" + "=" * 100)
say("PART A. CANOVA-HANSEN TEST (H0: stable deterministic seasonality)")
say("=" * 100)
say("Variable: monthly change of the log price (not deseasonalised: the seasonal dummies are in")
say("the test regression). Regressors: constant, y(t-1), 11 trigonometric terms; where indicated")
say("also the control factors. Newey-West errors, bandwidth m = T^(1/3) (and m = 12).")
say("* 10%, ** 5%, *** 1%. Nyblom-Hansen critical values (Canova and Hansen, 1995, Tab. 1).")

Fg = FAC["groups (k=3)"]
step13 = (year >= 2013).astype(float)
imp17 = (np.arange(TT) == t_vat).astype(float)

for s in ["TOTAL", "CP111"]:
    y = y_raw[s]
    say(f"\n--- HR {s} ---")
    for lab, sel, extra in [
        ("whole pre 2005-2022", pre, None),
        ("2005-2012", pre & (year < 2013), None),
        ("2013-2022", pre & (year >= 2013), None),
    ]:
        for m in [None, 12]:
            X = None if extra is None else extra[sel]
            ch_row(f"{lab}, m={'T^1/3' if m is None else m}", y[sel], X, m=m)
        ch_row(f"{lab}, + 3 factors (groups)", y[sel], Fg[sel])
    if s == "CP111":
        sel = pre
        X = np.column_stack([Fg[sel], step13[sel], imp17[sel]])
        ch_row("whole pre, + factors + 2013 step + 2017 impulse", y[sel], X)
        ch_row("whole pre, + 2013 step + 2017 impulse", y[sel], X[:, 3:])
        ch_row("whole pre, + 2017 impulse (no factors)", y[pre], imp17[pre][:, None])
    if s == "TOTAL":
        D13 = np.column_stack([((month == m) & (year >= 2013)).astype(float) for m in range(1, 13)])
        ch_row("whole pre, + monthly dummies x from 2013 (break)", y[pre], D13[pre])
        ch_row("whole pre, + break + 3 factors", y[pre], np.column_stack([D13[pre], Fg[pre]]))
        sel = pre & (year >= 2013) & (year <= 2021)
        ch_row("2013-2021 (without 2022)", y[sel])
        sel = pre & (year >= 2013)
        imp22 = (date == "2022-04-01").astype(float)
        ch_row("2013-2022 + Apr. 2022 impulse", y[sel], imp22[sel][:, None])
        sel = pre & (year >= 2013) & (year <= 2018)
        ch_row("2013-2018 (before the 'tourist' July)", y[sel])

# Delta_12: if seasonality is deterministic, Delta_12 over-differences and
# the lag-12 autocorrelation of Delta_12 y tends to -0.5.
say("\nComplementary diagnostic: lag-12 autocorrelation of Delta_12 y (pre).")
say("With deterministic seasonality one expects about -0.5 (over-differencing);")
say("with a seasonal unit root about 0.")


def acf(x, l):
    x = x[~np.isnan(x)] - np.nanmean(x)
    return float(np.sum(x[l:] * x[:-l]) / np.sum(x * x))


for s in ["TOTAL", "CP111"]:
    y = y_raw[s][pre]
    d12 = y[12:] - y[:-12]
    yd = hr_deseas(s)[pre]
    say(f"  {s:<6} ACF12(Delta_12 y) = {acf(d12, 12):+.2f}   ACF12(y deseas. design) = {acf(yd, 12):+.2f}"
        f"   (band +/-{2/np.sqrt(len(yd)):.2f})")

# Controls: whole sample 2005-2025, joint test only
say("\nControls (whole sample 2005-2025, joint test, m = T^(1/3)):")
for lv in ["divisions", "groups"]:
    X = ctrl[lv]
    res = []
    for c in X.columns:
        L, df = canova_hansen(X[c].values)
        res.append((c, L))
    r = pd.DataFrame(res, columns=["id", "L"]).set_index("id")
    r["country"] = [i.split("_")[0] for i in r.index]
    r["item"] = [i.split("_")[1] for i in r.index]
    rej5 = r.L > CV[0.05][10]
    say(f"  {lv:<10} series {len(r):4d}: reject H0 at 5% {rej5.mean():5.1%}, at 1% "
        f"{(r.L > CV[0.01][10]).mean():5.1%}")
    if lv == "divisions":
        tab = r.assign(rej=rej5).groupby("item").rej.mean().sort_values(ascending=False)
        say("    share of countries rejecting, by division: " +
            ", ".join(f"{k} {v:.0%}" for k, v in tab.items()))
    r.to_csv(OUT + f"ch_controls_{lv}.csv")

# Same test on the controls with the 2013 break (monthly dummies x from 2013 among the regressors)
say("  For comparison, division controls with monthly dummies interacted with 'from 2013' among the regressors:")
D13 = np.column_stack([((month == m) & (year >= 2013)).astype(float) for m in range(1, 13)])
rej = []
for c in ctrl["divisions"].columns:
    L, _ = canova_hansen(ctrl["divisions"][c].values, D13)
    rej.append(L > CV[0.05][10])
say(f"    reject at 5%: {np.mean(rej):.1%}")

# Residual seasonality in the factors: the controls have a single set of means,
# so changing seasonality ends up in the factors. R2 of each factor on
# 12 monthly dummies and on the 12 dummies x 'from 2013' (F test of the 11 shape restrictions).
say("\nResidual seasonality in the factors (whole sample): F of the monthly dummies x 'from 2013'")
for fac_lab, Fm in FAC.items():
    for j in range(Fm.shape[1]):
        f = Fm[:, j]
        M = np.column_stack([(month == m).astype(float) for m in range(1, 13)])
        X0 = np.column_stack([M, (year >= 2013).astype(float)])
        X1 = np.column_stack([X0, M[:, :11] * (year >= 2013)[:, None]])
        e0 = f - X0 @ np.linalg.lstsq(X0, f, rcond=None)[0]
        e1 = f - X1 @ np.linalg.lstsq(X1, f, rcond=None)[0]
        Fst = ((e0 @ e0 - e1 @ e1) / 11) / (e1 @ e1 / (TT - X1.shape[1]))
        say(f"  {fac_lab:<16} factor {j+1}: F(11, {TT - X1.shape[1]}) = {Fst:5.2f}   (5% c.v. about 1.84)")

# ---------------------------------------------------------------------------
# Part B. Dummies
# ---------------------------------------------------------------------------
say("\n" + "=" * 100)
say("PART B. DUMMIES (IMPULSES AND STEPS) FOR THE CROATIAN SERIES")
say("=" * 100)

T_pre = T0
bonf = 3.71   # z_(1 - 0.025/216): Bonferroni threshold for 216 months, 5% two-sided


def ols(y, X):
    b, *_ = np.linalg.lstsq(X, y, rcond=None)
    e = y - X @ b
    n, k = X.shape
    s2 = e @ e / (n - k)
    XtXi = np.linalg.pinv(X.T @ X)
    se = np.sqrt(np.diag(XtXi) * s2)
    return b, se, e, s2, XtXi


def studentized(y, X):
    """t of the impulse in each month = externally studentised residual."""
    b, se, e, s2, XtXi = ols(y, X)
    n, k = X.shape
    hh = np.einsum("ij,jk,ik->i", X, XtXi, X)
    s2_i = ((n - k) * s2 - e ** 2 / (1 - hh)) / (n - k - 1)
    return e / np.sqrt(s2_i * (1 - hh))


EVENTS = {
    "2009-08-01": "standard VAT 22 -> 23%",
    "2012-03-01": "standard VAT 23 -> 25%",
    "2013-01-01": "restaurant VAT 25 -> 10%",
    "2014-01-01": "reduced VAT 10 -> 13% (restaurants)",
    "2017-01-01": "restaurant VAT 13 -> 25%",
    "2020-01-01": "restaurant food VAT 13%",
    "2022-04-01": "energy package Apr. 2022 (regulated prices + VAT)",
    "2022-10-01": "energy price caps (Oct. 2022)",
}

for fac_lab, F in FAC.items():
    say(f"\n##### Factors from the controls: {fac_lab} #####")
    for s in ["TOTAL", "CP111"]:
        y = hr_deseas(s, drop_vat=False)[pre]      # here January 2017 stays in the means: we assess it
        base = [np.ones(T_pre), F[pre]]
        if s == "CP111":
            base.append(step13[pre][:, None])
        X = np.column_stack(base)
        tst = studentized(y, X)
        say(f"\n  HR {s}: pre-period regression on constant + factors" + (" + 2013 step" if s == "CP111" else "")
            + f". Months with |impulse t| > 3 (Bonferroni 5% threshold = {bonf}):")
        idx = np.argsort(-np.abs(tst))
        for i in idx:
            if abs(tst[i]) <= 3:
                break
            ev = EVENTS.get(str(date[i].date()), "")
            say(f"    {date[i]:%Y-%m}  t = {tst[i]:+6.2f}{'  (beyond Bonferroni)' if abs(tst[i]) > bonf else ''}"
                f"  y deseas. = {y[i]:+.2f}  {ev}")
        say("    Documented dates:")
        for d, ev in EVENTS.items():
            i = int(np.where(date == d)[0][0])
            say(f"      {d[:7]}  t = {tst[i]:+6.2f}   ({ev})")

# --- B.3 Breakdown by division of the anomalous months of TOTAL -----------------------
say("\n--- Breakdown of the anomalous months of TOTAL by Croatian division ---")
iw = pyreadr.read_r(f_iw)[None]
iw = iw[(iw.geo == "HR")]
divs = sorted(c for c in infl_all.columns if c.startswith("HR_CP") and len(c) == 7)


def deseas_pre(x):
    o = x.copy()
    for m in range(1, 13):
        o[month == m] = x[month == m] - np.nanmean(x[(month == m) & pre])
    return o


F = FAC["groups (k=3)"]
yT = hr_deseas("TOTAL")[pre]
tT = studentized(yT, np.column_stack([np.ones(T_pre), F[pre]]))
flag = [i for i in np.argsort(-np.abs(tT)) if abs(tT[i]) > 3]
for i in flag:
    yr = date[i].year
    contr = {}
    for d in divs:
        wv = iw[(iw.coicop18 == d.split("_")[1]) & (iw.time == str(yr))]["values"]
        if len(wv) == 0 or np.isnan(infl_all[d].values[i]):
            continue
        contr[d.split("_")[1]] = float(wv.iloc[0]) / 1000 * deseas_pre(infl_all[d].values)[i]
    top = sorted(contr.items(), key=lambda kv: -abs(kv[1]))[:3]
    say(f"  {date[i]:%Y-%m} (t = {tT[i]:+.2f}, TOTAL deseas. {yT[i]:+.2f}): main contributions "
        + ", ".join(f"{k} {v:+.2f}" for k, v in top))

# January 2017 in TOTAL: weight of CP111
w17 = float(iw[(iw.coicop18 == "CP111") & (iw.time == "2017")]["values"].iloc[0])
say(f"\n  January 2017: weight of CP111 in Croatian TOTAL = {w17:.1f} per mille; contribution of the VAT shock to TOTAL"
    f" about {w17/1000*(y_raw['CP111'][t_vat]-0.13):.2f} p.p.; impulse t in TOTAL = {tT[t_vat]:+.2f}")

# --- B.4 Break in the constant: Andrews sup-F ------------------------------------------
say("\n--- Break in the constant (Andrews sup-F, 15% trimming; c.v. 10% = 7.17, 5% = 8.85, 1% = 12.35) ---")


def supF(y, Xb):
    n = len(y)
    b0, _, e0, *_ = ols(y, Xb)
    ssr0 = e0 @ e0
    res = []
    for tb in range(int(0.15 * n), int(0.85 * n)):
        D = (np.arange(n) >= tb).astype(float)[:, None]
        X1 = np.column_stack([Xb, D])
        _, _, e1, *_ = ols(y, X1)
        ssr1 = e1 @ e1
        res.append(((ssr0 - ssr1) / (ssr1 / (n - X1.shape[1])), tb))
    Fm, tb = max(res)
    return Fm, date[tb]


for s, kw, lab in [("TOTAL", dict(two_sets=False), "TOTAL, one set of means"),
                   ("TOTAL", dict(two_sets=True), "TOTAL, two sets of means (design)"),
                   ("TOTAL", dict(two_sets=True, shape_only=True), "TOTAL, two sets, shape only"),
                   ("CP111", dict(), "CP111, one set, without Jan. 2017")]:
    for fac_lab, F in FAC.items():
        y = hr_deseas(s, **kw)[pre]
        Xb = [np.ones(T_pre), F[pre]]
        if s == "CP111":
            Xb.append(imp17[pre][:, None])
        Fm, d = supF(y, np.column_stack(Xb))
        say(f"  {lab:<38} {fac_lab:<16} sup-F = {Fm:6.2f} at {d:%Y-%m}")

# --- B.5 How much the dummies matter for constant, loadings and counterfactual --------
say("\n--- Effect of the dummies on the pre-period estimate and on the counterfactual (factors: groups, k=3) ---")
say("    Cumulative counterfactual on the log level (sum of predicted changes + seasonal means),")
say("    difference relative to the design specification, at h = 1, 12, 36 months from Dec. 2022.")
F = FAC["groups (k=3)"]
imp22 = (date == "2022-04-01").astype(float)
imp12 = (date == "2012-05-01").astype(float)


def counterfactual(s, dummies, **kw):
    y = hr_deseas(s, **kw)
    excl_dates = kw.get("excl_dates", ())
    X = np.column_stack([np.ones(TT), F] + [d[:, None] for d in dummies.values()])
    Xpost = X.copy()
    for j, (nm, d) in enumerate(dummies.items()):
        Xpost[:, 1 + F.shape[1] + j] = 1.0 if nm == "step" else 0.0
    b, se, *_ = ols(y[pre], X[pre])
    pred = Xpost[~pre] @ b
    # Croatian pre-period seasonal means (for TOTAL those of 2013-22) added back
    yr = y_raw[s]
    excl = np.isin(date, pd.to_datetime(list(excl_dates)))
    if kw.get("drop_vat", s == "CP111"):
        excl[t_vat] = True
    reg = year >= 2013 if kw.get("two_sets", s == "TOTAL") else np.ones(TT, bool)
    mu = np.array([yr[pre & reg & (month == m) & ~excl].mean() for m in range(1, 13)])
    if kw.get("shape_only", False):
        mu = mu - mu.mean() + yr[pre & ~excl].mean()
    lvl = np.cumsum(pred + mu[month[~pre] - 1])
    return b, se, lvl[[0, 11, 35]]


specs = {
    "TOTAL": [("design: two sets, no dummy", {}, {}),
              ("two sets shape only (level of the whole pre)", {}, dict(shape_only=True)),
              ("one set of means", {}, dict(two_sets=False)),
              ("two sets + Jan. 2017 impulse", {"imp17": imp17}, {}),
              ("two sets + Apr. 2022 impulse (also out of the means)", {"imp22": imp22}, dict(excl_dates=["2022-04-01"])),
              ("two sets + Apr. 2022 impulse (regression only)", {"imp22": imp22}, {}),
              ("two sets + Apr. 2022 and May 2012 impulses", {"imp22": imp22, "imp12": imp12},
               dict(excl_dates=["2022-04-01", "2012-05-01"]))],
    "CP111": [("design: step + impulse, Jan.17 out of the means", {"step": step13, "imp17": imp17}, {}),
              ("no impulse, Jan.17 in the means", {"step": step13}, dict(drop_vat=False)),
              ("impulse but Jan.17 in the means", {"step": step13, "imp17": imp17}, dict(drop_vat=False)),
              ("no step", {"imp17": imp17}, {}),
              ("no dummy", {}, dict(drop_vat=False)),
              ("design + Apr. 2022 impulse (also out of the means)", {"step": step13, "imp17": imp17, "imp22": imp22},
               dict(excl_dates=["2022-04-01"])),
              ("design + Feb. and Jun. 2017 impulses (out of the means)",
               {"step": step13, "imp17": imp17, "imp17b": (date == "2017-02-01").astype(float),
                "imp17c": (date == "2017-06-01").astype(float)}, dict(excl_dates=["2017-02-01", "2017-06-01"])),
              ("no step, Jan/Feb/Jun 2017 impulses (out of the means)",
               {"imp17": imp17, "imp17b": (date == "2017-02-01").astype(float),
                "imp17c": (date == "2017-06-01").astype(float)}, dict(excl_dates=["2017-02-01", "2017-06-01"])),
              ("no step, all of 2017 out of the estimation",
               {f"imp_{m:02d}": (date == f"2017-{m:02d}-01").astype(float) for m in range(1, 13)},
               dict(excl_dates=[f"2017-{m:02d}-01" for m in range(1, 13)]))],
}
for s, lst in specs.items():
    say(f"\n  HR {s}")
    ref = None
    for lab, dm, kw in lst:
        b, se, lvl = counterfactual(s, dm, **kw)
        if ref is None:
            ref = lvl
        extra = ""
        if "step" in dm:
            extra += f" step {b[4]:+.3f} (t {b[4]/se[4]:+.1f})"
        for nm in dm:
            if nm.startswith("imp"):
                j = 1 + F.shape[1] + list(dm).index(nm)
                extra += f" {nm} {b[j]:+.2f} (t {b[j]/se[j]:+.1f})"
        say(f"    {lab:<58} const. {b[0]:+.3f} lambda {np.round(b[1:4], 3)}{extra}")
        say(f"      cumulative counterfactual h=1,12,36: {np.round(lvl, 2)}  diff. vs design: {np.round(lvl - ref, 2)}")

with open(OUT + "seasonality_dummy_checks.txt", "w") as fh:
    fh.write("\n".join(out) + "\n")

# --- B.6 Cross-validation for CP111: 2013 step against 2017 VAT over several months ----
# Same scheme as v2.8: 61 origins (from Dec. 2014 to Dec. 2019), expanding window,
# error on the log level at h = 1, 12, 36. Croatian seasonal means and coefficients recomputed
# at each origin; factors from the controls (groups, k = 3) on the whole sample (not treated).
# A dummy enters only if its date falls in the estimation window; in the forecast
# the impulse is 0 and the step is 1.
say("\n--- Cross-validation CP111 (PCR, groups k=3): 2013 step against 2017 VAT over several months ---")
F = FAC["groups (k=3)"]
imp_dates = {"jan17": "2017-01-01", "feb17": "2017-02-01", "jun17": "2017-06-01"}
imp_dates.update({f"m{m:02d}_17": f"2017-{m:02d}-01" for m in range(1, 13)})
year17 = [f"m{m:02d}_17" for m in range(1, 13)]
cv_specs = {
    "design: 2013 step + Jan.17 impulse": (True, ["jan17"]),
    "2013 step + Jan/Feb/Jun 17 impulses": (True, ["jan17", "feb17", "jun17"]),
    "no step + Jan/Feb/Jun 17 impulses": (False, ["jan17", "feb17", "jun17"]),
    "no step + Jan.17 impulse": (False, ["jan17"]),
    "no dummy": (False, []),
    "no step, all of 2017 out of the estimation": (False, year17),
    "2013 step, all of 2017 out of the estimation": (True, year17),
}
yr = y_raw["CP111"]
origins = range(120, 181)
HH = [1, 12, 36]
fw17 = lambda o: o < t_vat + 12   # forecast windows that contain months of 2017


def cv_errors(step, imps):
    E = []
    for o in origins:
        est = np.arange(TT) < o
        dts = sorted({int(np.where(date == imp_dates[k])[0][0]) for k in imps})
        dts = [i for i in dts if i < o]
        excl = np.zeros(TT, bool)
        excl[dts] = True
        mu = np.array([yr[est & (month == m) & ~excl].mean() for m in range(1, 13)])
        y = yr - mu[month - 1]
        cols = [np.ones(TT), F]
        if step:
            cols.append(step13[:, None])
        for i in dts:
            cols.append((np.arange(TT) == i).astype(float)[:, None])
        X = np.column_stack(cols)
        b = np.linalg.lstsq(X[est], y[est], rcond=None)[0]
        Xf = X[o:o + 36].copy()
        Xf[:, 1 + F.shape[1] + (1 if step else 0):] = 0.0
        if step:
            Xf[:, 1 + F.shape[1]] = step13[o:o + 36]
        pred = Xf @ b + mu[month[o:o + 36] - 1]
        err = np.cumsum(yr[o:o + 36]) - np.cumsum(pred)
        E.append(err[[h - 1 for h in HH]])
    return np.array(E)


for lab, (st, imps) in cv_specs.items():
    E = cv_errors(st, imps)
    keep = np.array([not fw17(o) for o in origins])
    rm = np.sqrt((E ** 2).mean(0))
    rk = np.sqrt((E[keep] ** 2).mean(0))
    bias = E.mean(0)
    say(f"  {lab:<44} RMSE h=1,12,36: {np.round(rm, 2)}  mean error: {np.round(bias, 2)}"
        f"  | without windows containing 2017 ({keep.sum()} origins): {np.round(rk, 2)}")

with open(OUT + "seasonality_dummy_checks.txt", "w") as fh:
    fh.write("\n".join(out) + "\n")
