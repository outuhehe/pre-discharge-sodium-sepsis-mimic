# Change log

## B86.15. Portable hospital length-of-stay rounding (2026-12-22)

- Removed the intermediate ::numeric cast from the hospital length-of-stay expression in sql/10_dlab_base.sql. DuckDB casts DOUBLE to NUMERIC with three decimals before the outer ROUND(..., 2), which double-rounded 789 of 18,752 admissions up by 0.01 day relative to PostgreSQL. Direct ROUND on the double restores the PostgreSQL analysis panel exactly.
- Refreshed six expected_output checkpoints generated from the previous DuckDB values (99_head.csv, fig3_subgroups_drawn.csv, inc_dca.csv, r12_subgroups_b33.csv, r37_s2_coef.csv, r37_s2_coef_ref138.csv). Differences were confined to the fifth or sixth decimal or smaller; the hospice sensitivity table now matches its checkpoint exactly and all 22 checkpoints pass on a clean oxygen-PC run.
- No reported manuscript estimate, table or figure changed at reported precision.

## B86.14. Hospice-retention sensitivity (2026-12-22)

- Added sql/45_hospice_panel.sql and R/46_hospice_sensitivity.R (75 stages: 35 SQL, 34 R, 6 Python). The panel retains 1,201 hospice discharges and 78 admissions with missing discharge disposition before reselecting the first eligible hospitalisation per patient (18,752 patients, 1,025 deaths; 16,942 complete cases, 939 deaths).
- Added the two hospice-retention rows to Figure 4 and expected_output/hospice_sensitivity_models.csv and expected_output/hospice_sensitivity_models_plus_is_home.csv (22 checkpoints). Primary results unchanged.

## B86.12. Dependency declaration fix (2026-12-21)

- Added pillow==13.0.0 to environment/requirements-analysis.txt and updated the Python prerequisite lines in README, REPRODUCE and environment notes. The clean oxygen-PC reproduction initially failed at the Figure 1 merge stage until Pillow was installed.

## B86.11. SQL speed pass (2026-12-21)

- pruned work_dlab.lab_slice at creation to hadm_id values present in work_dlab.base, the study cohort used by every downstream analysis query; the slice fell from 50,262,637 to 10,653,991 rows. Stage 10 runtime fell from 76.9 seconds to 14.3 seconds in a single-stage rerun on the same local Parquet data.
- kept the all-record sodium missingness checkpoint in 36_dlab_null_valuenum.sql reading directly from labevents so its source population is unchanged.
- no analytic definition or published output changed; full-chain verification was rerun against all 20 expected outputs.

## B86.10. DuckDB backend migration (2026-12-21)

- Removed the PostgreSQL server/client requirement. run_sodium_all.py now loads local Parquet or CSV files as in-memory DuckDB views, executes all SQL stages in one connection, and needs no port, password, psql or database load.
- Added run_sodium_all.cmd, run_sodium_all.ps1, run_sodium_all.sh, run_sodium_config.ini.example and an ordered stages.json (34 SQL, 33 R and 6 Python stages). Stage 72 is placed before stage 43 so the refitted primary table exists when stage 43 reads it.
- Rewrote PostgreSQL-specific SQL for DuckDB (regex search semantics, COPY syntax, width_bucket replacement, schema view handling) while preserving the analytic definitions and results.
- Added expected_output/ with 20 aggregate CSV checkpoints and automatic verification (numeric tolerance 1e-9, row order ignored) with verified copies written to results/.
- Updated environment record, DATA_SETUP.md, README.md and REPRODUCE.md for DuckDB; removed obsolete PostgreSQL Docker and launcher files. No published estimate changed.

The package is frozen against manuscript v32_B86. This file records the packaging
rounds that followed the analysis freeze. No round after B48 changed a script that
produces a manuscript estimate; `out/refit_primary.csv` is the frozen refit output, and
its current sha256 is recorded in `EXPECTED_RESULTS.md`.

## B86.9. Pre-submission audit pass (2026-12-14)

- Confidence-interval connectors unified to "to" in the abstract and in the
  supplementary material, matching the main text and tables; interquartile
  ranges and band labels keep hyphens. STROBE and RECORD checklist headers now
  carry the current manuscript title verbatim.
- py/89_check_syntax.py relativizes machine-local paths before writing
  out/sql_lint.txt, so the shipped lint report carries no absolute paths or
  user names. README table count corrected to seven. No estimate changed.

