"""
Standardizzazione dei controlli prima della PCA: serve? (memorandum, Sezione 5.5)

Tutte le serie sono nella stessa unita' (punti percentuali al mese), ma non hanno
la stessa variabilita'. Qui si confronta la PCA sui controlli
  (a) standardizzati: media 0 e varianza 1 (scelta del memorandum);
  (b) non standardizzati: solo media 0 (PCA sulla matrice di covarianza).

Controlli:
  1. dispersione delle deviazioni standard (quali serie sono le piu' volatili);
  2. varianza spiegata e numero di fattori (Bai e Ng ICp2, Ahn e Horenstein);
  3. concentrazione dei caricamenti: quante serie e quali divisioni "fanno" ogni
     fattore (numero effettivo di serie = 1 / somma dei pesi al quadrato);
  4. quanto si somigliano i due spazi dei fattori (correlazioni canoniche);
  5. R2 delle serie croate (TOTAL, CP111) sui fattori nel pre.
La cross-validation (il criterio decisivo) e' in R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R.

Figure in output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_*.png; tabelle in
output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/standardizzazione.txt.
Uso, dalla cartella principale del progetto:  python3 python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py
Pacchetti: numpy, pandas, pyreadr, matplotlib.
"""

import os
import numpy as np
import pandas as pd
import pyreadr
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

FIG = "output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/"
OUT = "output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/"
os.makedirs(FIG, exist_ok=True)
os.makedirs(OUT, exist_ok=True)

DONOR = ["AT", "BE", "CY", "CZ", "DE", "DK", "EE", "EL", "ES", "FI", "FR", "HU",
         "IE", "IT", "LT", "LU", "LV", "MT", "NL", "PL", "PT", "RO", "SE", "SI", "SK"]
DIV_NAMES = {"CP01": "Alimentari", "CP02": "Alcolici e tabacco", "CP03": "Abbigliamento",
             "CP04": "Abitazione ed energia", "CP05": "Mobili e casa", "CP06": "Salute",
             "CP07": "Trasporti", "CP08": "Comunicazioni", "CP09": "Ricreazione",
             "CP10": "Istruzione", "CP11": "Ristoranti e alberghi", "CP12": "Assicurazioni e finanza",
             "CP13": "Cura della persona e altro"}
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


# --- Dati (come 04_confronto_livelli.R) -----------------------------------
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
mese = date.month.values
TT, T0 = len(date), int((date <= "2022-12-01").sum())
pre = np.arange(TT) < T0


def destag(X):
    X = X.copy()
    for m in range(1, 13):
        X[mese == m] -= X[mese == m].mean(axis=0)
    return X


ctrl = {}
for lv, pat in [("gruppi", r"[A-Z]{2}_CP\d{3}"), ("divisioni", r"[A-Z]{2}_CP\d{2}")]:
    cols = [c for c in infl.columns if pd.Series(c).str.fullmatch(pat).iloc[0] and c[:2] in DONOR]
    ctrl[lv] = pd.DataFrame(destag(infl[cols].values), index=date, columns=cols)
say(f"Controlli: gruppi {ctrl['gruppi'].shape[1]}, divisioni {ctrl['divisioni'].shape[1]}; T = {TT}")


def hr_destag(s):
    y = infl["HR_" + s].values.copy()
    anno = date.year.values
    excl = np.zeros(TT, bool)
    if s == "CP111":
        excl[date == "2017-01-01"] = True
    regimi = [anno < 2013, anno >= 2013] if s == "TOTAL" else [np.ones(TT, bool)]
    o = y.copy()
    for reg in regimi:
        for m in range(1, 13):
            ss = reg & (mese == m)
            o[ss] = y[ss] - y[ss & pre & ~excl].mean()
    return o


