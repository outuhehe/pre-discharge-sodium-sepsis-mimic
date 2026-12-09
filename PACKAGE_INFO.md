# Package inventory

Code package for the manuscript "Pre-discharge sodium in the upper reference range
and 30-day post-discharge or 28-day in-hospital mortality among sepsis survivors: a MIMIC-IV and eICU-CRD cohort study".
Frozen 2026-12-09 against manuscript v32_B86 (round B86), BMC Public Health
submission, shipped as Additional file 3. The archive holds code, documentation,
the manuscript markdown and the delivered figure files. It holds no patient data
and cannot redistribute any.

## File inventory

| Path | Files | Content |
|---|---|---|
| `sql/` | 34 | cohort build from MIMIC-IV v3.1, eICU-CRD v2.0 export, item codes, flow counts |
| `R/` | 48 | analysis, tables, figures, sensitivity, multiple imputation, DCA |
| `py/` | 5 | syntax check, data dictionary, export manifest, output verification |
| `synth/` | 7 | synthetic demo that runs the model code without credentialed data |
| `env/` | 15 | renv lock, package versions, ASCII check, Dockerfile and the lock metadata; no bundled library is shipped in this archive |
| `tests/` | 2 | testthat checks on the panel builder |
| `ms/` | 1 | the manuscript markdown under the submission name, so the number check runs out of the box |
| `docs/` | 5 | variable dictionary, manuscript-to-code map, laboratory code lists, Figure 5 display rows |
| `data/` | 1 | a note only: no patient data are shipped, `out/` is created at run time |
| `fig/` | 6 | Figures 1 to 3 as PNG and PDF, written by stages 57, 58 and 83 |
| `figs/` | 9 | Figures 2, 4 and 5 sources, including the two Figure 2 panels and their merged version, written by stages 58, 64 and 65 |
| `README.md` | 1 | overview, requirements, data access, run summary, documentation map |
| `FOR_REVIEWERS.md` | 1 | reviewer entry point: no-data self-test and credentialed-database path |
| `REPRODUCE.md` | 1 | reviewer checklist: prerequisites, run order, tolerances, troubleshooting |
| `EXPECTED_RESULTS.md` | 1 | checkpoint values and checksums to compare against a rebuild |
| `SAP.md` | 1 | statistical analysis plan fixed before the models were fitted |
| `DATA_AVAILABILITY.md` | 1 | database access and redistribution rules |
| `SECURITY_AND_PRIVACY.md` | 1 | included and excluded material, safe-use rules |
| `CITATION.cff` | 1 | citation metadata for the code |
| `CHANGELOG.md` | 1 | packaging rounds after the analysis freeze |
| `requirements.txt` | 1 | Python requirement statement (standard library only) |
| `.zenodo.json` | 1 | deposit metadata for a Zenodo archive |
| `.gitignore` | 1 | ignore rules for a public repository copy |
| `sodium_sepsis_mimic.Rproj` | 1 | RStudio project file for the package root |
| `.gitattributes` | 1 | line-ending rules for a public repository copy |
| `sessionInfo.txt` | 1 | R session and package versions of record |
| `STAGE_INDEX.csv` | 1 | stage, kind, script and database for all 74 active stages |
| `CODE_MANIFEST.csv` | 1 | per-file bytes, lines, sha256, purpose |
| `SHA256SUMS.txt` | 1 | checksum list, `sha256sum -c` compatible |

## What is not in the archive

- `out/`: patient-level panels are not shipped. The aggregate checkpoint files are
  included: `out/refit_primary.csv` and `out/table3_eicu.csv` / `.md`, the refit and
  Table 3 outputs read by the checks, `out/sql_lint.txt`, the SQL lint report, and
  the stage logs under `out/rerun_*.log`. These hold model estimates, lint findings
  and console text, not patient rows.
- The manuscript `.docx` and `.pdf`. The markdown source is shipped under `ms/` so
  the number check at stage 87 runs; the typeset files add nothing to reproduction.
- The raw databases and their concept tables. `DATA_AVAILABILITY.md` gives the
  PhysioNet routes and the pinned `mimic-code` commit.

## Volume and offline library

`env/rlib.zip` is the Windows x86-64 library for R 4.6.1, matching the 120
packages in `env/renv.lock` plus their compiled DLLs. It is most of the archive
volume, so two copies are built. `Additional_file_3_Code_B86.zip` is the code and
documentation without it; `Additional_file_3_full.zip` adds the library for a
reader who wants no network at all.

