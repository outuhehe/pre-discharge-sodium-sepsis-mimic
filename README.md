# Pre-discharge serum sodium and post-discharge mortality among sepsis survivors: a retrospective cohort study in MIMIC-IV and eICU-CRD

Reproducibility package for the analysis of the last serum sodium measured before
hospital discharge and 30-day post-discharge mortality among adults who survived to
discharge after an ICU stay with Sepsis-3 sepsis. The exposure is the sodium value
drawn in the 24 hours before discharge, not a value at ICU discharge. The primary
cohort is drawn from MIMIC-IV v3.1; an eICU-CRD v2.0 panel provides an external
consistency analysis. Everything in this archive is code, documentation and the
manuscript text. No patient data are included, and none can be redistributed under
the PhysioNet data use agreement.

The chain is 74 stages: 34 SQL stages, 34 R stages and 6 Python stages. It rebuilds
the cohort from the credentialed databases, refits the primary and secondary models,
redraws the tables and figures, and then checks every number printed in the
manuscript against the output it came from. A reader who wants the shortest path
from the archive to the headline numbers should open `REPRODUCE.md`; a reader who
wants the acceptance values should open `EXPECTED_RESULTS.md`.

## Manuscript and package record

| Field | Value |
|---|---|
| Manuscript file | `ms/Yang_sodium_BMCID_B86.md` (same text as the submitted `01_Main_manuscript.docx`) |
| Manuscript version | v25.0, revised 2026-12-22; BMC Infectious Diseases Research Article format; complete-case denominators; 10-fold cross-validation and eICU hospital-cluster bootstrap; 30 references, 7 tables, 6 figures, four additional files |
| Manuscript sha256 (md) | `d6219fab5a2cc91efc24d95fc991f6f8d4bc8789332d0252fc0fd01aa27e5d50` |
| Typeset docx / pdf | not shipped here; they live in the submission package and add nothing to reproduction |
| Package version | B86.13, revised 2026-12-22; v25.0 revision adds R/93_eicu_cluster_boot.R (500 hospital-cluster resamples), out/inc_metrics.csv, out/inc_dca.csv and the manuscript markdown rebuilt from v25.0. Prior package record: B86.10, revised 2026-12-22. The v23 pass removed the bootstrap rounds and aligned incremental intervals to DeLong. B86.5 made every chain path package-relative, defaulted `PGGSSENCMODE=disable` in the launchers, documented the `--from` / `--only` resume semantics, regenerated `STAGE_INDEX.csv` and the checksum set over the shipped files, and re-verified the chain on a second Windows machine. Earlier rounds B80-B86 completed the documentation set, moved Figures 4 and 5 into the chain, recoded Figure 4 to the manuscript bands, kept `env/rlib` out of the syntax gate, and fixed the testthat root resolution. |
| Data | none included; MIMIC-IV v3.1 and eICU-CRD v2.0 are reached through PhysioNet credentials |

## What the package reproduces

- the screening cohort and the complete-case analytic set, and their death counts;
- the five-band primary model and the models that change the reference band, add
  discharge disposition, split 142-143 against 144-145, or drop covariates;
- the secondary estimates: crude, multiple imputation, hospital-clustered,
  discharge BUN, same-day deaths, home-only discharge, haemoglobin delta;
- the eICU-CRD consistency panel;
- Tables 1 to 3 and Figures 1 to 6, each drawn by a numbered stage;
- Figure 4 (stage 64) draws unadjusted Kaplan-Meier cumulative mortality curves
  by sodium band from `out/na_hosp.csv`, with the log-rank test and numbers at
  risk; Figure 5 (stage 65) draws the sensitivity forest from
  `docs/FIG5_SENSITIVITY_ROWS.csv`, the twelve display rows transcribed from the
  sensitivity outputs;
- the manuscript number check: stage 87 reads the manuscript text and fails if a
  printed odds ratio does not match the matching row of `out/refit_primary.csv`.

Estimates are reproduced from the credentialed source data. The synthetic demo
reproduces the plumbing, not the estimates; the distinction is stated in section
"What this package does not claim".

## Repository structure