# --- 1. Dispersione delle deviazioni standard --------------------------------
say("\n=== 1. Deviazioni standard delle variazioni mensili destagionalizzate (p.p.) ===")
for lv, X in ctrl.items():
    sd = X.std(ddof=1)
    q = sd.quantile([0.1, 0.5, 0.9])
    say(f"{lv:<10} p10 {q[0.1]:.2f}  mediana {q[0.5]:.2f}  p90 {q[0.9]:.2f}  "
        f"p90/p10 {q[0.9]/q[0.1]:.1f}  max/min {sd.max()/sd.min():.0f}  "
        f"quota di varianza totale delle 5% serie piu' volatili: "
        f"{(sd**2).nlargest(int(0.05*len(sd))).sum()/(sd**2).sum():.0%}")
    say("   10 piu' volatili: " + ", ".join(f"{i} {v:.2f}" for i, v in sd.nlargest(10).items()))
    say("   10 meno volatili: " + ", ".join(f"{i} {v:.2f}" for i, v in sd.nsmallest(10).items()))
    by_div = sd.groupby([c.split("_")[1][:4] for c in sd.index]).median().sort_values(ascending=False)
    say("   mediana per divisione: " + ", ".join(f"{k} {v:.2f}" for k, v in by_div.items()))

# --- PCA nei due casi ------------------------------------------------------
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
    if True:  # ICp2 sulla matrice usata (per i non standardizzati la scala conta solo tramite log)
        pen = np.arange(kmax + 1) * (N + TT) / (N * TT) * np.log(min(N, TT))
    icp2 = np.argmin(np.log(Vk) + pen)
    ah = int(np.argmax(P["ev"][:kmax] / P["ev"][1:kmax + 1])) + 1
    return icp2, ah


P = {(lv, std): pca(X, std) for lv, X in ctrl.items() for std in [True, False]}
lab = {True: "standardizzati", False: "non standardizzati"}

say("\n=== 2. Varianza spiegata e numero di fattori ===")
for lv in ctrl:
    for std in [True, False]:
        p = P[(lv, std)]
        sh = p["ev"] / p["ev"].sum()
        k1, k2 = bai_ng(p)
        say(f"{lv:<10} {lab[std]:<19} quota dei primi 1/2/3/5 fattori: "
            f"{sh[0]:.1%} / {sh[:2].sum():.1%} / {sh[:3].sum():.1%} / {sh[:5].sum():.1%}   "
            f"k Bai-Ng ICp2 = {k1}, k Ahn-Horenstein = {k2}")

# --- 3. Concentrazione dei caricamenti --------------------------------------
say("\n=== 3. Chi fa i fattori: numero effettivo di serie e divisioni principali ===")
say("Peso di una serie in un fattore = caricamento^2 / somma dei caricamenti^2 (somma 1).")
say("Numero effettivo di serie = 1 / somma dei pesi^2 (N se tutte pesano uguale).")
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
            conc.append(dict(livello=lv, std=lab[std], fattore=j + 1, neff=neff,
                             **{d: dv.get(d, 0) for d in DIV_NAMES}))
            say(f"{lv:<10} {lab[std]:<19} f{j+1}: N effettivo {neff:6.0f} su {len(cols)}; "
                f"divisioni {dv.index[0]} {dv.iloc[0]:.0%}, {dv.index[1]} {dv.iloc[1]:.0%}, "
                f"{dv.index[2]} {dv.iloc[2]:.0%}; prime serie: " + ", ".join(top.index[:3]))
conc = pd.DataFrame(conc)
conc.to_csv(OUT + "standardizzazione_concentrazione.csv", index=False)

# --- 4. Somiglianza degli spazi dei fattori ----------------------------------
say("\n=== 4. Correlazioni canoniche tra fattori standardizzati e non (1 = stesso spazio) ===")
for lv in ctrl:
    for k in [2, 3, 5]:
        A = P[(lv, True)]["U"][:, :k]
        B = P[(lv, False)]["U"][:, :k]
        cc = np.linalg.svd(A.T @ B, compute_uv=False)
        say(f"{lv:<10} k = {k}: " + ", ".join(f"{c:.2f}" for c in cc))

