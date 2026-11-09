# =========================================================================
# 02_scelte_trasformazioni.py
# Fase 1 - Verifiche sulle trasformazioni (Python)
#
# Ogni passo e' una funzione con, sopra, la descrizione; in fondo i passi
# vengono eseguiti in ordine. Dalla cartella principale:  python3 02_scelte_trasformazioni.py
# =========================================================================

import matplotlib
matplotlib.use("Agg")
import os
import numpy as np
import pandas as pd
import pyreadr
import matplotlib.pyplot as plt
import sys

# Standardizzazione dei controlli prima della PCA: serve? (memorandum, Sezione 5.5)
#
# Tutte le serie sono nella stessa unita' (punti percentuali al mese), ma non hanno
# la stessa variabilita'. Qui si confronta la PCA sui controlli
#   (a) standardizzati: media 0 e varianza 1 (scelta del memorandum);
#   (b) non standardizzati: solo media 0 (PCA sulla matrice di covarianza).
#
# Controlli:
#   1. dispersione delle deviazioni standard (quali serie sono le piu' volatili);
#   2. varianza spiegata e numero di fattori (Bai e Ng ICp2, Ahn e Horenstein);
#   3. concentrazione dei caricamenti: quante serie e quali divisioni "fanno" ogni
#      fattore (numero effettivo di serie = 1 / somma dei pesi al quadrato);
#   4. quanto si somigliano i due spazi dei fattori (correlazioni canoniche);
#   5. R2 delle serie croate (TOTAL, CP111) sui fattori nel pre.
# La cross-validation (il criterio decisivo) e' in R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R.
#
# Figure in output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_*.png; tabelle in
# output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/standardizzazione.txt.
# Uso, dalla cartella principale del progetto:  python3 python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py
# Pacchetti: numpy, pandas, pyreadr, matplotlib.
#
def verifiche_standardizzazione():
    matplotlib.use("Agg")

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