```
sql/        cohort construction and exports; dlab_* for MIMIC-IV, e1_* for eICU
R/          analysis, tables, figures, sensitivity and multiple imputation;
            00_config.R holds paths and definitions, 00_run_all.R is the controller
py/         data dictionary, output verification, manifest, syntax check,
            and the two colour-figure helpers
synth/      synthetic end-to-end demo, no credentialed data needed
env/        renv.lock, package versions, ASCII check, Dockerfile, offline library
tests/      testthat checks on the panel builder
ms/         manuscript markdown under the submission name, for stage 87
docs/       variable dictionary, manuscript-to-code map, laboratory code lists,
            and the Figure 5 display rows
data/       a note only: no patient data are shipped; out/ is created at run time
fig/        runtime directory: Figures 1 to 3 as PNG and PDF, written by stages
            57, 58 and 83; not shipped
figs/       runtime directory for Figures 4 and 5 (stages 64 and 65); the shipped
            figs/v22/ holds the delivered colour Figures 1 to 6 as PNG
figs_supp/  supplementary Figures S1 and S2 as PNG and PDF
color/      runtime directory for the colour stages 981-987; not shipped

README.md              this file: overview, requirements, data access, run summary
REPRODUCE.md           reviewer checklist: prerequisites, run order, tolerances
EXPECTED_RESULTS.md    aggregate checkpoints to compare against a rebuild
PACKAGE_INFO.md        inventory of the archive, exclusions and traceability
SAP.md                 statistical analysis plan fixed before the models were fitted
CHANGELOG.md           packaging rounds after the analysis freeze
STAGE_INDEX.csv        stage, kind, script and database for all 74 stages
CODE_MANIFEST.csv      per-file bytes and sha256 for every shipped file
SHA256SUMS.txt         checksum list, sha256sum -c compatible
DATA_AVAILABILITY.md   database access conditions
SECURITY_AND_PRIVACY.md what is included, what is excluded, and safe-use rules
CITATION.cff           citation metadata for the code
.zenodo.json           deposit metadata for a Zenodo archive
.gitignore             ignore rules for a public repository copy
sodium_sepsis_mimic.Rproj  RStudio project file, opens the package root
sessionInfo.txt        R session of record, with package versions
requirements.txt       Python requirement statement (standard library only)
docs/README.md         index of the documentation folder
docs/DATA_DICTIONARY.csv   one row per analysis variable, traced to its SQL line
docs/MANUSCRIPT_MAP.md     which stage produces each table and figure
docs/CODE_LISTS.md         laboratory item identifiers and their v3.1 labels
docs/FIG5_SENSITIVITY_ROWS.csv  display rows for Figure 5, read by stage 65
```

The leading number in each script name is its stage number. Stage numbers are
labels, not an execution order to be typed by hand: `R/00_run_all.R` holds the
order, `STAGE_INDEX.csv` repeats it as a table, and the launchers call the
controller. Two stages sit outside that order by design: stage 8 and stage 9 are
prerequisite checks that run first, and stage 61 is a SQL stage that runs between R
stages because it counts measurements from panels those stages have written.

## Requirements

| Component | Version | Notes |
|---|---|---|
| R | 4.6.1 | 119 packages pinned in `env/renv.lock`; `sessionInfo.txt` records the session of record |
| PostgreSQL | 17 | client `psql` on `PATH`, or set `PSQL` to its full path |
| Python | 3.9 or newer | standard library only for all seven `py/*.py` scripts |
| LibreOffice | any | optional, only to rebuild the PDF from the docx |

Direct R dependencies are `cmprsk`, `data.table`, `ggplot2`, `Hmisc`, `lme4`,
`lmtest`, `mice`, `pROC`, `rms`, `sandwich`, `survival` and `tableone`. The lock
file pins the exact versions used for the frozen run (R 4.6.1). R 4.5.1 also
completes the chain: the cross-machine verification of 2026-12-14 ran on it and
passed all 73 stages (B86.5 verification), with harmless "built under" warnings from packages compiled
against a newer R. Windows readers can run without network by unpacking
`env/rlib.zip` and using `run.bat offline`. Linux and macOS readers restore packages
with `renv::restore()` against `env/renv.lock`, or use `env/Dockerfile`; the Docker
image has not been built or tested anywhere, so it is provided as a starting point
rather than as a verified path.

Disk and time: the two source databases need roughly 180 GB on disk; a full run
takes about 6 minutes once the data are loaded. The demo takes about 5 seconds.

## Data access

