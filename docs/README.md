# Documentation folder

| File | Content |
|---|---|
| `DATA_DICTIONARY.csv` | one row per analysis variable: type, n, missingness, range, unit, and the SQL file and line that defines it. Measured from the exported panels; no patient rows. |
| `MANUSCRIPT_MAP.md` | which stage and script produce each table and figure |
| `CODE_LISTS.md` | laboratory item identifiers used by the discharge-laboratory panels, with the label each identifier carries in MIMIC-IV v3.1 |
| `FIG5_SENSITIVITY_ROWS.csv` | the twelve display rows of Figure 5: model, n, deaths, odds ratio and 95% confidence limits, read by stage 65 |

The narrative documents stay at the package root: `README.md` for the overview,
`REPRODUCE.md` for the run order, `EXPECTED_RESULTS.md` for the checkpoints,
`PACKAGE_INFO.md` for the inventory, `SAP.md` for the analysis plan.
