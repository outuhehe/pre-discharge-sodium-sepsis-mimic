# Change log

The package is frozen against manuscript v32_B86. This file records the packaging
rounds that followed the analysis freeze. No round after B48 changed a script that
produces a manuscript estimate; `out/refit_primary.csv` is the frozen refit output, and
its current sha256 is recorded in `EXPECTED_RESULTS.md`.

## B86.4 Reviewer entry page (2026-12-09)

- Added `FOR_REVIEWERS.md` as the first file a reviewer should open. It separates
  the no-credential path (`run.bat demo`) from the credentialed path
  (`run.bat check` then `run.bat full`), lists the expected outputs and the two
  key hashes, and points to `REPRODUCE.md` for the full checklist.
- `README.md` and `PACKAGE_INFO.md` now point to that page; the file manifest and
  checksum list were refreshed.

## B86.3 R-stage performance pass (2026-12-09)

- Stage 13 now builds `adm_lab` with one `DISTINCT ON (hadm_id, itemid)` pass
  over `work_dlab.lab_hot` instead of a lateral probe per admission and itemid.
  The old and new `adm_lab` (211,550 rows) and `panel` (75,766 rows) tables had
  0 rows on both sides of a two-way `EXCEPT`.
- Stage 63 now builds the design matrix once per imputed dataset and calls
  `glm.fit` on the 180 delta and imputation combinations. The covariance for
  the confidence interval is rebuilt from the QR decomposition, because
  `glm.fit` does not return `cov.unscaled`. The output is byte-identical to the
  pre-change `r52_hb_delta.csv`.
- Isolated timings: stage 13 27.4 to 1.8 s; stage 63 30.5 to 24.3 s.
- Verification: dropped `work_dlab`, `regen_derived` and `work_eicu_na`, then
  one uninterrupted `run.bat full` passed 74 of 74 stages, exit 0, in 8 min 32 s.
  Stage 87 `[PASS]`; stage 89 `[PASS] R 57 / Python 5 / SQL 34`;
  `out/refit_primary.csv` retained sha256
  32B40CDF4453A1E3F5286DB5DCE0A8E795A28DBAE16C8454B43AFA7948784DE1; and
  `out/r52_hb_delta.csv` retained sha256
  BF9C28F96361CE632103958EABDD38150AFCE375D84EA5FE712E6410709F0F98.

## B86.2 SQL performance pass (2026-12-09)

- Stage 10 now builds `work_dlab.lab_hot`, a 20,971,592-row slice of the five
  lab itemids used downstream (50983, 50912, 51222, 51301, 51006), indexed by
  `(hadm_id, itemid, charttime)` and with a partial covering index for 50983.
  The slice also carries `valueuom`.
- Stages 13, 20, 22, 27, 28, 36 and 61 now probe that slice with lateral joins
  or per-admission aggregates. Where a stage needs the first value in a window,
  the lateral scan orders by charttime and specimen_id and stops at one row.
- Stage 22 reads the peak sodium from the hot slice instead of scanning
  `labevents`; stage 28 reads in-hospital sodium from the same slice and filters
  units in place.
- Stage 36 still counts all 50983 records in the database, but reads them from
  the covered partial index instead of scanning `mimiciv_hosp.labevents`.
- Row-level checks before and after the rewrite found 0 differences for the
  affected tables: stage 13 211,550 rows, stage 20 29,642, stage 22 22,026
  (na_peak2) and 18,467 (na_drop2), stage 27 17,930, stage 28 18,467, stage 36
  59,302, stage 61 71,784.
- Verification: dropped `work_dlab`, `regen_derived` and `work_eicu_na`, then one
  uninterrupted `run.bat full` passed 74 of 74 stages, exit 0, in 8 min 56 s
  (previous clean-room 27 min 34 s; the first clean-room after the hot-slice
  rewrite ran in 14 min 40 s). Stage 87 `[PASS]`; stage 89
  `[PASS] R 57 / Python 5 / SQL 34`; `out/refit_primary.csv` retained sha256
  32B40CDF4453A1E3F5286DB5DCE0A8E795A28DBAE16C8454B43AFA7948784DE1.

## B86.1 One-click clean-room pass (2026-12-09)

- Stage 8 now bootstraps `regen_derived.kdigo_stages` from
  `mimiciv_derived.kdigo_stages` when the target is absent, and stage 10 creates
  the `work_dlab` schema before its first table.
- `R/00_run_all.R` and `STAGE_INDEX.csv` now run stage 25 before 23 and stage 35
  before 33, because the exporters read tables those builders create. The run
  order is the controller order, not numeric file order.
- `run.bat` looks for R 4.6.1 under `%LOCALAPPDATA%\R` and `%ProgramFiles%\R`
  before the generic `PATH` hit, and for psql under `%ProgramFiles%\PostgreSQL`
  and `D:\Physionet\postgresql`. A standard install needs neither `RSCRIPT` nor
  `PSQL`.
- Added `cowplot` 1.2.0 to `env/renv.lock`; stage 57 loads it but the lock had
  omitted it. The lock and library now both hold 120 packages.
- `requirements.txt` now names Pillow 13.0.0 as optional for
  `py/58_merge_fig2.py`; the four staged Python scripts still use the standard
  library only.
- Verification: dropped `work_dlab`, `regen_derived` and `work_eicu_na`, then one
  uninterrupted `run.bat full`: `== all passed: 74 stage(s) ==`, exit 0, 27 min
  34 s. `run.bat demo` 13/13; `run.bat check` 120/120 PASS; stage 87 PASS;
  manifest 36 entries, 0 missing, 0 drifted. No manuscript estimate changed.

## B86. Submission package pass

- Added the 136-137 mmol/L row and the complete risk-difference column to Table 3
  (stage 90), merged the eICU flow panel into Figure 2, recoded Figure 4 as a
  Kaplan-Meier plot, and overlaid the sodium histogram on Figure 1.
- Added the RECORD and STROBE checklists and removed duplicated sentences from
  Additional file 1.
- Verification: full chain `== all passed: 74 stage(s) ==`, exit code 0; stage 87
  `[PASS]`; stage 89 `[PASS] R 57 / Python 5 / SQL 34`.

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