MIMIC-IV v3.1. Johnson A, Bulgarelli L, Pollard T, Gow B, Moody B, Horng S,
Celi LA, Mark R. MIMIC-IV (version 3.1). PhysioNet, 2024. DOI 10.13026/kpb9-mt58.

eICU Collaborative Research Database v2.0. Pollard T, Johnson A, Raffa J,
Celi LA, Badawi O, Mark R. eICU-CRD (version 2.0). PhysioNet, 2019.
DOI 10.13026/C2WM1R.

Both databases require PhysioNet credentialing and a signed data use agreement.
Neither is redistributed here. The package reads these schema names literally:
`mimiciv_hosp`, `mimiciv_icu`, `mimiciv_derived` and `regen_derived` in the `mimic`
database, and `eicu_crd` in the `eicu` database. Readers whose data live under
other names can create the package names as views with `sql/x_compat_views.sql`;
`REPRODUCE.md` section 5 gives the command.

Version fingerprints of the local load, so that a reader can confirm the same
release was used:

| Relation | Rows |
|---|---|
| `mimiciv_hosp.patients` | 364,627 |
| `mimiciv_hosp.admissions` | 546,028 |
| `mimiciv_icu.icustays` | 94,458 |
| `eicu_crd.patient` | 200,859 |

### Derived concept tables

Six concept tables are taken from the MIMIC Code Repository rather than written
here: `sepsis3`, `kdigo_stages`, `charlson`, `ventilation`, `rrt` and
`vasoactive_agent`. They were generated at commit
`303d26c623dcc9c49cc0f204468d4acc2f063797`, and they must sit in
`mimiciv_derived`. `kdigo_stages` must also exist in `regen_derived`, because
stages 37 and 38 read that schema name; `REPRODUCE.md` section 2 gives the two
statements that create it.

The tables were checked against that commit by regenerating them and comparing row
by row. `sepsis3`, `vasoactive_agent` and `rrt` are identical; `charlson` differs
in one row that is not in the analytic cohort; `ventilation` differs for 72 of
20,599 stays (0.35%) inside the cohort; `kdigo_stages` differs for 12,549 of
5,099,899 rows, all in one branch of the creatinine rule. Within the cohort that
moves the maximum AKI stage for 322 stays and moves 233 across the stage 2 line.
The stored copy is what the manuscript uses; the rebuilt copy gives 1.22
(0.81-1.84) for 142-145 mmol/L at AKI stage 0-1 and 1.53 (1.16-2.02) at stage 2-3,
against 1.09 (0.75-1.58) and 1.68 (1.30-2.18) on the stored copy. Both are
reported in the supplement, and `PACKAGE_INFO.md` carries the full comparison
table.

SQL was sped up on 2026-12-14 (B86.6) by materializing one labevents slice per run; definitions and frozen outputs are unchanged (2.24x faster on the second machine).

The manuscript citation of this archive was switched on 2026-12-14 (B86.7) to the Zenodo concept DOI 10.5281/zenodo.24993186, which always resolves to the latest version; the Chinese counterpart carries the same archive sentence.

## Running the package

| Mode | Needs | Does |
|---|---|---|
| `run.bat demo` or `bash run.sh demo` | R only | synthetic end-to-end self-test, 13 assertions, about 5 seconds |
| `run.bat check` | R only | compares the local library with `env/renv.lock` |
| `run.bat full` | psql, MIMIC-IV v3.1 and eICU-CRD v2.0 | all 74 stages, about 6 minutes |
| `run.bat skipdb` | the panels already under `out/` | R and Python stages only |
| `run.bat offline` | the unpacked library under `env/rlib` | `skipdb` with the bundled library |
| `run.bat dry`, `run.bat list` | R only | print the commands, or list the stages |

A first-time reader should run `demo`, then `check`, then `full`. The demo needs no
data and no network, and it is the quickest way to see whether R and the package
paths work. The unit tests run separately with `Rscript tests/testthat.R` from the
package root and cover the panel builder; they need the same packages as the chain.
`full` stops at the first failing stage and prints the last six lines of its log;
after fixing the cause, resume with `run.bat full --from <stage>`. `--from` and
`--to` filter by numeric stage id, not by run position, so a high `--from` skips
the low-numbered closing stages 87-90; name them with `--only 87,90,88,89` instead.

