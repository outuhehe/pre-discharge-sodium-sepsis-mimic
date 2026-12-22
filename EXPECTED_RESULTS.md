# Expected aggregate results

These checkpoints describe the frozen analysis. They are provided for verification
only: every value was read from the output file named in the last column, not
recomputed here. A rebuild should match the printed values to the precision shown.

## Cohorts

| Cohort | Patients | Deaths within 30 days of discharge | Source |
|---|---|---|---|
| Screening cohort, MIMIC-IV | 18,467 | 847 | `out/t48_table1_ref.md` |
| Complete-case analytic set, MIMIC-IV | 16,694 | 782 | `out/refit_primary.csv` |
| eICU-CRD consistency panel | 7,619 | 405 | `out/r75_eicu_ref138.txt` |
| Hospitals in the eICU panel | 192 | - | same |

## Primary model

Reference band 138-141 mmol/L, adjusted for the eleven prespecified covariates,
complete-case set of 16,694 patients and 782 deaths.

| Band (mmol/L) | Odds ratio (95% CI) | Source |
|---|---|---|
| <136 | 1.78 (1.46-2.17) | `out/refit_primary.csv`, model A |
| 136-137 | 1.20 (0.95-1.51) | same |
| 142-145 | 1.45 (1.17-1.79) | same |
| >145 | 3.30 (2.47-4.40) | same |

## Models that change one specification

| Specification | Odds ratio for 142-145 (95% CI) | Source |
|---|---|---|
| Reference band moved to 139-141 | 1.48 (1.18-1.86) | `out/refit_primary.csv`, model C |
| Discharge disposition added | 1.38 (1.12-1.71) | same, model B |
| Post hoc split, 142-143 | 1.18 (0.91-1.53) | same, model D |
| Post hoc split, 144-145 | 1.96 (1.48-2.58) | same, model D |

## Secondary and sensitivity estimates

| Analysis | Estimate (95% CI) | Source |
|---|---|---|
| Crude, 142-145 | 1.80 (1.48-2.19) | `out/78_crude.txt` |
| Multiple imputation, exposure band | 1.49 (1.22-1.82) | `out/74_mi_ref.txt` |
| Multiple imputation without the outcome | 1.49 (1.22-1.83) | `out/76_sens_ref.txt` |
| Hospital-clustered, admission level | 1.40 (1.16-1.69), 20,183 patients / 1,020 deaths | `out/76_sens_ref.txt` |
| Adjusted for discharge BUN | 1.41 (1.14-1.74), 16,664 / 779 | same |
| Same-day deaths counted as deaths | 1.49 (1.21-1.83) | same |
| Discharged home only, unadjusted | 1.55 (0.92-2.64), 9,035 / 164 | `out/(retired in v22).txt` |
| Hospice or missing disposition retained, 142-145 | 18,752 / 1,025; 16,942 / 939; 1.47 (1.20-1.79) | `out/hospice_sensitivity_models.csv` |
| Hospice retained, known disposition, 142-145 | 18,709 / 1,020; 16,904 / 936; 1.46 (1.20-1.78) | same |
| Hospice or missing disposition retained, plus discharge disposition | 16,904 / 936; 1.38 (1.13-1.68) | `out/hospice_sensitivity_models_plus_is_home.csv` |
| Haemoglobin delta-adjusted, shift -3 to +1 | 1.41 to 1.52 | `out/77_delta_ref.txt` |

## Data-integrity checkpoints

| Quantity | Value | Source |
|---|---|---|
| Sodium measurements in the final 24 hours | 20,163 | `out/61_dlab_measure_counts.txt` |
| Admissions with at least one such measurement | 18,467 | same |
| Sodium rows with null `valuenum` and non-null `value` | 0 of 4,111,289 | `out/36_dlab_null_valuenum.txt` |
| Sodium rows empty in both fields | 606 | same |

The AKI reclassification produced by rebuilding `kdigo_stages` at the pinned commit
is not a chain output and therefore has no row here; The cross-check is not part of the automated DuckDB chain.

## eICU-CRD consistency panel

Reference band 138-141 mmol/L. The table is rebuilt by `R/90_table3_eicu.R`.