# --- 5. R2 delle serie croate nel pre ------------------------------------------
say("\n=== 5. R2 delle serie croate (pre) sui primi k fattori ===")
for lv, ks in [("gruppi", [3, 5, 14]), ("divisioni", [2, 3, 5])]:
    for s in ["TOTAL", "CP111"]:
        y = hr_destag(s)[pre]
        row = []
        for std in [True, False]:
            for k in ks:
                X = np.column_stack([np.ones(T0), P[(lv, std)]["F"][pre, :k]])
                e = y - X @ np.linalg.lstsq(X, y, rcond=None)[0]
                row.append(f"{lab[std][:3]} k={k}: {1 - e.var() / y.var():.2f}")
        say(f"{lv:<10} {s:<6} " + "  ".join(row))

# =========================== FIGURE =========================================
# Figura 1: indici e variazioni di 4 voci tedesche, prima e dopo la standardizzazione
esempi = [("DE_CP045", "Elettricità, gas e combustibili"), ("DE_CP072", "Carburanti e uso veicoli"),
          ("DE_CP041", "Affitti"), ("DE_CP111", "Ristoranti e bar")]
esempi = [(i, n) for i, n in esempi if i in W.columns]
cols4 = [C_STD, C_RAW, C_3, "#6250d6"]
fig, ax = plt.subplots(3, 1, figsize=(10, 10), sharex=True)
for (i, n), c in zip(esempi, cols4):
    lvl = W[i] / W[i].iloc[0] * 100
    ax[0].plot(lvl.index, lvl.values, color=c, label=n)
    x = ctrl["gruppi"][i]
    ax[1].plot(date, x.values, color=c, lw=0.9)
    ax[2].plot(date, ((x - x.mean()) / x.std()).values, color=c, lw=0.9)
ax[0].set_title("Indici HICP (dicembre 2004 = 100): stessa unità, andamenti diversi", loc="left")
ax[1].set_title("Variazioni mensili destagionalizzate, in punti percentuali (non standardizzate)", loc="left")
ax[2].set_title("Stesse variazioni standardizzate (media 0, deviazione standard 1)", loc="left")
ax[0].legend(frameon=False, ncol=2)
ax[1].set_ylabel("p.p. al mese")
ax[2].set_ylabel("deviazioni standard")
fig.suptitle("Germania, 4 gruppi ECOICOP di controllo", x=0.01, ha="left", fontsize=12, color=INK)
fig.savefig(FIG + "standardizzazione_1_esempi.png")
plt.close(fig)

# Figura 2: distribuzione delle deviazioni standard
fig, ax = plt.subplots(1, 2, figsize=(11, 4), sharey=False)
for a, lv in zip(ax, ["gruppi", "divisioni"]):
    sd = ctrl[lv].std()
    bins = np.logspace(np.log10(sd.min() * 0.9), np.log10(sd.max() * 1.1), 40)
    a.hist(sd, bins=bins, color=C_STD, edgecolor="white", linewidth=0.8)
    a.set_xscale("log")
    ticks = [0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10]
    a.set_xticks(ticks)
    a.set_xticklabels([f"{t:g}".replace(".", ",") for t in ticks])
    a.minorticks_off()
    a.set_xlabel("deviazione standard mensile (p.p., scala log)")
    a.set_ylabel("numero di serie")
    top = a.get_ylim()[1]
    for (q, t), hgt in zip([(0.1, "p10"), (0.5, "mediana"), (0.9, "p90")], [0.97, 0.89, 0.97]):
        v = sd.quantile(q)
        a.axvline(v, color=MUTED, lw=1, ls="--")
        a.text(v * 1.04, top * hgt, f"{t} {v:.2f}".replace(".", ","), color=INK, fontsize=8,
               va="top", bbox=dict(facecolor="white", edgecolor="none", pad=1))
    a.set_title(f"Controlli: {lv} (N = {len(sd)}), max/min = {sd.max()/sd.min():.0f}", loc="left")
fig.savefig(FIG + "standardizzazione_2_dev_standard.png")
plt.close(fig)