## B86.8. ORCID unification and supplementary bootstrap purge (2026-12-14)

- Author ORCID unified to 0009-0003-2655-8483, the record linked to the Research
  Square account and carrying the posted platelet preprint; the private empty
  record 0009-0004-8845-0960 was removed from the manuscript md/docx and from the
  package front matter.
- Supplementary Figure S1 rebuilt as the pre-discharge serum sodium histogram of
  the MIMIC-IV analytic cohort (n 18467, median 138 mmol/L, IQR 136-141, reference
  band 138-141 holding 41.01%); the bootstrap nadir figure, out/t1_nadir_boot.rds
  and the 4,000-resample Newcombe check in R/44 were removed. Newcombe intervals
  are reported without resample validation. SAP, REPRODUCE, EXPECTED_RESULTS and
  PACKAGE_INFO updated. Frozen estimates unchanged (refit_primary.csv sha256
  32B40CDF4453A1E3F5286DB5DCE0A8E795A28DBAE16C8454B43AFA7948784DE1).

## B86.7. Citation pass (2026-12-14)

- Manuscript data-availability statement now cites the Zenodo concept DOI
  (10.5281/zenodo.24993186) only, which always resolves to the latest archived
  version; the version-specific B86.4 DOI was removed from the English text and
  the matching archive sentence was added to the Chinese counterpart. No analysis,
  script or frozen output changed.

## B86.6. SQL slice speed pass (2026-12-14)

- Stage 10 materializes work_dlab.lab_slice once per run (41 study itemids, exact value filters, no admission or time predicate) with indexes on (hadm_id,itemid,charttime) and (itemid,charttime); stages 11/12/13/20/22/27/28/36/99_na_d3 read the slice, and stage 61 replaces two per-row correlated subqueries with one join to work_dlab.base. Measured on the second machine: full chain 1540.8s -> 686.9s (2.24x); stage 10 2.2s -> 444.0s, stage 36 458.3s -> 5.6s, stage 13 137.6s -> 2.8s. refit_primary.csv and t1_pf_v3.csv sha256 unchanged and 87_verify_outputs [PASS]. No cohort, variable, window or model change.
- REPRODUCE gains a wrong-instance/port note and the lab_slice row count.

## B86.5. Portability and documentation pass (2026-12-14)

- Made every chain path package-relative: `R/99_imitate.R`, `R/00_config.R`
  (new `DIR_COL`, auto-created), the five `R/fig_color/98*.R` scripts,
  `py/make_rcs_color.py` and `py/fig_color_merge_flow.py`. No analysis changed;
  the colour canvas now comes from `figs/v22/Fig1.png` instead of an external docx.
- Launchers default `PGGSSENCMODE=disable` (libpq GSS hang on some Windows hosts);
  documented `--from` numeric-id filtering and the `--only` resume form.
- Documentation refreshed to the v23 chain: 73 stages (34 SQL / 33 R / 6 Python),
  `STAGE_INDEX.csv` regenerated, bootstrap round removed from the run order
  (DeLong-only incremental intervals), `R/66_figS1_S2.R` and
  `R/95b_dehydration_interaction.R` labelled legacy, inventory and checksums
  rebuilt over the shipped file set, run logs and patient-level exports excluded.
- Verification: second Windows machine (R 4.5.1, portable PostgreSQL 17), full
  chain 73/73 exit 0, stage 87 `[PASS]`; author machine (R 4.6.1) re-ran 99/88/89
  exit 0 with identical `out/99_imitate.txt` values; stage 89
  `[PASS] R 48 / Python 7 / SQL 35`.

## B86. Submission package pass

- Added the 136-137 mmol/L row and the complete risk-difference column to Table 3
  (stage 90), merged the eICU flow panel into Figure 2, recoded Figure 4 as a
  Kaplan-Meier plot, and overlaid the sodium histogram on Figure 1.
- Added the RECORD and STROBE checklists and removed duplicated sentences from
  Additional file 1.
- Verification: full chain `== all passed: 74 stage(s) ==`, exit code 0; stage 87
  `[PASS]`; stage 89 `[PASS] R 56 / Python 5 / SQL 34`.

## B85. Test harness path fix

- Fixed `tests/testthat.R`: it now resolves `MIMIC_PROJ` to the absolute project
  root before `test_dir()` changes the working directory. Previously a fresh
  checkout run exactly as the README instructs failed at the first test because
  `out/t1_pf.rds` was looked up under `tests/testthat/out/`.
