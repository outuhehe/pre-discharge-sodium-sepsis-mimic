# Pre-discharge serum sodium and mortality in critically ill adults with sepsis (MIMIC-IV v3.1 and eICU-CRD v2.0)

Reproducibility code for the analysis of the last serum sodium measured within 24 hours before hospital discharge and 30-day post-discharge or 28-day in-hospital mortality among adults with Sepsis-3 sepsis. The primary cohort is from MIMIC-IV v3.1. An eICU-CRD v2.0 panel provides an external consistency analysis. No raw patient data are included.

This package reads local Parquet or CSV files with in-process DuckDB. No PostgreSQL server, port, password or client tool is required. A credentialed user can rebuild every reported number, table and figure from local copies of the two databases.

Package version: B86.15 (DuckDB backend), 2026-12-22

## Fast reproducibility check

- Data: MIMIC-IV v3.1 and eICU-CRD v2.0 from PhysioNet; schema names mimiciv_hosp, mimiciv_icu, mimiciv_derived and eicu_crd.
- Python 3.9 or newer with the packages in environment/requirements-analysis.txt (duckdb==1.5.5 and pillow==13.0.0).
- R 4.6.1 with the packages listed in sessionInfo.txt and renv.lock.
- Put the local data folder at ./data, pass --data-dir <dir>, or edit run_sodium_config.ini.example and copy it to run_sodium_config.ini.
- Read-only preflight: python run_sodium_all.py --preflight
- Package self-check without patient data: python -m py_compile run_sodium_all.py py/verify_expected_outputs.py
- Full run with expected-output verification: python run_sodium_all.py --data-dir <dir> --verify

A successful full run ends with VERIFY RESULT: PASS and copies the verified aggregate CSVs to results/. Row-level intermediates remain under out/ on the local machine.

## Contents

| Path | What it holds |
|---|---|
| run_sodium_all.py | Cross-platform DuckDB master pipeline (stages.json lists all 75 stages) |
| run_sodium_all.cmd, run_sodium_all.ps1, run_sodium_all.sh | One-command launchers for Windows and macOS/Linux |
| run_sodium_config.ini.example | Optional local data-folder and Rscript path template |
| stages.json | Ordered stage list: 35 DuckDB SQL stages, 34 R stages and 6 Python stages |
| sql/ | Cohort construction and exports: 08-38 MIMIC-IV and eICU-CRD chains; 61 measurement counts; 99 sodium-support SQL |
| R/ | Analysis, models, sensitivity analyses, multiple imputation, tables, figures and environment record |
| py/ | Data dictionary, expected-output verifier, manifest, syntax check and colour-figure helpers |
| tests/ | testthat checks for the panel builder |
| synth/ | Synthetic plumbing demo that needs no credentialed data |
| docs/ | Data setup guide, data dictionary, code lists and figure-number map |
| environment/ | Exact Python requirement and environment notes |
| expected_output/ | 22 frozen aggregate CSV checkpoints used by the verifier |
| SAP.md, EXPECTED_RESULTS.md | Statistical analysis plan and headline acceptance values |
| DATA_AVAILABILITY.md, SECURITY_AND_PRIVACY.md | Data access and safe-use notes |
| CITATION.cff, LICENSE, CHANGELOG.md | Citation, licence and packaging history |

## Scripts and stages

The leading number in a script name is its numeric stage label. The execution order is held in stages.json; stage 72 is placed before stage 43 because 43_ext_analyses_b33.R reads the refitted primary table produced by 72_refit_primary.R.

| Script group | What it does |
|---|---|
| sql/08_prereq_mimic.sql, sql/09_prereq_eicu.sql, sql/10_dlab_base.sql | Source-table checks and base cohort materialization |
| sql/11-22 | Discharge lab extraction, sodium panel, population rules, flow counts and drop audit |
| sql/23-38 | Exports, secondary panels, admission sodium, readmission, eICU panel, AKI fix exports |
| sql/61_dlab_measure_counts.sql, sql/99_na_d3.sql, sql/99_na_exports.sql | Measurement counts and sodium support exports |
| R/00_config.R, R/40_build_first_hosp_panel.R, R/41_primary_models.R, R/42_sensitivity.R | Shared paths, first-hospital-stay panel, primary and sensitivity models |
| R/43_ext_analyses_b33.R, R/44_absrisk_readm.R, R/47_bun_sensitivity.R, R/48_redteam_checks_b33.R | Extended analyses, absolute risk, BUN sensitivity and red-team checks |
| sql/45_hospice_panel.sql, R/46_hospice_sensitivity.R | Hospice-retention sensitivity panel, flow counts and 11-covariate refit |
| R/51_B_support.R, R/54_table1.R, R/55_s2_coefficients.R, R/56_table2.R | Support tables, baseline table, coefficient table and table assembly |
| R/59_mi_no_outcome.R, R/60_export_pf_hadm.R, R/67_env_record.R | Multiple imputation, analysis-set export and environment record |
| R/72_refit_primary.R, R/73_table2_ref.R, R/74_mi_ref.R, R/75_reframe_tables.R, R/76_sens_ref.R, R/77_delta_ref.R, R/78_crude.R | Reference-band refits, imputation summaries, sensitivity refits and crude estimates |
| R/86_eicu_ref138.R, R/90_table3_eicu.R | eICU-CRD reference-band and table 3 analyses |
| R/91_incremental.R, R/92_incremental_extra.R, R/95_dehydration.R, R/95b_dehydration_interaction.R, R/96_eicu_incremental.R, R/97_v5_figs.R, R/99_imitate.R | Incremental value, dehydration, eICU incremental and figure assembly |
| R/fig_color/98a-98e and py/fig_color_merge_flow.py, py/make_rcs_color.py | Colour flow diagram, subgroup and RCS helpers |
| py/87_verify_outputs.py, py/88_make_manifest.py, py/89_check_syntax.py | Output checks, manifest generation and syntax check |
| py/69_make_data_dictionary.py, py/verify_expected_outputs.py | Data dictionary and expected-output verifier |