Connection settings are read from `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD` and
`PSQL`, with defaults `127.0.0.1`, `5431`, `postgres`, `postgres` and `psql`. Both
launchers also default `PGGSSENCMODE=disable` (override it before calling if your
site needs GSS): on some Windows hosts the libpq GSS negotiation otherwise hangs
the connection without an error message. Both launchers change to the package root
before starting, pin `LC_ALL=C` and load `env/Rprofile_pkg.R`, because the SQL
stages write relative paths (`out/...`) and the manuscript check compares decimal
strings. Every stage logs to `out/run_all.log` and writes its console text to
`out/<script name>.txt`. `REPRODUCE.md` sections 2 to 5 cover the prerequisites,
the schema adapter and the troubleshooting table.

## What a correct run produces

A full run ends with:

```
== all passed: 74 stage(s) ==
run.bat exit code: 0
```

and `out/87_verify_outputs.txt` ends with
`[PASS] manuscript numbers match out/refit_primary.csv`.

Headline acceptance values, taken from the scripts rather than from a separate
calculation:

| Quantity | Value | Source |
|---|---|---|
| Screening cohort / deaths | 18,467 / 847 | `out/t48_table1_ref.md` |
| Complete-case analytic set / deaths | 16,694 / 782 | `out/refit_primary.csv` |
| Band 142-145 mmol/L, adjusted, reference 138-141 | 1.45 (1.17-1.79) | `out/refit_primary.csv` model A |
| Band >145 mmol/L | 3.30 (2.47-4.40) | same |
| Band <136 mmol/L | 1.78 (1.46-2.17) | same |
| Multiple imputation, exposure band | 1.49 (1.22-1.82) | `out/74_mi_ref.txt` |
| eICU, 136-137 under 138-141 | 0.89 (0.60-1.33) | `out/r75_eicu_ref138.txt` |
| eICU, 142-145 under 138-141 | 1.37 (1.06-1.77) | same |

`EXPECTED_RESULTS.md` lists the full checkpoint table, the models behind each
value and the tolerance rules. `out/refit_primary.csv` has sha256
`32B40CDF4453A1E3F5286DB5DCE0A8E795A28DBAE16C8454B43AFA7948784DE1` on the frozen
run. Do not compare the output files byte for byte: logs, manifests and the two
diagnostic lines legitimately differ on another machine, and `REPRODUCE.md`
section 6 names them.

## Verification performed

The package was run in a clean extract on a Windows 11 machine with R 4.6.1 and
PostgreSQL 17, against a local MIMIC-IV v3.1 and eICU-CRD v2.0 load:

- `run.bat full`: 74 of 74 stages passed, exit code 0;
- `run.bat demo`: 13 of 13 assertions passed;
- `sha256sum -c SHA256SUMS.txt`: 0 mismatches on the freshly extracted archive,
  before any stage runs. A run rewrites some delivered figures; PDF and PNG files
  carry device timestamps, so their bytes and hashes will differ afterwards;
- stage 87: `[PASS] manuscript numbers match out/refit_primary.csv`;
- stage 89: `[PASS] R 48 / Python 7 / SQL 35`;
- stages 64 and 65 rewrote `figs/fig4_km_mortality.png` and
  `figs/fig5_sensitivity_forest.png` in place;
- `out/refit_primary.csv` retained the sha256 above after the run.

A second machine (Windows, R 4.5.1, portable PostgreSQL 17 on port 5431, a
read-only study role with session-level write override) re-ran the full chain on
2026-12-14 after the B86.5 path fixes: 73 of 73 stages exit 0, stage 87 `[PASS]`,
and `out/99_imitate.txt`, `out/refit_primary.csv`, the incremental DeLong intervals
and the eICU odds ratios matched the author-machine values row for row. That run
needed two site-specific grants (work-schema ownership and `regen_derived` read)
which are site configuration, not package defects; REPRODUCE.md section 2 lists
them. Linux and macOS runs remain untested. The Docker image and the offline
library were prepared but not exercised on a machine that lacks the locked
packages, so neither is claimed as verified.

## What this package does not claim

- **Estimates on synthetic data.** The demo runs the model code on a synthetic
  panel to check paths, column names and the assertion harness. It does not
  reproduce the published estimates and is not meant to.
- **Independence from the concept-table commit.** The derived tables are inputs,
  and their build affects the AKI subgroup. The size of that dependence is
  quantified above rather than assumed away.
