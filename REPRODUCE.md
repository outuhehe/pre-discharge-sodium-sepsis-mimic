# REPRODUCE.md - reviewer checklist

This is the reviewer checklist. `README.md` gives the overview and the environment,
`EXPECTED_RESULTS.md` the acceptance values, `SAP.md` the analysis plan and
`PACKAGE_INFO.md` the inventory. Read this file first, in this order, and stop at
the first line that fails.

## 1. What the package must produce

The chain is 74 stages: 32 SQL stages (two of them prerequisite checks), 38 R stages
and 4 Python stages. A correct run ends with:

```
== all passed: 74 stage(s) ==
run.bat exit code: 0
```

and `out/87_verify_outputs.txt` ending in
`[PASS] manuscript numbers match out/refit_primary.csv`.

## 2. Data prerequisites

Both databases are credentialed. The package contains no data and cannot.

| Database | Release | Schema the code reads | Load with |
|---|---|---|---|
| `mimic` | MIMIC-IV v3.1 | `mimiciv_hosp`, `mimiciv_icu`, `mimiciv_derived`; stage 8 creates `regen_derived` | `mimic-code/mimic-iv/buildmimic/postgres` (`create.sql`, then `load.sql`) |
| `eicu` | eICU-CRD v2.0 | `eicu_crd` | `mimic-code/eicu-code/buildmimic/postgres` |

The names above are literal in the SQL files. Load the data under those names, or
create them as views over your own schema names with `sql/x_compat_views.sql`
(section 5).

Fingerprints of the release this package was frozen against. Stage 8 prints these
and marks any mismatch:

| Relation | Rows |
|---|---|
| `mimiciv_hosp.patients` | 364,627 |
| `mimiciv_hosp.admissions` | 546,028 |
| `mimiciv_icu.icustays` | 94,458 |
| `eicu_crd.patient` | 200,859 |

Three base tables and six concept tables are read. The base tables come with the
release. The concept tables do not: they must be built from the MIMIC Code
Repository at commit `303d26c623dcc9c49cc0f204468d4acc2f063797`
(`mimic-iv/concepts_postgres`):

```
sepsis3  kdigo_stages  charlson  ventilation  rrt  vasoactive_agent
```

They must exist in two schemas. Stage 8 now creates `regen_derived.kdigo_stages` automatically when `mimiciv_derived.kdigo_stages` is present; the DDL under item 2 is the manual fallback. If stage 8 still names `regen_derived.kdigo_stages` in its error, the source table in `mimiciv_derived` is missing or not readable.

1. `mimiciv_derived` holds all six. `mimic-code`'s `postgres-make-concepts.sql`
   builds them there by default.
2. `regen_derived` holds `kdigo_stages` only, rebuilt from the same commit. Only
   `sql/37_b33_aki_fix_export.sql` and `sql/38_b33_aki_fix_export2.sql` read it:

```
CREATE SCHEMA IF NOT EXISTS regen_derived;
CREATE TABLE regen_derived.kdigo_stages AS SELECT * FROM mimiciv_derived.kdigo_stages;
ANALYZE regen_derived.kdigo_stages;
```

   A copy of the same build is what makes the AKI re-staging stage a formal no-op
   rather than a change of estimates. Measured on the frozen release: 18,467 panel
   rows match, 0 change `aki_max`, and `out/t1_pf_v3_akifix.csv` is byte-identical
   (sha256 `3878de23...`) to a run against an empty `regen_derived`.

   A copy reproduces this package, it is not a claim that the stored table equals a
   fresh build of the commit. It does not: the section "Derived concept tables" in
   `README.md` records 12,549 differing `aki_stage` rows out of 5,099,899, localised
   to one branch of the creatinine rule. Measured against the stored build on the
   frozen cohort,
   rebuilding `kdigo_stages` from the commit moves `aki_max` for 322 of 18,467
   admissions and moves 233 of them across the stage 2 line. The AKI subgroup then
   reads 1.09 (0.75-1.58) at stage 0-1 and 1.68 (1.30-2.18) at stage 2-3, with
   interaction P 0.077, against 1.05 (0.72-1.52), 1.70 (1.31-2.21) and P 0.101
   on the stored build. The estimates the manuscript prints are the stored-build
   ones, and that is what the package reproduces.

