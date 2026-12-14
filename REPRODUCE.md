# REPRODUCE.md - reviewer checklist

This is the reviewer checklist. `README.md` gives the overview and the environment,
`EXPECTED_RESULTS.md` the acceptance values, `SAP.md` the analysis plan and
`PACKAGE_INFO.md` the inventory. Read this file first, in this order, and stop at
the first line that fails.

## 1. What the package must produce

The chain is 73 stages: 34 SQL stages (two of them prerequisite checks), 33 R stages
and 6 Python stages. A correct run ends with:

```
== all passed: 73 stage(s) ==
run.bat exit code: 0
```

and `out/87_verify_outputs.txt` ending in
`[PASS] manuscript numbers match out/refit_primary.csv`.

## 2. Data prerequisites

Both databases are credentialed. The package contains no data and cannot.

| Database | Release | Schema the code reads | Load with |
|---|---|---|---|
| `mimic` | MIMIC-IV v3.1 | `mimiciv_hosp`, `mimiciv_icu`, `mimiciv_derived`, `regen_derived` | `mimic-code/mimic-iv/buildmimic/postgres` (`create.sql`, then `load.sql`) |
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
| `work_dlab.lab_slice` (built by stage 10) | 50,262,637 |

Three base tables and six concept tables are read. The base tables come with the
release. The concept tables do not: they must be built from the MIMIC Code
Repository at commit `303d26c623dcc9c49cc0f204468d4acc2f063797`
(`mimic-iv/concepts_postgres`):

```
sepsis3  kdigo_stages  charlson  ventilation  rrt  vasoactive_agent
```

They must exist in two schemas, and this is the step most likely to be skipped:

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

If your connection role is read-only by default (a shared study account, for
example), the SQL stages need write access to the two temporary work schemas
`work_dlab` and `work_eicu_na` and read access to `regen_derived`. Either run as a
role that owns those schemas, or grant it once:

```
GRANT USAGE, CREATE ON SCHEMA work_dlab, work_eicu_na TO study_role;
GRANT USAGE ON SCHEMA regen_derived TO study_role;
GRANT SELECT ON ALL TABLES IN SCHEMA regen_derived TO study_role;
```

A role with `default_transaction_read_only = on` also needs
`PGOPTIONS='-c default_transaction_read_only=off'` for the run; the launchers do
not set this, because a read-only default is a site policy, not a package defect.

If psql reports connection refused, or database mimic does not exist, you are talking
to the wrong instance: a default PostgreSQL service can listen on 5432 without
mimic/eicu while the loaded instance listens on 5431. Set PGPORT to the loaded
instance and confirm with psql -d postgres -c \"SELECT datname FROM pg_database\".

Stage 10 builds work_dlab.lab_slice (50,262,637 rows on the frozen release) once
per run; the later lab stages read that slice instead of rescanning
mimiciv_hosp.labevents. The slice is dropped and rebuilt on every run, so reruns
stay reproducible and no permanent side table is left behind.

## 3. Software

| Component | Version | Notes |
|---|---|---|
| R | 4.6.1 | 119 packages pinned in `env/renv.lock`; `renv::restore()` needs network once |
| PostgreSQL client | 17 | `psql` on `PATH`, or set `PSQL` to its full path |
| Python | 3.9 or newer | standard library only for all seven `py/*.py` scripts |
| LibreOffice | any | optional, only to rebuild the PDF from the docx |

R 4.5.1 also completes the chain: the cross-machine run of 2026-12-14 used it and
passed all 73 stages. Packages built under a newer R print a harmless
"built under R version x.y.z" warning; it is not an estimate difference.

Windows readers can run fully offline: unpack `env/rlib.zip` (Windows x86-64 only),
then `run.bat offline`. Linux and macOS use `renv::restore()` or `env/Dockerfile`.

## 4. Run

```
run.bat demo        # 13 assertions, no data, about 5 seconds
run.bat full        # 73 stages, about 6 minutes once the data are in place
```

`run.sh` takes the same modes. Set connection overrides before calling:

Every script carries its stage number, so the file names sort into the run order.
`Rscript R/00_run_all.R --list` prints the authoritative 73-stage table (stage,
kind, script, database); `STAGE_INDEX.csv` holds the same table as a file, and
`R/00_run_all.R` is the authority behind both.

```
PGHOST PGPORT PGUSER PGPASSWORD PSQL RSCRIPT PGGSSENCMODE PGSSLMODE
```

Defaults are `127.0.0.1`, `5431`, `postgres`, `postgres`, `psql`. Both launchers
default `PGGSSENCMODE=disable` unless you set it yourself: on some Windows hosts
the libpq GSS negotiation hangs the connection with no error text, and disabling
it removes that failure mode (section 8).

Both launchers `cd` to the package root before doing anything, and the R controller
does the same, because the SQL stages write with relative paths (`out/...`). Starting
the chain from another directory still writes into the package, not into `$PWD`.

Every stage logs to `out/run_all.log` and writes its console text to
`out/<script name>.txt`. A failing stage stops the chain and prints the last six
lines; resume with `run.bat full --from <stage>` after fixing it.

