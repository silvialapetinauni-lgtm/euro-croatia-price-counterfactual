# `croatia/` — treated series

The two Croatian series: HR_TOTAL (headline index) and HR_CP111 (restaurants and cafés). Never standardised.

| File | Content | Step |
|---|---|---|
| `hr_raw_inflation` | monthly changes, not deseasonalised (wide: `time`, `HR_TOTAL`, `HR_CP111`) | **Phase 2 (CV)**: in every window the two-block means are recomputed on the window's pre-period only |
| `hr_deseas_2blocks` | changes minus the two-block seasonal means (2005–2012, 2013–2022; post with block 2; for CP111 January 2017 excluded from the mean) | **Phase 3 (estimates)**: dependent variable of Bai and Wang, FarmTreat, Bai and Ng and the benchmark |
| `hr_seasonal_means_2blocks` | long format (`series`, `block`, `month`, `mean`): the 24 means per series | **Phase 3**: added back to the counterfactual to return to changes and price levels |