| Band (mmol/L) | n | Deaths | Odds ratio (95% CI) | RD vs 138-141 (pp) | Source |
|---|---|---|---|---|---|
| <136 | 1,585 | 68 | 1.12 (0.83-1.51) | 0.02 (-1.24 to 1.28) | `out/table3_eicu.csv` |
| 136-137 | 1,124 | 38 | 0.89 (0.60-1.33) | -0.89 (-2.19 to 0.42) | same |
| 138-141 | 2,670 | 114 | 1.00 (reference) | 0.00 (reference) | same |
| 142-145 | 1,509 | 91 | 1.37 (1.06-1.77) | 1.76 (0.34 to 3.19) | same |
| >145 | 731 | 94 | 2.16 (1.63-2.86) | 8.59 (6.04 to 11.13) | same |

Continuity panel, reference band 139-141: 142-145 gives 1.43 (1.10-1.87), from the
same file.

## Figure 1 spline values

`out/fig1_rcs_curve.csv` is written by `R/fig_color/98e_rcs_color.R` from 16,694 complete cases
and 782 deaths. The model is a four-knot restricted cubic spline with 11 covariates
and a reference at 140 mmol/L.

| Quantity | Manuscript | Rebuild | Source |
|---|---|---|---|
| OR at 145 vs 140 mmol/L | 2.14 | 2.136 | `out/fig1_rcs_curve.csv` |
| OR at 150 vs 140 mmol/L | 6.05 | 6.054 | `out/fig1_rcs_curve.csv` |
| Nadir | 139.4 | 139.4 | `out/fig1_rcs_curve.csv` |
| Non-linearity chi-square | 148.91, df 2, P < 0.0001 | same | `out/R/fig_color/98e_rcs_color.R.txt` |

## Figure S1 and S2 values

`R/66_figS1_S2.R` reads `out/t1_pf_v3.csv` (written by the chain) and writes both
supplementary figures. Set `MIMIC_PROJ` to the project root before running it.
S1 is the histogram of pre-discharge sodium; the axis spans 125 to 155 mmol/L and
12 observations outside that range are omitted from the display.

| Quantity | Value | Source |
|---|---|---|
| Patients in S1 | 18,467 | `out/supp_figS1_summary.csv` |
| Median (IQR) | 138 (136 to 141) | `out/supp_figS1_summary.csv` |
| Mean (SD) | 138.5 (3.9) | `out/supp_figS1_summary.csv` |
| Share inside 138 to 141 | 41.0% | `out/supp_figS1_summary.csv` |
| Forest rows | 7 | `out/supp_figS2_forest.csv` |
| Mortality, never above 145, all patients | 3.51% | `out/supp_figS2_mortality.csv` |
| Mortality, rose above 145, all patients | 6.74% | `out/supp_figS2_mortality.csv` |
| Mortality, never above 145, within 142-145 | 3.99% | `out/supp_figS2_mortality.csv` |
| Mortality, rose above 145, within 142-145 | 7.85% | `out/supp_figS2_mortality.csv` |

## Output checksums

| File | sha256 |
|---|---|
| `out/refit_primary.csv` | `32B40CDF4453A1E3F5286DB5DCE0A8E795A28DBAE16C8454B43AFA7948784DE1` |

A full run must end with `== all passed: 75 stage(s) ==` and with
`out/87_verify_outputs.txt` ending in
`[PASS] manuscript numbers match out/refit_primary.csv` (20 csv rows, 7 of them
quoted in the manuscript and checked). Stage 64 recodes the discharge sodium into
the manuscript primary bands (`136-137`, `138-141` reference, `142-145`) and rewrites
`figs/fig4_km_mortality.png`; stage 65 rewrites `figs/fig5_sensitivity_forest.png`.
Their sizes may differ by a few bytes across graphics devices, the plotted values
should not.

## Tolerance and legitimate differences

Compare numbers, not bytes. Values are printed to the precision shown; a rebuild
should agree at that precision (tolerance 1e-6 on the printed value). The following
differ legitimately on another machine and are not failures:

- `out/run_all.log`, `out/*.txt` console logs: timestamps, durations, absolute paths;
- `CODE_MANIFEST.csv` and `SHA256SUMS.txt` at the package root: they describe the files present;
- `out/08_prereq_mimic.txt` and `out/09_prereq_eicu.txt`: wording is stable, row
  counts must match;
- `out/37_b33_aki_fix_export.txt`: the `changed_aki_max` line reads 0 when
  `regen_derived.kdigo_stages` is populated and 18,467 when it is empty; the
  exported panels are identical either way.

If a headline value differs, check in this order: the concept-table build, the
schema names, the locale (`LC_ALL=C` through the launcher), and whether the
manuscript check was bypassed. `REPRODUCE.md` sections 2, 6 and 8 cover each case.