`--from` and `--to` filter stages by their numeric id, not by position in the run
order. The closing stages 87, 88, 89 and 90 carry small numbers but run last, so
`--from 981` skips them. To resume a tail that mixes high and low ids, name the
stages explicitly: `run.bat full --only 87,90,88,89` runs exactly those, in the
order the controller defines. A plain `run.bat full` is unaffected.

## 4b. Supplementary figures

Supplementary Figures S1 and S2 are built by `R/66_figS1_S2.R`, outside the
73-stage chain because they do not touch the database. The script reads
`out/t1_nadir_boot.rds`, a bootstrap draw file from the pre-v23 rounds. The v23
chain no longer runs bootstrap (incremental intervals are DeLong), so that input
is not produced by the chain and is not shipped; the frozen `figs_supp/FigureS1.*`
and `FigureS2.*` in this archive are the submitted versions. Treat `R/66_figS1_S2.R`
as legacy: it documents how the shipped supplementary figures were drawn, it is
not part of v23 reproduction.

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
- the current colour figures `figs/v22/Fig1.png` to `Fig6.png` (delivered copies,
  not rewritten by the chain), and the
  runtime figures `fig/T1_sodium/fig1_rcs_na.png`, `fig2_flow_cohort.png`,
  `fig3_subgroups.png`, `figs/fig4_km_mortality.png` and
  `figs/fig5_sensitivity_forest.png` geometry. The runtime figures are written by
  stages 57, 58, 62/83, 64 and 65 from the exports and display rows in the package;
  the colour set is written by the 981-987 stages into `color/` under the package
  root and should match the delivered `figs/v22/` copies in geometry.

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
- **Legacy interaction script.** `R/95b_dehydration_interaction.R` is shipped for
  provenance but is not a stage and still carries absolute paths from the author's
  working machine. Do not run it; stage 95 covers the dehydration analysis.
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
| `psql` connects but prints nothing and never returns | libpq GSS negotiation on a Kerberos-capable Windows client | set `PGGSSENCMODE=disable` (the launchers default it); add `PGSSLMODE=disable` if the host also stalls on TLS negotiation |
| stage 37/38: `permission denied for schema regen_derived` | study role lacks read on the derived schema | section 2 grants |
| SQL stage: `permission denied for schema work_dlab` | study role cannot create in the work schema | section 2 grants, or run as owner |
| SQL stage: `cannot execute CREATE TABLE in a read-only transaction` | role default `default_transaction_read_only=on` | `PGOPTIONS='-c default_transaction_read_only=off'` for the run |
| resume with `--from` finishes but 87/88/89/90 never ran | `--from` filters by numeric id, and those ids are small | `--only 87,90,88,89`, or a plain full run |
| stage 87: value `not found` | locale comma, or a script edited | section 7, first item |
| every `verify_outputs` check red | `R_PROFILE_USER` bypassed | run through the launcher |
| `could not connect ... port 5431` | PostgreSQL not running, or another port | set `PGPORT` |
| output lands outside the package | launcher bypassed | call `run.bat` / `run.sh`, not the R file |

## 9. Contact

Qi Yang, MM, Department of Critical Care Medicine, Neijiang Hospital of Traditional
Chinese Medicine, Neijiang, Sichuan, China. Email 1451559143@qq.com.


## v23 addendum (2026-12-14): incremental analyses, current figures, portable paths

Run order after the baseline pipeline (R/40..90):
1. R/91_incremental.R, R/92_incremental_extra.R, R/97_v5_figs.R (incremental value, ROC).
   v23 removed the bootstrap rounds: incremental CIs are DeLong tests, and
   R/93_nri_boot.R is no longer shipped or staged.
2. R/95_dehydration.R (BUN / ratio / dehydration). R/95b_dehydration_interaction.R
   is legacy, not a stage (section 7).
3. R/96_eicu_incremental.R (eICU increment).
4. R/97_v5_figs.R (Fig 4 sensitivity, Fig 6 ROC, current style).
5. R/99_imitate.R (means, head-to-head, admission strata, acquisition origin, day-3 correction); read out/99_imitate.txt + out/99_*.csv.
6. Color figures: R/fig_color/98a,98d + py/fig_color_merge_flow.py (Fig 1); 98c (Fig 2); 98e + py/make_rcs_color.py (Fig 3); 98b (Fig 5).
Figure numbering and palette: docs/FIGURE_NUMBER_MAP_v22.md. Current figure PNGs: figs/v22/Fig1..6.png.

Portability (B86.5, 2026-12-14): every path in the chain is relative to the package
root (`MIMIC_PROJ`, set by both launchers). The colour stages write into `color/`
under that root (`DIR_COL` in R/00_config.R, created automatically);
`py/make_rcs_color.py` reads and writes package-relative paths and exits 0 with a
note when its optional source script is absent; `py/fig_color_merge_flow.py` takes
the canvas size from `figs/v22/Fig1.png` instead of an external docx. The chain was
re-run end to end on a second Windows machine (R 4.5.1, portable PostgreSQL 17)
with all 73 stages exit 0 and stage 87 PASS.

Author degree is MM (Master of Medicine), not MD.