# Figura 3: deviazione standard mediana per divisione
fig, ax = plt.subplots(figsize=(8, 5))
sd = ctrl["gruppi"].std()
md = sd.groupby([c.split("_")[1][:4] for c in sd.index]).median().sort_values()
ax.barh([DIV_NAMES[d] for d in md.index], md.values, color=C_STD, height=0.6)
for yv, v in enumerate(md.values):
    ax.text(v, yv, f" {v:.2f}", va="center", color=INK, fontsize=8)
ax.set_xlabel("deviazione standard mediana dei gruppi (p.p. al mese)")
ax.set_title("Quanto è volatile ogni divisione (gruppi dei 25 paesi)", loc="left")
ax.grid(axis="y", visible=False)
fig.savefig(FIG + "standardizzazione_3_volatilita_divisioni.png")
plt.close(fig)

# Figura 4: varianza spiegata (scree), standardizzati contro no
fig, ax = plt.subplots(1, 2, figsize=(11, 4))
for a, lv in zip(ax, ["gruppi", "divisioni"]):
    for std, c in [(True, C_STD), (False, C_RAW)]:
        ev = P[(lv, std)]["ev"]
        a.plot(range(1, 16), ev[:15] / ev.sum() * 100, color=c, marker="o", ms=4, label=lab[std])
    a.set_xlabel("componente principale")
    a.set_ylabel("% della varianza del pannello")
    a.set_title(f"Controlli: {lv}", loc="left")
    a.legend(frameon=False)
fig.savefig(FIG + "standardizzazione_4_varianza_spiegata.png")
plt.close(fig)

# Figura 5: da quali divisioni vengono i primi 3 fattori
for lv in ["gruppi", "divisioni"]:
    fig, ax = plt.subplots(1, 3, figsize=(13, 5), sharey=True)
    divs = list(DIV_NAMES)
    for j in range(3):
        a = ax[j]
        ypos = np.arange(len(divs))
        for off, std, c in [(-0.2, True, C_STD), (0.2, False, C_RAW)]:
            r = conc[(conc.livello == lv) & (conc["std"] == lab[std]) & (conc.fattore == j + 1)].iloc[0]
            a.barh(ypos + off, [r[d] * 100 for d in divs], height=0.38, color=c,
                   label=f"{lab[std]} (N eff. {r.neff:.0f})")
        a.set_yticks(ypos)
        a.set_yticklabels([DIV_NAMES[d] for d in divs])
        a.invert_yaxis()
        a.set_xlabel("% del fattore")
        a.set_title(f"Fattore {j+1}", loc="left")
        a.legend(frameon=False, fontsize=8, loc="lower right")
        a.grid(axis="y", visible=False)
    fig.suptitle(f"Peso di ogni divisione nei primi 3 fattori (controlli: {lv})",
                 x=0.01, ha="left", fontsize=12, color=INK)
    fig.savefig(FIG + f"standardizzazione_5_composizione_fattori_{lv}.png")
    plt.close(fig)

# Figura 6: primo fattore nel tempo
fig, ax = plt.subplots(2, 1, figsize=(10, 6), sharex=True)
for a, lv in zip(ax, ["gruppi", "divisioni"]):
    for std, c in [(True, C_STD), (False, C_RAW)]:
        f = P[(lv, std)]["F"][:, 0]
        ref = P[(lv, True)]["F"][:, 0]
        f = f * np.sign(np.corrcoef(f, ref)[0, 1])
        a.plot(date, f, color=c, lw=1, label=lab[std])
    a.axvline(pd.Timestamp("2023-01-01"), color=MUTED, ls="--", lw=1)
    a.set_title(f"Primo fattore, controlli: {lv}", loc="left")
    a.legend(frameon=False, ncol=2)
fig.savefig(FIG + "standardizzazione_6_primo_fattore.png")
plt.close(fig)

with open(OUT + "standardizzazione.txt", "w") as fh:
    fh.write("\n".join(out) + "\n")
print("Figure salvate in", FIG)