Stage 8 checks all twelve relations and stops with one line naming what is missing.
Stage 9 does the same for the four eICU tables.

## 3. Software

| Component | Version | Notes |
|---|---|---|
| R | 4.6.1 | 120 packages pinned in `env/renv.lock`; `renv::restore()` needs network once |
| PostgreSQL client | 17 | `psql` on `PATH`, or set `PSQL`; `run.bat` also checks the common install paths |
| Python | 3.9 or newer | standard library only for the four staged `py/*.py` scripts; the optional `py/58_merge_fig2.py` needs Pillow 13.0.0 |
| LibreOffice | any | optional, only to rebuild the PDF from the docx |

Windows readers can run fully offline: unpack `env/rlib.zip` (Windows x86-64 only),
then `run.bat offline`. Linux and macOS use `renv::restore()` or `env/Dockerfile`.

## 4. Run

```
run.bat demo        # 13 assertions, no data, about 5 seconds
run.bat full        # 74 stages, about 9-15 minutes once the data are in place
```

`run.sh` takes the same modes. Connection overrides can be set before calling:

```
PGHOST PGPORT PGUSER PGPASSWORD PSQL RSCRIPT
```

Defaults are `127.0.0.1`, `5431`, `postgres`, `postgres`, `psql`. `run.bat` also
looks for R 4.6.1 under `%LOCALAPPDATA%\R` and `%ProgramFiles%\R`, and for `psql`
under `%ProgramFiles%\PostgreSQL` and `D:\Physionet\postgresql`, so a standard
install needs neither `RSCRIPT` nor `PSQL`.

Every script carries a stage number, but the run order is the order in
`R/00_run_all.R`, not numeric order. Stage 25 builds `work_dlab.t1_pa` before stage
23 exports it, and stage 35 builds `work_eicu_na.cohort` before stage 33 exports it.
The rest is: SQL stages 8 to 38, R stages 40 to 48 and 51 to 60, SQL stage 61, R
stages 63 to 65 and 67, Python stage 69, R stages 72 to 86, Python stage 87, R stage
90, and Python stages 88 and 89. `STAGE_INDEX.csv` holds the same 74 stages as a
table (stage, kind, script, database), and `R/00_run_all.R` is the authority behind
both.

Both launchers `cd` to the package root before doing anything, and the R controller
does the same, because the SQL stages write with relative paths (`out/...`). Starting
the chain from another directory still writes into the package, not into `$PWD`.

Every stage logs to `out/run_all.log` and writes its console text to
`out/<script name>.txt`. A failing stage stops the chain and prints the last six
lines; resume with `run.bat full --from <stage>` after fixing it.

## 4b. Supplementary figures

Supplementary Figures S1 and S2 are built by `R/66_figS1_S2.R`, outside the
74-stage chain because they do not touch the database. The script reads
`out/t1_nadir_boot.rds`, which is included, and writes `figures_supp/FigureS1.*`
and `figures_supp/FigureS2.*`. Run it from the package root with `MIMIC_PROJ`
set to that root:

```
set MIMIC_PROJ=%CD%
Rscript R/66_figS1_S2.R
```

The expected values are listed under Figure S1 and S2 in `EXPECTED_RESULTS.md`.
## 5. If the data live under other schema names

`sql/x_compat_views.sql` creates the twelve package names as views over your
schemas, so no analysis file changes:

```
psql -h HOST -p PORT -U USER -d mimic \
  -v src_hosp=my_hosp -v src_icu=my_icu \
  -v src_derived=my_derived -v src_regen=my_regen \
  -f sql/x_compat_views.sql
```

It refuses to run if a target name already holds a real table. Re-run stage 8
afterwards to confirm every relation resolves.

## 6. What to compare, and what will differ

Do not compare the output files byte for byte: logs, manifests and the diagnostic
lines named below legitimately differ on another machine. Compare numbers.