## Software requirements

- Python 3.9 or newer with duckdb==1.5.5 and pillow==13.0.0; see environment/requirements-analysis.txt.
- R with cmprsk, data.table, ggplot2, Hmisc, lme4, lmtest, mice, pROC, rms, sandwich, survival and tableone. Exact versions are in renv.lock and sessionInfo.txt.
- Local MIMIC-IV v3.1 and eICU-CRD v2.0 tables in Parquet, .csv.gz or .csv format. See docs/DATA_SETUP.md.
- No PostgreSQL installation or client is required.

## One-command reproduction

Extract the ZIP into a writable folder. Put the data folder at ./data (default) or configure it by one of:

1. --data-dir /path/to/data on the command line;
2. SODIUM_DATA_DIR environment variable;
3. [data] dir = /path/to/data in run_sodium_config.ini (copy run_sodium_config.ini.example).

Windows Command Prompt or double-click:

    run_sodium_all.cmd

Windows PowerShell:

    .\run_sodium_all.ps1

macOS or Linux:

    bash run_sodium_all.sh
    ./run_sodium_all.sh

Direct Python call on any operating system:

    python run_sodium_all.py --data-dir /path/to/data --verify

The launcher finds Python and Rscript from PATH or common install locations, checks every required input table, opens local Parquet/CSV files as DuckDB views in memory, runs all 75 stages in stages.json order, verifies aggregate expected_output CSVs and copies verified files to results/. Logs are under out/run_all.log and out/<script>.txt.

## Options

- --preflight: check package files, Python/DuckDB, Rscript and local data tables, then exit.
- --list: list all 75 stages in execution order.
- --dry-run: print planned commands without writing outputs.
- --from <stage> / --to <stage>: filter by numeric stage id, not by run position.
- --only 43,72: run named stages only.
- --kind sql|r|py: run only one stage kind.
- --skip-sql: skip SQL stages when using existing out/ intermediates.
- --verify: verify expected_output/ against out/. Verification is also run by default unless --skip-verify is passed.
- --skip-verify: skip expected-output verification for debugging only.

## Verification and headline values

A complete run verifies every CSV in expected_output/ against the matching file in out/ with numeric tolerance 1e-9 and row order ignored. Every expected file must be present; missing files, changed row counts, changed headers or numeric differences above tolerance fail the run.

Headline acceptance values from the frozen analysis:

| Quantity | Value | Source |
|---|---|---|
| Screening cohort / deaths | 18,467 / 847 | out/t48_table1_ref.md |
| Complete-case analytic set / deaths | 16,694 / 782 | out/refit_primary.csv |
| Band 142-145 mmol/L, adjusted, reference 138-141 | 1.45 (1.17-1.79) | out/refit_primary.csv model A |
| Band >145 mmol/L | 3.30 (2.47-4.40) | same |
| Band <136 mmol/L | 1.78 (1.46-2.17) | same |
| Hospice or missing disposition retained, 142-145 | 1.47 (1.20-1.79) | out/hospice_sensitivity_models.csv |
| Hospice retained, known disposition, 142-145 | 1.46 (1.20-1.78) | same |
| Multiple imputation, exposure band 142-145 | 1.49 (1.22-1.82) | out/74_mi_ref.txt |
| eICU, 136-137 under 138-141 | 0.89 (0.60-1.33) | out/r75_eicu_ref138.txt |
| eICU, 142-145 under 138-141 | 1.37 (1.06-1.77) | same |

## Data access

MIMIC-IV v3.1 (PhysioNet, DOI 10.13026/kpb9-mt58) and eICU-CRD v2.0 (PhysioNet, DOI 10.13026/C2WM1R) require credentialed access and a signed data use agreement. Neither database nor any row-level extract is redistributed here. Derived concepts (sepsis3, kdigo_stages, charlson, ventilation, rrt and vasoactive_agent) follow the MIMIC Code Repository definitions; see docs/DATA_SETUP.md.

## Privacy and limitations

Raw patient records, row-level intermediate CSVs and logs remain local. Only aggregate checkpoint CSVs in expected_output/ should be shared. The synthetic demo exercises the plumbing, not the published estimates. Observational estimates support associations, not causal effects.