- **A universal environment.** Paths, locale and library versions are pinned for
  the recorded environment. A reader on another R version should expect warnings
  and small formatting differences, not different estimates.
- **Redistribution.** No patient-level row, export or panel is included. Running
  the chain produces such files locally, and they must not be committed or
  redistributed.

## Documentation map

| Document | Read it for |
|---|---|
| `README.md` | the overview, requirements, data access and run summary |
| `REPRODUCE.md` | prerequisites, exact run order, what will differ, troubleshooting |
| `EXPECTED_RESULTS.md` | checkpoint values and tolerances for a rebuild |
| `PACKAGE_INFO.md` | what is in the archive, what is excluded, traceability |
| `SAP.md` | the analysis plan fixed before the models were fitted |
| `CHANGELOG.md` | packaging rounds after the analysis freeze |
| `docs/DATA_DICTIONARY.csv` | one row per analysis variable, with its defining SQL line |
| `docs/MANUSCRIPT_MAP.md` | which stage produces each table and figure |
| `docs/CODE_LISTS.md` | laboratory item identifiers and their v3.1 labels |
| `STAGE_INDEX.csv` | the 74 stages as a table |
| `CODE_MANIFEST.csv` | one row per shipped file: bytes and sha256 |
| `SHA256SUMS.txt` | the checksum list used by `sha256sum -c` |
| `DATA_AVAILABILITY.md` | database access and redistribution rules |
| `SECURITY_AND_PRIVACY.md` | included and excluded material, safe-use rules |
| `CITATION.cff` | how to cite the code |
| `sessionInfo.txt` | the R session and package versions of record |

## Ethics and data use

MIMIC-IV was approved for research release by the Institutional Review Board of
Beth Israel Deaconess Medical Center with a waiver of informed consent; eICU-CRD
was released under equivalent agreements from its contributing institutions. Both
are used under PhysioNet data use agreements. The analyses use de-identified
data only. The package contains no protected health information, no credentials
and no absolute user paths.

## Citation and license

Citation metadata are in `CITATION.cff`; cite the article and this archive. The
code is released under the MIT License (see `LICENSE`). The source databases
remain subject to their original PhysioNet data use agreements and are not
covered by that license.

## Contact

Qi Yang, MM, Department of Critical Care Medicine, Neijiang Hospital of
Traditional Chinese Medicine, Neijiang, Sichuan, China. Email 1451559143@qq.com.
ORCID 0009-0003-2655-8483.

## Version history

This archive is B86.13. The B86.13 round rebuilt the manuscript markdown for v25.0, added the eICU hospital-cluster bootstrap stage and refreshed checksums. The B86.10 round synchronized the journal name, title, ORCID and manuscript text for BMC Infectious Diseases; no analysis script or output changed. Rounds B46 to B78 changed prose, references, the cover
letter, the additional-file numbering, the launchers, the offline library and
packaging; no manuscript estimate changed after B48. B79 restructured the documentation into
a short README plus single-purpose companions. B80 completed the documentation set
(a `docs/` folder, `CHANGELOG.md`, `requirements.txt`, `.zenodo.json`,
`.gitattributes`), added the delivered figure files to the archive, and fixed the
data-dictionary generator so it traces the stage-numbered SQL names. B81 moved
Figures 4 and 5 into the chain as stages 64 and 65. B82 added the repository shell
(`.gitignore`, an RStudio project file), a `data/` note and corrected the citation
version. B83 recoded Figure 4 to the manuscript primary bands (`136-137`,
`138-141` reference), kept an unpacked `env/rlib` out of the syntax gate,
re-included `docs/*.csv` in the repository rules and set the `run.sh` execute bit.
B84 extended the same `env/rlib` exclusion to the ASCII check. B85 fixed the
testthat root resolution so the test suite runs from a fresh checkout as
documented. The v23 pass (2026-12-11) removed the bootstrap rounds and switched
incremental intervals to DeLong tests. B86.5 (2026-12-14) made every chain path
package-relative, refreshed the documentation to the 73-stage chain and re-verified
on a second machine. The primary model and `out/refit_primary.csv` are unchanged.
`CHANGELOG.md` records B78 to B86.5; the earlier round-by-round record is kept
outside the submission archive in the author's working copy.