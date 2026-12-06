# Phase 4, step 4.2: placebo in space

Script: `R/phase4_robustness/22_placebo_space.R`. Rule: `docs/pre_registered_choices.md`, section 10, written and
committed before estimating the placebo. Output: `output/phase4_robustness/placebo_space_{summary,monthly}.csv`,
`figures/placebo_space.png`, `checks_22_placebo_space.txt`.

## What is done

The 14 pool countries in the EU since before 2004 (AT, BE, DE, DK, EL, ES, FI, FR, IE, IT, LU, NL, PT, SE)
take turns as the fictitious treated unit in January 2023, with the same method as the actual estimate: FarmTreat, k = 14,
std version, estimated up to December 2022.
- **Treated series:** the country's `TOTAL`, deseasonalised with one set of 12 means computed on the pre-period.
- **Controls:** the group panel of the actual estimate, without the country's series (41–47 series). Croatia
  never enters the controls (option A).
- **Statistic read:** post RMSE / pre RMSE ratio. The rank of Croatia among the 15 cases is read;
  the minimum p is 1/15 ≈ 0.067, so it can never fall below 0.05.
- **Descriptive:** impact and cumulative at December 2025.

## Checks

| Check | Outcome |
|---|---|
| Croatia redone with the same function = `farmtreat_monthly.csv` | OK (difference 5·10⁻⁷) |
| For each country all and only its series removed, no Croatian series, 14 countries | OK |
| Country series: pre-period means by month equal to zero after deseasonalisation | OK |

## Results

| Rank | Unit | Pre RMSE | Post RMSE | Ratio | Impact Jan 2023 | Cumulative Dec 2025 |
|---|---|---|---|---|---|---|
| 1 | AT | 0.185 | 0.573 | 3.10 | 1.44 | 10.94 |
| 2 | BE | 0.241 | 0.652 | 2.71 | −0.18 | 10.07 |
| 3 | DK | 0.229 | 0.620 | 2.70 | 0.37 | 4.24 |
| 4 | FR | 0.151 | 0.329 | 2.18 | 0.39 | 1.72 |
| 5 | FI | 0.184 | 0.382 | 2.08 | −0.62 | −1.28 |
| 6 | SE | 0.241 | 0.497 | 2.07 | −1.74 | −5.62 |
| 7 | IE | 0.212 | 0.395 | 1.87 | −0.35 | 3.61 |
| 8 | PT | 0.304 | 0.537 | 1.76 | −0.68 | 3.11 |
| 9 | ES | 0.305 | 0.528 | 1.73 | 0.77 | 11.36 |
| 10 | IT | 0.276 | 0.474 | 1.71 | −0.90 | −3.13 |
| **11** | **HR (Croatia)** | **0.249** | **0.387** | **1.56** | **0.41** | **7.95** |
| 12 | NL | 0.388 | 0.599 | 1.54 | −1.64 | 1.26 |
| 13 | DE | 0.227 | 0.342 | 1.51 | −0.15 | 1.31 |
| 14 | LU | 0.246 | 0.332 | 1.35 | −0.03 | 4.90 |
| 15 | EL | 0.455 | 0.503 | 1.11 | 0.32 | 7.82 |

- **Croatia: rank 11 of 15** for the post RMSE / pre RMSE ratio; p = 11/15 = 0.733.
- **Descriptive:** three countries without a euro changeover in 2023 have a larger cumulative effect at December 2025 than
  Croatia (ES 11.4, AT 10.9, BE 10.1) and one has a similar one (EL 7.8). The Croatian impact (0.41) is smaller in absolute
  value than that of 8 countries out of 14.
- **Limitation in section 10:** large countries pass their shocks on to the controls, so their placebo
  effect tends to be smaller.