- No analysis script changed. The 77-stage chain, Figure 4 recode and
  `out/refit_primary.csv` are unchanged from B84.

Verification: `Rscript tests/testthat.R` PASS from the project root; `run.bat
check` PASS with and without `env/rlib`; `run.bat offline` 45/45; `run.bat full`
77/77; demo 13/13.

## B84. ASCII gate and offline library

- Excluded `env/rlib` from `env/check_ascii.ps1` in the same way stage 89 now
  excludes it. `run.bat check` with an unpacked offline library previously failed
  on the third-party packages' own Markdown files (78 files), although the package
  code itself was ASCII.
- No analysis script changed. The 77-stage chain, Figure 4 recode and
  `out/refit_primary.csv` are unchanged from B83.

Verification: `run.bat check` PASS with the unpacked library; `run.bat offline`
45/45; `run.bat full` 77/77; demo 13/13; fresh checksums 145/145.

## B83. Audit fixes

- Recoded Figure 4 from the raw pre-discharge sodium into the manuscript primary
  bands, `136-137` and `138-141` (reference), instead of the earlier SQL split at
  139. The recoded counts are 3,339 and 7,574, matching Table 1. The 30-day
  incidences are now 25.1, 21.6, 20.1, 20.9 and 22.1 per cent for `<136`,
  `136-137`, `138-141`, `142-145` and `>145`. The primary model and
  `out/refit_primary.csv` are unchanged.
- Narrowed the syntax gate to `env/*.R`. It no longer recurses into `env/rlib`,
  where third-party package sources such as `MASS/scripts/ch16.R` are not valid R.
  `run.bat offline` now reaches stage 89 with an unpacked library.
- Added `!docs/*.csv` to `.gitignore`. `docs/FIG5_SENSITIVITY_ROWS.csv` is an input
  to stage 65 and `docs/DATA_DICTIONARY.csv` is delivered documentation; the
  blanket `*.csv` rule would have dropped both from a public repository clone.
- Set the `run.sh` Unix mode to 100755 in the zip metadata, so `./run.sh demo` works
  after extraction. The README still recommends `bash run.sh demo` as a fallback.
- Clarified that `SHA256SUMS.txt` is checked before the first stage: a rebuild
  rewrites figures and PDF/PNG device timestamps change their bytes.

Verification: 77/77 stages, stage 87 PASS, `out/refit_primary.csv` sha256 unchanged;
fresh demo 13/13; fresh full 146/146 checksums before the run; `run.bat offline` with
the unpacked library.

## B82. Repository shell and metadata

- Added `.gitignore` to the archive (it existed in the working tree but was
  excluded from the zip) and added an RStudio project file,
  `sodium_sepsis_mimic.Rproj`, at the package root.
- Added `data/README.md` as a named data folder that states no patient data are
  shipped and that `out/` is created at run time.
- Corrected `CITATION.cff` from version B79 to B82, matching `.zenodo.json`,
  `README.md` and `PACKAGE_INFO.md`. No repository URL or DOI is recorded because
  neither exists yet.
- No analysis or figure script changed; the chain remains 77 stages.

Verification: archive rebuilt at 146 files; `verify_zip.py` 0 checksum mismatches
(145 slim / 146 full); `run.bat demo` 13/13; the full chain was not rerun because no
script on it changed, so the B81 77/77 result and the `refit_primary.csv` sha256
still stand.

## B81. Figures 4 and 5 moved into the chain

- Added stage 64 (`R/64_fig4_cif.R`): recomputes the cumulative incidence of
  readmission by discharge sodium band from `out/t1_readm.csv` and
  `out/na_hosp.csv`, with death as a competing event, and writes
  `figs/fig4_cif_readmission.png` and `.pdf` plus the plotted grid
  `out/fig4_cif_curves.csv`. Base R graphics only.
- Added stage 65 (`R/65_fig5_forest.R`): draws the twelve-row sensitivity forest
  from `docs/FIG5_SENSITIVITY_ROWS.csv` and writes
  `figs/fig5_sensitivity_forest.png` and `.pdf`. Base R graphics only, no
  matplotlib, so the stage runs in the offline library.
- Added `docs/FIG5_SENSITIVITY_ROWS.csv` and listed it in `docs/README.md`; the
  rows are transcribed at manuscript precision from the sensitivity outputs of
  stages 63, 66 and 72 to 86, and the script refits nothing.