# Verifiche sulle trasformazioni (memorandum v2.10, Sezione 5.5) - Sara e Memi.
#
# Parte A. Stagionalita': test di Canova-Hansen (1995) sulle variazioni mensili
#          del log-prezzo di TOTAL e CP111 (solo pre croato) e dei controlli.
#          H0: stagionalita' deterministica stabile (dummy mensili fisse).
#          H1: stagionalita' che cambia / radice unitaria stagionale.
#          Diagnostica complementare: autocorrelazione al ritardo 12 di Delta_12.
# Parte B. Dummy (impulsi e gradini) per le serie croate:
#          1. ricerca di valori anomali nei residui della regressione pre
#             (t dell'impulso mese per mese, soglia di Bonferroni);
#          2. impulso alle date documentate (IVA, tetti ai prezzi);
#          3. scomposizione per divisione dei mesi anomali di TOTAL;
#          4. break nella costante (sup-F di Andrews) per TOTAL e CP111;
#          5. quanto cambiano costante, caricamenti e controfattuale con le dummy;
#          6. cross-validation di CP111: gradino 2013 contro IVA 2017 su piu' mesi.
#
# Usa solo il pre croato (2005-2022). I controlli si usano su tutto il campione,
# come nel memorandum (non sono trattati). Nessun dato croato del post entra
# nei calcoli.
#
# Uso (dalla cartella principale del progetto, come gli script R):
#       python3 python/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.py
# Output: output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/ ; sintesi in docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md
# Pacchetti: numpy, pandas, pyreadr.
#
def verifiche_stagionalita_dummy():
    RAW = "data/raw/"
    OUT = "output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/"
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
    # Dati
    # ---------------------------------------------------------------------------
    h = pyreadr.read_r(f_hicp)[None]
    h["time"] = pd.to_datetime(h["time"] + "-01")
    h = h[(h.time >= "2004-12-01") & (h.time <= "2025-12-01")]
    h = h[h.geo.isin(DONOR + ["HR"])]
    lev = np.where(h.coicop18 == "TOTAL", "totale",
          np.where(h.coicop18.str.fullmatch(r"CP\d{2}"), "divisione",
          np.where(h.coicop18.str.fullmatch(r"CP\d{3}"), "gruppo", "")))
    h = h[lev != ""].assign(livello=lev[lev != ""])
    h["id"] = h.geo + "_" + h.coicop18
    W = h.pivot(index="time", columns="id", values="values").sort_index()
    assert len(W) == 253
    infl_all = 100 * np.log(W).diff().iloc[1:]
    date = infl_all.index
    TT = len(date)
    T0 = int((date <= "2022-12-01").sum())
    mese = date.month.values
    anno = date.year.values
    assert TT == 252 and T0 == 216

    meta = h.drop_duplicates("id").set_index("id")
    complete = infl_all.columns[infl_all.notna().all() & (W > 0).all()]


    def controls(level):
        ids = [c for c in complete if meta.loc[c, "geo"] in DONOR and meta.loc[c, "livello"] == level]
        return infl_all[ids]


    ctrl = {"gruppi": controls("gruppo"), "divisioni": controls("divisione")}
    say(f"Controlli completi: gruppi = {ctrl['gruppi'].shape[1]}, divisioni = {ctrl['divisioni'].shape[1]}")


    def destag(X, use):
        X = X.copy()
        for m in range(1, 13):
            sel = mese == m
            X[sel] = X[sel] - X[use & sel].mean(axis=0)
        return X


    def factors(X, k):
        Z = destag(X.values, np.ones(TT, bool))
        Z = (Z - Z.mean(0)) / Z.std(0, ddof=1)
        U, s, Vt = np.linalg.svd(Z, full_matrices=False)
        F = U[:, :k] * np.sqrt(TT)          # normalizzazione F'F/T = I
        return F


    FAC = {"gruppi (k=3)": factors(ctrl["gruppi"], 3), "divisioni (k=2)": factors(ctrl["divisioni"], 2)}

    y_raw = {s: infl_all["HR_" + s].values for s in ["TOTAL", "CP111"]}
    pre = np.arange(TT) < T0
    t_iva = int(np.where(date == "2017-01-01")[0][0])


    def hr_destag(s, two_sets=None, drop_iva=None, excl_dates=(), solo_forma=False):
        """Destagionalizzazione del memorandum: medie del solo pre.
        TOTAL: due set (2005-12 e 2013-22); CP111: un set, senza gen. 2017.
        excl_dates: altri mesi da escludere dalle medie (impulsi)."""
        two_sets = (s == "TOTAL") if two_sets is None else two_sets
        drop_iva = (s == "CP111") if drop_iva is None else drop_iva
        y = y_raw[s]
        excl = np.isin(date, pd.to_datetime(list(excl_dates)))
        if drop_iva:
            excl[t_iva] = True
        regimi = [anno < 2013, anno >= 2013] if two_sets else [np.ones(TT, bool)]
        out_y = y.copy()
        for reg in regimi:
            mu = np.array([y[reg & (mese == m) & pre & ~excl].mean() for m in range(1, 13)])
            if solo_forma:   # il break cambia solo la forma, il livello e' quello di tutto il pre
                mu = mu - mu.mean() + y[pre & ~excl].mean()
            for m in range(1, 13):
                ss = reg & (mese == m)
                out_y[ss] = y[ss] - mu[m - 1]
        return out_y


    # ---------------------------------------------------------------------------
    # Parte A. Canova-Hansen
    # ---------------------------------------------------------------------------
    # Valori critici di Nyblom-Hansen (Canova e Hansen 1995, Tabella 1) per gradi di liberta' 1..12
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
        """Statistica L di Canova-Hansen. y: serie stazionaria (variazioni mensili).
        X: regressori aggiuntivi (fattori, dummy); lag1: include y_{t-1} come in CH (1995).
        freq: None = test congiunto su tutte le 11 componenti; altrimenti '1pi/6',...,'pi'."""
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
        row = f"  {label:<46} L = {L:5.2f}{stars(L, df):<3} (gl {df}, v.c. 5% {CV[0.05][df-1]})"
        worst = []
        for fq in FREQS:
            Lf, dff = canova_hansen(y, X, lag1=lag1, m=m, freq=fq)
            if Lf > CV[0.05][dff - 1]:
                worst.append(f"{fq}: {Lf:.2f}{stars(Lf, dff)}")
        row += "  | frequenze rifiutate al 5%: " + (", ".join(worst) if worst else "nessuna")
        say(row)
        return L, df


    say("\n" + "=" * 100)
    say("PARTE A. TEST DI CANOVA-HANSEN (H0: stagionalita' deterministica stabile)")
    say("=" * 100)
    say("Variabile: variazione mensile del log-prezzo (non destagionalizzata: le dummy stagionali sono")
    say("nella regressione del test). Regressori: costante, y(t-1), 11 termini trigonometrici; dove")
    say("indicato anche i fattori dei controlli. Errori di Newey-West, banda m = T^(1/3) (e m = 12).")
    say("* 10%, ** 5%, *** 1%. Valori critici di Nyblom-Hansen (Canova e Hansen, 1995, Tab. 1).")

    Fg = FAC["gruppi (k=3)"]
    step13 = (anno >= 2013).astype(float)
    imp17 = (np.arange(TT) == t_iva).astype(float)

    for s in ["TOTAL", "CP111"]:
        y = y_raw[s]
        say(f"\n--- HR {s} ---")
        for lab, sel, extra in [
            ("pre intero 2005-2022", pre, None),
            ("2005-2012", pre & (anno < 2013), None),
            ("2013-2022", pre & (anno >= 2013), None),
        ]:
            for m in [None, 12]:
                X = None if extra is None else extra[sel]
                ch_row(f"{lab}, m={'T^1/3' if m is None else m}", y[sel], X, m=m)
            ch_row(f"{lab}, + 3 fattori (gruppi)", y[sel], Fg[sel])
        if s == "CP111":
            sel = pre
            X = np.column_stack([Fg[sel], step13[sel], imp17[sel]])
            ch_row("pre intero, + fattori + gradino 2013 + impulso 2017", y[sel], X)
            ch_row("pre intero, + gradino 2013 + impulso 2017", y[sel], X[:, 3:])
            ch_row("pre intero, + impulso 2017 (senza fattori)", y[pre], imp17[pre][:, None])
        if s == "TOTAL":
            D13 = np.column_stack([((mese == m) & (anno >= 2013)).astype(float) for m in range(1, 13)])
            ch_row("pre intero, + dummy mensili x dal 2013 (break)", y[pre], D13[pre])
            ch_row("pre intero, + break + 3 fattori", y[pre], np.column_stack([D13[pre], Fg[pre]]))
            sel = pre & (anno >= 2013) & (anno <= 2021)
            ch_row("2013-2021 (senza il 2022)", y[sel])
            sel = pre & (anno >= 2013)
            imp22 = (date == "2022-04-01").astype(float)
            ch_row("2013-2022 + impulso apr. 2022", y[sel], imp22[sel][:, None])
            sel = pre & (anno >= 2013) & (anno <= 2018)
            ch_row("2013-2018 (prima del luglio 'turistico')", y[sel])

    # Delta_12: se la stagionalita' e' deterministica, Delta_12 sovra-differenzia e
    # l'autocorrelazione al ritardo 12 di Delta_12 y tende a -0,5.
    say("\nDiagnostica complementare: autocorrelazione al ritardo 12 di Delta_12 y (pre).")
    say("Con stagionalita' deterministica ci si aspetta circa -0,5 (sovra-differenziazione);")
    say("con radice unitaria stagionale circa 0.")


    def acf(x, l):
        x = x[~np.isnan(x)] - np.nanmean(x)
        return float(np.sum(x[l:] * x[:-l]) / np.sum(x * x))


    for s in ["TOTAL", "CP111"]:
        y = y_raw[s][pre]
        d12 = y[12:] - y[:-12]
        yd = hr_destag(s)[pre]
        say(f"  {s:<6} ACF12(Delta_12 y) = {acf(d12, 12):+.2f}   ACF12(y destag. memorandum) = {acf(yd, 12):+.2f}"
            f"   (banda +/-{2/np.sqrt(len(yd)):.2f})")

    # Controlli: tutto il campione 2005-2025, solo il test congiunto
    say("\nControlli (tutto il campione 2005-2025, test congiunto, m = T^(1/3)):")
    for lv in ["divisioni", "gruppi"]:
        X = ctrl[lv]
        res = []
        for c in X.columns:
            L, df = canova_hansen(X[c].values)
            res.append((c, L))
        r = pd.DataFrame(res, columns=["id", "L"]).set_index("id")
        r["paese"] = [i.split("_")[0] for i in r.index]
        r["voce"] = [i.split("_")[1] for i in r.index]
        rej5 = r.L > CV[0.05][10]
        say(f"  {lv:<10} serie {len(r):4d}: rifiutano H0 al 5% {rej5.mean():5.1%}, all'1% "
            f"{(r.L > CV[0.01][10]).mean():5.1%}")
        if lv == "divisioni":
            tab = r.assign(rej=rej5).groupby("voce").rej.mean().sort_values(ascending=False)
            say("    quota di paesi che rifiutano, per divisione: " +
                ", ".join(f"{k} {v:.0%}" for k, v in tab.items()))
        r.to_csv(OUT + f"ch_controlli_{lv}.csv")

    # Stesso test sui controlli col break 2013 (dummy mensili x dal 2013 fra i regressori)
    say("  Per confronto, controlli divisioni con dummy mensili interagite con 'dal 2013' fra i regressori:")
    D13 = np.column_stack([((mese == m) & (anno >= 2013)).astype(float) for m in range(1, 13)])
    rej = []
    for c in ctrl["divisioni"].columns:
        L, _ = canova_hansen(ctrl["divisioni"][c].values, D13)
        rej.append(L > CV[0.05][10])
    say(f"    rifiutano al 5%: {np.mean(rej):.1%}")

    # Stagionalita' residua nei fattori: i controlli hanno un solo set di medie,
    # quindi la stagionalita' che cambia finisce nei fattori. R2 di ogni fattore su
    # 12 dummy mensili e sulle 12 dummy x 'dal 2013' (F test delle 11 restrizioni di forma).
    say("\nStagionalita' residua nei fattori (tutto il campione): F delle dummy mensili x 'dal 2013'")
    for fac_lab, Fm in FAC.items():
        for j in range(Fm.shape[1]):
            f = Fm[:, j]
            M = np.column_stack([(mese == m).astype(float) for m in range(1, 13)])
            X0 = np.column_stack([M, (anno >= 2013).astype(float)])
            X1 = np.column_stack([X0, M[:, :11] * (anno >= 2013)[:, None]])
            e0 = f - X0 @ np.linalg.lstsq(X0, f, rcond=None)[0]
            e1 = f - X1 @ np.linalg.lstsq(X1, f, rcond=None)[0]
            Fst = ((e0 @ e0 - e1 @ e1) / 11) / (e1 @ e1 / (TT - X1.shape[1]))
            say(f"  {fac_lab:<16} fattore {j+1}: F(11, {TT - X1.shape[1]}) = {Fst:5.2f}   (v.c. 5% circa 1,84)")

    # ---------------------------------------------------------------------------
    # Parte B. Dummy
    # ---------------------------------------------------------------------------
    say("\n" + "=" * 100)
    say("PARTE B. DUMMY (IMPULSI E GRADINI) PER LE SERIE CROATE")
    say("=" * 100)

    T_pre = T0
    bonf = 3.71   # z_(1 - 0,025/216): soglia di Bonferroni per 216 mesi, 5% bilaterale


    def ols(y, X):
        b, *_ = np.linalg.lstsq(X, y, rcond=None)
        e = y - X @ b
        n, k = X.shape
        s2 = e @ e / (n - k)
        XtXi = np.linalg.pinv(X.T @ X)
        se = np.sqrt(np.diag(XtXi) * s2)
        return b, se, e, s2, XtXi


    def studentized(y, X):
        """t dell'impulso in ogni mese = residuo studentizzato esterno."""
        b, se, e, s2, XtXi = ols(y, X)
        n, k = X.shape
        hh = np.einsum("ij,jk,ik->i", X, XtXi, X)
        s2_i = ((n - k) * s2 - e ** 2 / (1 - hh)) / (n - k - 1)
        return e / np.sqrt(s2_i * (1 - hh))


    EVENTI = {
        "2009-08-01": "IVA ordinaria 22 -> 23%",
        "2012-03-01": "IVA ordinaria 23 -> 25%",
        "2013-01-01": "IVA ristorazione 25 -> 10%",
        "2014-01-01": "IVA ridotta 10 -> 13% (ristorazione)",
        "2017-01-01": "IVA ristorazione 13 -> 25%",
        "2020-01-01": "IVA ristorazione cibo 13%",
        "2022-04-01": "pacchetto energia apr. 2022 (prezzi regolati + IVA)",
        "2022-10-01": "tetti ai prezzi energia (ott. 2022)",
    }

    for fac_lab, F in FAC.items():
        say(f"\n##### Fattori dai controlli: {fac_lab} #####")
        for s in ["TOTAL", "CP111"]:
            y = hr_destag(s, drop_iva=False)[pre]      # qui gennaio 2017 resta nelle medie: lo valutiamo
            base = [np.ones(T_pre), F[pre]]
            if s == "CP111":
                base.append(step13[pre][:, None])
            X = np.column_stack(base)
            tst = studentized(y, X)
            say(f"\n  HR {s}: regressione pre su costante + fattori" + (" + gradino 2013" if s == "CP111" else "")
                + f". Mesi con |t impulso| > 3 (soglia Bonferroni 5% = {bonf}):")
            idx = np.argsort(-np.abs(tst))
            for i in idx:
                if abs(tst[i]) <= 3:
                    break
                ev = EVENTI.get(str(date[i].date()), "")
                say(f"    {date[i]:%Y-%m}  t = {tst[i]:+6.2f}{'  (oltre Bonferroni)' if abs(tst[i]) > bonf else ''}"
                    f"  y destag. = {y[i]:+.2f}  {ev}")
            say("    Date documentate:")
            for d, ev in EVENTI.items():
                i = int(np.where(date == d)[0][0])
                say(f"      {d[:7]}  t = {tst[i]:+6.2f}   ({ev})")

    # --- B.3 Scomposizione per divisione dei mesi anomali di TOTAL --------------------------
    say("\n--- Scomposizione dei mesi anomali di TOTAL per divisione croata ---")
    iw = pyreadr.read_r(f_iw)[None]
    iw = iw[(iw.geo == "HR")]
    divs = sorted(c for c in infl_all.columns if c.startswith("HR_CP") and len(c) == 7)


    def destag_pre(x):
        o = x.copy()
        for m in range(1, 13):
            o[mese == m] = x[mese == m] - np.nanmean(x[(mese == m) & pre])
        return o


    F = FAC["gruppi (k=3)"]
    yT = hr_destag("TOTAL")[pre]
    tT = studentized(yT, np.column_stack([np.ones(T_pre), F[pre]]))
    flag = [i for i in np.argsort(-np.abs(tT)) if abs(tT[i]) > 3]
    for i in flag:
        yr = date[i].year
        contr = {}
        for d in divs:
            wv = iw[(iw.coicop18 == d.split("_")[1]) & (iw.time == str(yr))]["values"]
            if len(wv) == 0 or np.isnan(infl_all[d].values[i]):
                continue
            contr[d.split("_")[1]] = float(wv.iloc[0]) / 1000 * destag_pre(infl_all[d].values)[i]
        top = sorted(contr.items(), key=lambda kv: -abs(kv[1]))[:3]
        say(f"  {date[i]:%Y-%m} (t = {tT[i]:+.2f}, TOTAL destag. {yT[i]:+.2f}): contributi principali "
            + ", ".join(f"{k} {v:+.2f}" for k, v in top))

    # Gennaio 2017 in TOTAL: peso di CP111
    w17 = float(iw[(iw.coicop18 == "CP111") & (iw.time == "2017")]["values"].iloc[0])
    say(f"\n  Gennaio 2017: peso di CP111 nel TOTAL croato = {w17:.1f} per mille; contributo dello shock IVA a TOTAL"
        f" circa {w17/1000*(y_raw['CP111'][t_iva]-0.13):.2f} p.p.; t dell'impulso in TOTAL = {tT[t_iva]:+.2f}")

    # --- B.4 Break nella costante: sup-F di Andrews ----------------------------------------
    say("\n--- Break nella costante (sup-F di Andrews, trimming 15%; v.c. 10% = 7,17, 5% = 8,85, 1% = 12,35) ---")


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


    for s, kw, lab in [("TOTAL", dict(two_sets=False), "TOTAL, un set di medie"),
                       ("TOTAL", dict(two_sets=True), "TOTAL, due set di medie (memorandum)"),
                       ("TOTAL", dict(two_sets=True, solo_forma=True), "TOTAL, due set, solo forma"),
                       ("CP111", dict(), "CP111, un set, senza gen. 2017")]:
        for fac_lab, F in FAC.items():
            y = hr_destag(s, **kw)[pre]
            Xb = [np.ones(T_pre), F[pre]]
            if s == "CP111":
                Xb.append(imp17[pre][:, None])
            Fm, d = supF(y, np.column_stack(Xb))
            say(f"  {lab:<38} {fac_lab:<16} sup-F = {Fm:6.2f} a {d:%Y-%m}")

    # --- B.5 Quanto pesano le dummy su costante, caricamenti e controfattuale ------------
    say("\n--- Effetto delle dummy sulla stima pre e sul controfattuale (fattori: gruppi, k=3) ---")
    say("    Controfattuale cumulato sul log-livello (somma delle variazioni previste + medie stagionali),")
    say("    differenza rispetto alla specificazione del memorandum, a h = 1, 12, 36 mesi dal dic. 2022.")
    F = FAC["gruppi (k=3)"]
    imp22 = (date == "2022-04-01").astype(float)
    imp12 = (date == "2012-05-01").astype(float)


    def counterfactual(s, dummies, **kw):
        y = hr_destag(s, **kw)
        excl_dates = kw.get("excl_dates", ())
        X = np.column_stack([np.ones(TT), F] + [d[:, None] for d in dummies.values()])
        Xpost = X.copy()
        for j, (nm, d) in enumerate(dummies.items()):
            Xpost[:, 1 + F.shape[1] + j] = 1.0 if nm == "gradino" else 0.0
        b, se, *_ = ols(y[pre], X[pre])
        pred = Xpost[~pre] @ b
        # medie stagionali croate del pre (per TOTAL quelle 2013-22) riaggiunte
        yr = y_raw[s]
        excl = np.isin(date, pd.to_datetime(list(excl_dates)))
        if kw.get("drop_iva", s == "CP111"):
            excl[t_iva] = True
        reg = anno >= 2013 if kw.get("two_sets", s == "TOTAL") else np.ones(TT, bool)
        mu = np.array([yr[pre & reg & (mese == m) & ~excl].mean() for m in range(1, 13)])
        if kw.get("solo_forma", False):
            mu = mu - mu.mean() + yr[pre & ~excl].mean()
        lvl = np.cumsum(pred + mu[mese[~pre] - 1])
        return b, se, lvl[[0, 11, 35]]


    specs = {
        "TOTAL": [("memorandum: due set, nessuna dummy", {}, {}),
                  ("due set solo forma (livello di tutto il pre)", {}, dict(solo_forma=True)),
                  ("un set di medie", {}, dict(two_sets=False)),
                  ("due set + impulso gen. 2017", {"imp17": imp17}, {}),
                  ("due set + impulso apr. 2022 (anche fuori dalle medie)", {"imp22": imp22}, dict(excl_dates=["2022-04-01"])),
                  ("due set + impulso apr. 2022 (solo regressione)", {"imp22": imp22}, {}),
                  ("due set + impulsi apr. 2022 e mag. 2012", {"imp22": imp22, "imp12": imp12},
                   dict(excl_dates=["2022-04-01", "2012-05-01"]))],
        "CP111": [("memorandum: gradino + impulso, gen.17 fuori dalle medie", {"gradino": step13, "imp17": imp17}, {}),
                  ("senza impulso, gen.17 nelle medie", {"gradino": step13}, dict(drop_iva=False)),
                  ("impulso ma gen.17 nelle medie", {"gradino": step13, "imp17": imp17}, dict(drop_iva=False)),
                  ("senza gradino", {"imp17": imp17}, {}),
                  ("nessuna dummy", {}, dict(drop_iva=False)),
                  ("memorandum + impulso apr. 2022 (anche fuori dalle medie)", {"gradino": step13, "imp17": imp17, "imp22": imp22},
                   dict(excl_dates=["2022-04-01"])),
                  ("memorandum + impulsi feb. e giu. 2017 (fuori dalle medie)",
                   {"gradino": step13, "imp17": imp17, "imp17b": (date == "2017-02-01").astype(float),
                    "imp17c": (date == "2017-06-01").astype(float)}, dict(excl_dates=["2017-02-01", "2017-06-01"])),
                  ("senza gradino, impulsi gen/feb/giu 2017 (fuori dalle medie)",
                   {"imp17": imp17, "imp17b": (date == "2017-02-01").astype(float),
                    "imp17c": (date == "2017-06-01").astype(float)}, dict(excl_dates=["2017-02-01", "2017-06-01"])),
                  ("senza gradino, tutto il 2017 fuori dalla stima",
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
            if "gradino" in dm:
                extra += f" gradino {b[4]:+.3f} (t {b[4]/se[4]:+.1f})"
            for nm in dm:
                if nm.startswith("imp"):
                    j = 1 + F.shape[1] + list(dm).index(nm)
                    extra += f" {nm} {b[j]:+.2f} (t {b[j]/se[j]:+.1f})"
            say(f"    {lab:<58} cost. {b[0]:+.3f} lambda {np.round(b[1:4], 3)}{extra}")
            say(f"      controfattuale cumulato h=1,12,36: {np.round(lvl, 2)}  diff. vs memorandum: {np.round(lvl - ref, 2)}")

    with open(OUT + "verifiche_stagionalita_dummy.txt", "w") as fh:
        fh.write("\n".join(out) + "\n")

    # --- B.6 Cross-validation per CP111: gradino 2013 contro IVA 2017 su piu' mesi ----------
    # Stesso schema della v2.8: 61 origini (da dic. 2014 a dic. 2019), finestra crescente,
    # errore sul log-livello a h = 1, 12, 36. Medie stagionali e coefficienti croati ricalcolati
    # a ogni origine; fattori dai controlli (gruppi, k = 3) su tutto il campione (non trattati).
    # Una dummy entra solo se la sua data cade nella finestra di stima; nella previsione
    # l'impulso vale 0 e il gradino 1.
    say("\n--- Cross-validation CP111 (PCR, gruppi k=3): gradino 2013 contro IVA 2017 su piu' mesi ---")
    F = FAC["gruppi (k=3)"]
    imp_dates = {"gen17": "2017-01-01", "feb17": "2017-02-01", "giu17": "2017-06-01"}
    imp_dates.update({f"m{m:02d}_17": f"2017-{m:02d}-01" for m in range(1, 13)})
    anno17 = [f"m{m:02d}_17" for m in range(1, 13)]
    cv_specs = {
        "memorandum: gradino 2013 + impulso gen.17": (True, ["gen17"]),
        "gradino 2013 + impulsi gen/feb/giu 17": (True, ["gen17", "feb17", "giu17"]),
        "senza gradino + impulsi gen/feb/giu 17": (False, ["gen17", "feb17", "giu17"]),
        "senza gradino + impulso gen.17": (False, ["gen17"]),
        "nessuna dummy": (False, []),
        "senza gradino, tutto il 2017 fuori dalla stima": (False, anno17),
        "gradino 2013, tutto il 2017 fuori dalla stima": (True, anno17),
    }
    yr = y_raw["CP111"]
    origins = range(120, 181)
    HH = [1, 12, 36]
    fw17 = lambda o: o < t_iva + 12   # finestre di previsione che contengono mesi del 2017


    def cv_errors(step, imps):
        E = []
        for o in origins:
            est = np.arange(TT) < o
            dts = sorted({int(np.where(date == imp_dates[k])[0][0]) for k in imps})
            dts = [i for i in dts if i < o]
            excl = np.zeros(TT, bool)
            excl[dts] = True
            mu = np.array([yr[est & (mese == m) & ~excl].mean() for m in range(1, 13)])
            y = yr - mu[mese - 1]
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
            pred = Xf @ b + mu[mese[o:o + 36] - 1]
            err = np.cumsum(yr[o:o + 36]) - np.cumsum(pred)
            E.append(err[[h - 1 for h in HH]])
        return np.array(E)


    for lab, (st, imps) in cv_specs.items():
        E = cv_errors(st, imps)
        keep = np.array([not fw17(o) for o in origins])
        rm = np.sqrt((E ** 2).mean(0))
        rk = np.sqrt((E[keep] ** 2).mean(0))
        bias = E.mean(0)
        say(f"  {lab:<44} RMSE h=1,12,36: {np.round(rm, 2)}  errore medio: {np.round(bias, 2)}"
            f"  | senza finestre con il 2017 ({keep.sum()} origini): {np.round(rk, 2)}")

    with open(OUT + "verifiche_stagionalita_dummy.txt", "w") as fh:
        fh.write("\n".join(out) + "\n")


if __name__ == "__main__":
    verifiche_standardizzazione()
    verifiche_stagionalita_dummy()