| Will differ | Why |
|---|---|
| `out/run_all.log`, `out/*.txt` logs | timestamps, stage durations, absolute paths |
| `CODE_MANIFEST.csv`, `SHA256SUMS.txt` at the package root | they describe the files present, not the estimates |
| `out/08_prereq_mimic.txt`, `out/09_prereq_eicu.txt` | row-count table prints the same numbers, wording is stable |
| `out/37_b33_aki_fix_export.txt` | line `changed_aki_max` reads 0 when `regen_derived` is populated and 18,467 when it is empty; the exported panels are identical either way |

Must match exactly (tolerance 1e-6 on printed values):

- the headline estimates the manuscript quotes,
- `out/refit_primary.csv` (21 rows),
- `out/87_verify_outputs.txt` (PASS line),
- `fig/T1_sodium/fig1_rcs_na.png`, `fig2_flow_cohort.png` and
  `fig3_subgroups.png` geometry, and `figs/fig4_km_mortality.png` and
  `fig5_sensitivity_forest.png` geometry. Figures 1 to 3 are written by stages 57,
  58 and 62/83; Figure 4 by stage 64 and Figure 5 by stage 65, all from the
  exports and display rows in the package.

`EXPECTED_RESULTS.md` lists these as a table with the source file behind each
value, so a reader can compare one row at a time instead of diffing the whole
`out/` directory.

## 7. Known boundaries, stated rather than hidden

- **Locale.** R writes `0.85` or `0,85` depending on the locale, and the manuscript
  check compares decimal strings. Both launchers export `LC_ALL=C` and load
  `env/Rprofile_pkg.R`, which fixes `OutDec` and `LC_NUMERIC`. A checked-out run that
  bypasses the launchers can still show commas; that is a formatting mismatch, not a
  different estimate.
- **BUN quintile order.** `sql/15_dlab_final.sql` breaks ties on `hadm_id` so the
  quintile cut points are stable across runs. Panels built before that fix may print
  a different quintile table; re-run stage 15.
- **Trajectory scripts.** `R/x1_na_traj.R`, `R/x2_na_traj_sens.R` and
  `sql/x0_na_traj.sql` are shipped but are not stages, because they belong to the
  supplementary 96-hour trajectory section. Run them after the chain, from the
  package root: `sql/x0_na_traj.sql` first (it writes `out/na96_traj.csv`), then
  `R/x1_na_traj.R`, then `R/x2_na_traj_sens.R`.
- **Identity.** This archive is Additional file 3 of the manuscript. The file submitted
  with the paper is `Additional_file_3_Code_B86.zip`; `Additional_file_3_full.zip` is the
  same code with `env/rlib.zip` added for a reader who wants no network at all.
- **Volume.** `Additional_file_3_Code_B86.zip` is about 1.2 MB and carries no R library.
  Restore R packages from `env/renv.lock`, or unpack the library from the full zip.
- **Manuscript check.** `ms/Yang_sodium_BMC_Public_Health_B86.md` ships with the package so
  stage 87 runs out of the box. Delete `ms/` for a code-only copy; the runner prints a
  note and skips stage 87 instead of failing.

## 8. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| stage 8: `missing required relation(s) ...` | concept tables not built, or built under other names | section 2, or section 5 |
| stage 8: `MISMATCH: different MIMIC-IV release` | partial load or another release | re-import v3.1 |
| stage 9: `missing required relation(s) in the eicu database` | eICU loaded into `public` | section 5 with `src_*` pointed at `public` |
| `psql: command not found` / `psql is not defined` | client not on `PATH` | set `PSQL` to the full path |
| stage 87: value `not found` | locale comma, or a script edited | section 7, first item |
| every `verify_outputs` check red | `R_PROFILE_USER` bypassed | run through the launcher |
| `could not connect ... port 5431` | PostgreSQL not running, or another port | set `PGPORT` |
| output lands outside the package | launcher bypassed | call `run.bat` / `run.sh`, not the R file |

## 9. Contact

Qi Yang, MD, Department of Critical Care Medicine, Neijiang Hospital of Traditional
Chinese Medicine, Neijiang, Sichuan, China. Email 1451559143@qq.com.
