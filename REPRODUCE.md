# Reproduction guide (sodium study, DuckDB backend)

## 1. Prerequisites

- Python 3.9+ with duckdb==1.5.5 and pillow==13.0.0: python -m pip install -r environment/requirements-analysis.txt
- R 4.6.1 with the packages in renv.lock and sessionInfo.txt. Restore with renv::restore() if needed.
- Local MIMIC-IV v3.1 and eICU-CRD v2.0 files arranged as described in docs/DATA_SETUP.md.
- No PostgreSQL server, psql, port, password or database creation step is required.

## 2. Prepare the data folder

The runner accepts .parquet, .csv.gz or .csv files under mimiciv_hosp, mimiciv_icu, mimiciv_derived and eicu_crd. Aliases hosp, icu, derived, regen and eicu are also accepted. Required tables are checked before any SQL runs; the runner prints the expected layout when a table is missing.

If your derived tables already use the MIMIC Code Repository schema, point the data folder at them directly. regen_derived.kdigo_stages is mapped automatically to mimiciv_derived/kdigo_stages when no separate regen folder is present.

## 3. Configure paths

Either place the data folder at ./data, or copy run_sodium_config.ini.example to run_sodium_config.ini and set:

    [data]
    dir = /absolute/path/to/data

    [executables]
    rscript = /absolute/path/to/Rscript

Command-line --data-dir and --rscript override the config file. SODIUM_DATA_DIR and RSCRIPT environment variables are also recognized.

## 4. Run

Preflight only:

    python run_sodium_all.py --preflight

Full pipeline with verification:

    python run_sodium_all.py --data-dir /path/to/data --verify

Windows: run_sodium_all.cmd or .\run_sodium_all.ps1. macOS/Linux: bash run_sodium_all.sh.

All stages run in memory in one DuckDB connection so work schemas persist across SQL stages. The runner follows stages.json order. Stage 72 runs before stage 43 because R/43_ext_analyses_b33.R reads out/refit_primary.csv produced by stage 72.

## 5. Options and resume behavior

- --from N and --to N filter by numeric stage id, not list position. To resume from the 43 onward part of a complete run, use --from 43, which also includes stage 72 and all higher-numbered stages.
- --only 43,72,87 runs just the named stages. This is the safest option for a targeted rerun.
- --from 72 after a failed 43 is not equivalent because stages 43-61 are numerically below 72.
- --skip-sql reuses existing out/ exports and runs R/Python stages.
- --skip-verify is for debugging only.

## 6. Outputs and verification

- Row-level and intermediate outputs: out/ (local only).
- Run log: out/run_all.log; per-stage text: out/<script>.txt; summary: out/run_summary.json.
- Verified aggregate CSV copies: results/.
- expected_output/ holds the frozen aggregate checkpoints. The verifier compares every file numerically (relative tolerance 1e-9, row order ignored). A successful run prints VERIFY RESULT: PASS.

Do not compare binary or timestamped logs byte for byte across machines. The expected-output CSV comparison is the release gate.

## 7. Troubleshooting

- PREFLIGHT fails: confirm the data directory contains every required table in docs/DATA_SETUP.md and that duckdb is importable in the selected Python.
- Rscript not found: set rscript in run_sodium_config.ini, pass --rscript, or set RSCRIPT.
- DuckDB SQL error: rerun a single stage with --only <stage> and inspect out/<script>.txt; ensure the path is writable and no output file is open in another program.
- Missing intermediate file: run the full pipeline once, or use --from 43 after stage 42 rather than --from 72. Do not mix outputs from separate partial runs unless the prerequisite stages were completed in the same package folder.