The bundled binaries are Windows only. On Linux or macOS restore packages with
`renv::restore()` against `env/renv.lock`, which needs network once, or start from
`env/Dockerfile`, which pins `rocker/r-ver:4.6.1`. The Docker image has not been
built or tested, and the offline library has not been exercised on a machine that
lacks the locked packages; neither is claimed as verified.

## Derived concept tables as built

Six concept tables are read from the MIMIC Code Repository at commit
`303d26c623dcc9c49cc0f204468d4acc2f063797` and must sit in `mimiciv_derived`.
`kdigo_stages` must also exist in `regen_derived`, because stages 37 and 38 read
that schema name. Stage 8 creates it automatically when it is absent; this DDL is
the manual fallback:

```
CREATE SCHEMA IF NOT EXISTS regen_derived;
CREATE TABLE regen_derived.kdigo_stages AS SELECT * FROM mimiciv_derived.kdigo_stages;
ANALYZE regen_derived.kdigo_stages;
```

A copy of the same build keeps the AKI re-staging stages a formal no-op. Measured
on the frozen release: 18,467 panel rows match, 0 change `aki_max`, and the
exported panels are byte-identical whether `regen_derived` holds the rows or is
empty (`out/t1_pf_v3_akifix.csv` sha256 `3878de23...`,
`out/t1_pa_full_akifix.csv` sha256 `b870ac76...`). Only the diagnostic line in
`out/37_b33_aki_fix_export.txt` changes (`changed_aki_max` 0 instead of 18,467).

Copying reproduces the package; it does not assert that the stored table equals a
fresh build of the commit. Each table was regenerated at the commit and compared
row by row:

| Table | Rows locally | Result of regeneration at `303d26c` |
|---|---|---|
| `sepsis3` | 41,295 | byte-identical (`md5 076a5a31821e6804ce36c32d15a16ab0`) |
| `vasoactive_agent` | 839,543 | no differences |
| `charlson` | 546,028 | one row differs, `hadm_id 22770469`, an age-band boundary case; that admission is not in the analytic cohort |
| `ventilation` | 144,812 | regenerated table holds 144,928 stays; inside the cohort the flags differ for 72 of 20,599 stays (0.35%) |
| `kdigo_stages` | 5,099,899 | same row count and key set; `aki_stage` differs for 12,549 rows, 12,499 of them creatinine stage 1 against 3, 188 in the urine output component |
| `rrt` | 4,098,630 | no differences across all five columns |

The `kdigo_stages` difference is localised to one branch of the creatinine rule.
The concept-table cross-check recorded that, within the cohort, the maximum AKI
stage moves for 322 stays and 233 cross the stage 2 line, all upward and 18 of them
in the 142-145 mmol/L band. The variable is
a subgroup stratifier and a sensitivity covariate, not a cohort definition. The
downstream rerun on the rebuilt table gives 1.22 (0.81-1.84) for 142-145 at AKI
stage 0-1 and 1.53 (1.16-2.02) at stage 2-3, interaction P 0.34; the stored-build
values printed in the manuscript are 1.09 (0.75-1.58), 1.68 (1.30-2.18) and
P 0.101. Both are reported in the supplement.

`sql/x_compat_views.sql` adapts readers whose data already live under other schema
names: it creates the package names as views over theirs.

## Scripts outside the controller

`R/x1_na_traj.R`, `R/x2_na_traj_sens.R` and `sql/x0_na_traj.sql` are shipped but
are not stages of `R/00_run_all.R`, because they belong to the supplementary
96-hour sodium trajectory section. Run them after the chain, from the package root,
in this order: `sql/x0_na_traj.sql`, `R/x1_na_traj.R`, `R/x2_na_traj_sens.R`. The
SQL stage writes `out/na96_traj.csv`, which the two R scripts read together with
`out/base_aki.csv` (written by stage 32).

## Traceability

`CODE_MANIFEST.csv` gives bytes, lines, sha256 and a purpose line for every file.
`SHA256SUMS.txt` is the same set as a `sha256sum -c` list. The manuscript hashes
are in the record table at the top of `README.md`; any edit to a script invalidates
the mapping to the frozen numbers, and the checksum list makes that visible.

## Contact

Qi Yang, MD, Department of Critical Care Medicine, Neijiang Hospital of
Traditional Chinese Medicine, Neijiang, Sichuan, China. Email 1451559143@qq.com.
