# =========================================================================
# 05_persistenza.py
# Fase 3 - Gradino o rampa: confronto dei quattro metodi (Python)
#
# Ogni passo e' una funzione con, sopra, la descrizione; in fondo i passi
# vengono eseguiti in ordine. Dalla cartella principale:  python3 05_persistenza.py
# =========================================================================

import matplotlib
matplotlib.use("Agg")
import os
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.dates as mdates

# Fase 3, step 3.6: gradino o rampa? (memorandum v2.16, Sez. 9 "Persistenza: gradino o rampa?")
#
# Confronto visivo e tabella, SOLO con numeri gia' prodotti dagli step 3.1-3.4
# (nessuna stima nuova, nessun test nuovo). TOTAL, versione standardizzata.
#
# Figura (output/fase3_stime/figure/persistenza_TOTAL.png), due pannelli:
#   A. inflazione mensile croata osservata (hr_destag_2blocchi) e controfattuali dei
#      quattro metodi, gennaio 2023 - dicembre 2025 (punti percentuali al mese):
#      FarmTreat (k = 14), Bai e Ng (ristima), Bai e Wang (controfattuale pre),
#      benchmark OLS;
#   B. effetto cumulato sul livello dei prezzi (somma degli effetti mensili da gennaio
#      2023): FarmTreat con la banda al 95% dei 181 blocchi (18_farmtreat.R, sezione 8
#      di scelte_cv.md); Bai e Ng (theta), Bai e Wang (tau*, effetto sistematico) e
#      OLS solo come linee descrittive, senza bande: per il cumulato non si usano
#      (effetto minimo rilevabile 11-12 punti, scelte_cv.md sezione 1).
#   Lettura: gradino = salto a gennaio e poi cumulato piatto; rampa = cumulato che
#   continua a salire.
#
# Tabella (output/fase3_stime/persistenza_sintesi.csv): i tre strumenti della
# lettura congiunta del memorandum, copiati dagli output esistenti:
#   FarmTreat: impatto, cumulato a dic 2023 e dic 2025, effetto medio (cumulato / 36);
#   Bai e Wang: a(1) - a(0) ed effetto medio sui 36 mesi;
#   Bai e Ng (ristima): effetto medio sui 36 mesi.
#
# Controllo: il cumulato di FarmTreat ricalcolato come somma degli effetti mensili
# coincide con quello di farmtreat_mensile.csv (se no, lo script si ferma).
#
# Input:  output/fase3_stime/{farmtreat_mensile,farmtreat_sintesi,bai_ng_mensile,
#         bai_ng_sintesi,bai_wang_mensile,bai_wang_sintesi,benchmark_ols_mensile}.csv
# Uso, dalla cartella principale del progetto:  python3 python/fase3_stime/20_persistenza.py
# Pacchetti: numpy, pandas, matplotlib.
#
def persistenza():
    matplotlib.use("Agg")

    OUT = "output/fase3_stime"
    FIG = os.path.join(OUT, "figure")
    os.makedirs(FIG, exist_ok=True)


    def leggi(nome):
        return pd.read_csv(os.path.join(OUT, nome))


    # --- Dati (TOTAL, std) -------------------------------------------------------------
    ft = leggi("farmtreat_mensile.csv").query("serie == 'TOTAL' and versione == 'std'").sort_values("h")
    bn = leggi("bai_ng_mensile.csv").query("serie == 'TOTAL' and versione == 'std' and metodo == 'ristima'").sort_values("mese")
    bw = leggi("bai_wang_mensile.csv").query("serie == 'TOTAL' and versione == 'std'").sort_values("mese")
    ols = leggi("benchmark_ols_mensile.csv").query("serie == 'TOTAL'").sort_values("mese")
    ft_s = leggi("farmtreat_sintesi.csv").query("serie == 'TOTAL' and versione == 'std'").set_index("quantita")
    bw_s = leggi("bai_wang_sintesi.csv").query("serie == 'TOTAL' and versione == 'std'").set_index("quantita")
    bn_s = leggi("bai_ng_sintesi.csv").query("serie == 'TOTAL' and versione == 'std' and metodo == 'ristima'").set_index("quantita")

    mesi = ft["mese"].tolist()
    for nome, d in [("Bai e Ng", bn), ("Bai e Wang", bw), ("OLS", ols)]:
        if d["mese"].tolist() != mesi or len(mesi) != 36:
            raise SystemExit(f"Mesi del post diversi tra FarmTreat e {nome}: nessuna figura.")
    if np.max(np.abs(ft["osservato"].values - bn["osservato"].values)) > 1e-6:
        raise SystemExit("Inflazione osservata diversa tra FarmTreat e Bai e Ng.")

    diff = np.max(np.abs(np.cumsum(ft["effetto"].values) - ft["cumulato"].values))
    print(f"Controllo: max |somma degli effetti - cumulato| di FarmTreat = {diff:.1e}")
    if diff > 1e-4:
        raise SystemExit("Cumulato di FarmTreat incoerente: nessuna figura.")

    date = pd.to_datetime(ft["mese"]).values
    controfattuali = {
        "FarmTreat": ft["controfattuale"].values,
        "Bai and Ng": bn["controfattuale"].values,
        "Bai and Wang": bw["controfattuale_pre"].values,
        "Benchmark OLS": ols["previsione_ols"].values,
    }
    effetti = {
        "FarmTreat": ft["effetto"].values,
        "Bai and Ng": bn["theta"].values,
        "Bai and Wang": bw["tau_star"].values,
        "Benchmark OLS": ols["effetto"].values,
    }

    # --- Figura ----------------------------------------------------------------------------
    # Palette categoriale validata (ordine fisso); stile di linea diverso per ogni metodo.
    COL = {"FarmTreat": "#2a78d6", "Bai and Ng": "#eb6834", "Bai and Wang": "#1baf7a", "Benchmark OLS": "#eda100"}
    LS = {"FarmTreat": "-", "Bai and Ng": "--", "Bai and Wang": "-.", "Benchmark OLS": ":"}
    INK, INK2, GRID, SURF = "#0b0b0b", "#52514e", "#e4e3df", "#fcfcfb"

    fig, assi = plt.subplots(1, 2, figsize=(13, 4.8), dpi=160)
    fig.patch.set_facecolor("white")
    for ax in assi:
        ax.set_facecolor(SURF)
        ax.grid(axis="y", color=GRID, lw=0.8)
        ax.axhline(0, color=INK2, lw=0.8)
        for lato in ["top", "right"]:
            ax.spines[lato].set_visible(False)
        for lato in ["left", "bottom"]:
            ax.spines[lato].set_color(INK2)
        ax.tick_params(colors=INK2)
        ax.xaxis.set_major_locator(mdates.YearLocator())
        ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y"))

    ax = assi[0]
    ax.plot(date, ft["osservato"].values, color=INK, lw=2.2, label="Croatia, observed")
    for nome, v in controfattuali.items():
        ax.plot(date, v, color=COL[nome], lw=1.6, ls=LS[nome], label=nome)
    ax.set_title("A. Monthly inflation: observed and counterfactuals", loc="left", color=INK, fontsize=11)
    ax.set_ylabel("percentage points per month", color=INK2)
    ax.legend(frameon=False, fontsize=8.5, ncol=2, loc="upper right")

    ax = assi[1]
    ax.fill_between(date, ft["cum_banda_inf"].values, ft["cum_banda_sup"].values, color=COL["FarmTreat"],
                    alpha=0.15, lw=0, label="FarmTreat, 95% band (blocks)")
    for nome, v in effetti.items():
        c = np.cumsum(v)
        etichetta = f"{nome}: {c[-1]:.1f} in Dec 2025" + ("" if nome == "FarmTreat" else " (descriptive)")
        ax.plot(date, c, color=COL[nome], lw=2.2 if nome == "FarmTreat" else 1.6, ls=LS[nome], label=etichetta)
    ax.set_title("B. Cumulated effect on the price level", loc="left", color=INK, fontsize=11)
    ax.set_ylabel("percentage points", color=INK2)
    ax.legend(frameon=False, fontsize=8.5, loc="upper left")

    fig.tight_layout()
    fig.savefig(os.path.join(FIG, "persistenza_TOTAL.png"))
    plt.close(fig)

    # --- Tabella: solo numeri gia' prodotti ----------------------------------------------------
    def riga(strumento, quantita, unita, stima, inf, sup, p, fonte):
        return dict(strumento=strumento, quantita=quantita, unita=unita, stima=stima,
                    banda_inf=inf, banda_sup=sup, p_value=p, fonte=fonte)

    righe = [
        riga("FarmTreat", "impatto_gen2023", "punti sul livello", ft_s.loc["impatto_gen2023", "stima"],
             np.nan, np.nan, ft_s.loc["impatto_gen2023", "p_value"], "18_farmtreat.R (p empirico sulla CV)"),
    ]
    for q in ["cumulato_dic2023", "cumulato_dic2025"]:
        righe.append(riga("FarmTreat", q, "punti sul livello", ft_s.loc[q, "stima"], ft_s.loc[q, "banda_inf"],
                          ft_s.loc[q, "banda_sup"], ft_s.loc[q, "p_value"], "18_farmtreat.R (blocchi)"))
    q = "effetto_medio_36_mesi"
    righe.append(riga("FarmTreat", q, "punti al mese", ft_s.loc[q, "stima"], ft_s.loc[q, "banda_inf"],
                      ft_s.loc[q, "banda_sup"], ft_s.loc[q, "p_value"], "18_farmtreat.R (cumulato / 36, blocchi)"))
    for q, u in [("diff_costante_a1_meno_a0", "punti al mese"), ("effetto_medio_36_mesi", "punti al mese")]:
        righe.append(riga("Bai e Wang", q, u, bw_s.loc[q, "stima"], bw_s.loc[q, "ic_inf"], bw_s.loc[q, "ic_sup"],
                          bw_s.loc[q, "p_value"], "14_bai_wang.R (HAC)"))
    righe.append(riga("Bai e Ng (ristima)", q, "punti al mese", bn_s.loc[q, "stima"], bn_s.loc[q, "ic_inf"],
                      bn_s.loc[q, "ic_sup"], bn_s.loc[q, "p_value"], "15_bai_ng.R (sezione 7.2 di scelte_cv.md)"))

    tab = pd.DataFrame(righe)
    num = ["stima", "banda_inf", "banda_sup", "p_value"]
    tab[num] = tab[num].astype(float).round(6)
    tab.to_csv(os.path.join(OUT, "persistenza_sintesi.csv"), index=False)
    print(tab.to_string(index=False))
    print(f"Scritti {OUT}/persistenza_sintesi.csv e {FIG}/persistenza_TOTAL.png")


if __name__ == "__main__":
    persistenza()