- The chain is now 77 stages: 32 SQL, 41 R and 4 Python. `docs/MANUSCRIPT_MAP.md`,
  `README.md`, `REPRODUCE.md`, `EXPECTED_RESULTS.md` and `PACKAGE_INFO.md` were
  updated from "data yes, image no" to stages 64 and 65.

Verification of this round: clean extract, full chain `== all passed: 77 stage(s) ==`
with exit 0; stages 64 and 65 exit 0 and rewrite both figure files; stage 87 PASS
(21 refit rows, 7 checked); stage 89 gate PASS (R 54, Python 4, SQL 34);
`out/refit_primary.csv` sha256 unchanged (`60E0586F...675E`); `verify_zip.py`
0 checksum mismatches.

## B80. Documentation and file layout completed

- Added a `docs/` folder: `DATA_DICTIONARY.csv` (one row per analysis variable,
  traced to its defining SQL line), `MANUSCRIPT_MAP.md` (stage and output for each
  table and figure) and `CODE_LISTS.md` (laboratory item identifiers with their
  v3.1 labels).
- Added `CHANGELOG.md`, `requirements.txt`, `.zenodo.json` and `.gitattributes` at
  the package root.
- Added the delivered figure files (`fig/`, `figs/`) to the archive, which
  previously shipped code only. At B80, Figures 4 and 5 shipped as images with
  their aggregate inputs; B81 moves their plotting into the chain.
- Fixed the data-dictionary generator: after the B71 rename, `py/69` still filtered
  SQL files by names starting with `dlab_` or `e1_`, so it traced no definition
  and left all 39 `defined_in` cells blank. It now matches the stage-numbered names
  and traces all 39 columns.
- `run.bat` now looks for `psql.exe` under the standard PostgreSQL install folders
  (17, 16, 18, 15) when `PSQL` is unset, the same way it already located
  `Rscript.exe`. Without this, a reader whose psql is installed but not on `PATH`
  hit a hard stop at `full`.
- Corrected three documents that named `out/verify_outputs.txt`; stage 87 writes
  `out/87_verify_outputs.txt`.

Verification of this round: clean extract, full chain `== all passed: 75 stage(s) ==`
with exit 0; stage 87 PASS (21 refit rows, 7 checked); stage 89 gate PASS (R 52,
Python 4, SQL 34); `out/refit_primary.csv` sha256 unchanged
(`60E0586F...675E`); `run.bat demo` 13/13; `verify_zip.py` 0 checksum mismatches.
- README now states which figures a rebuild regenerates and which are shipped as
  assembled images.

## B79. Documentation restructured

- README cut from 69,731 to about 15,000 bytes; development narrative archived
  outside the submission package.
- Added `EXPECTED_RESULTS.md`, `DATA_AVAILABILITY.md`, `SECURITY_AND_PRIVACY.md`,
  `CITATION.cff` and `sessionInfo.txt`.
- `PACKAGE_INFO.md` reduced to an inventory; run order lives in `REPRODUCE.md` only.

## B78 and earlier

B78 repaired packaging only: two stages that still read pre-rename output names,
the demo log inside the checksum list, and the missing `.sqlfluff`. Earlier rounds
B46 to B77 covered prose, references, the cover letter, additional-file numbering,
the prerequisite stages 8 and 9, working-directory and locale pinning, launchers
and the offline library. The round-by-round record is kept outside the submission
archive in the author's working copy.

## B86. Manuscript rewrite, no analytical change

Replaced the manuscript file with `ms/Yang_sodium_BMC_Public_Health_B86.md`, updated the citation title and package metadata, and left every analysis stage, table, figure and expected value unchanged. The B86 manuscript shortens the abstract to 349 words, changes the title to the final association wording, and aligns the supplementary and STROBE titles. This round is prose and packaging only; no estimate was recomputed.

## v22 (2026-12-11)
- Added R/91-99 incremental + imitation analyses and R/fig_color/98a-98e color figure scripts; added out/99_* outputs and figs/v22/Fig1-6.png.
- Added docs/FIGURE_NUMBER_MAP_v22.md (current numbering, Okabe-Ito palette, descending-survival KM).
- Author degree corrected MD -> MM in README/PACKAGE_INFO/REPRODUCE.
- ms/ manuscript markdown refreshed to v22 text.
