# Data setup for the DuckDB pipeline

This package reads local Parquet/CSV files with in-process DuckDB. No PostgreSQL server is required.

## Source data

Obtain MIMIC-IV v3.1 and eICU-CRD v2.0 from PhysioNet under the applicable data use agreement. The analysis needs the following tables:

- `mimiciv_hosp`: patients, admissions, labevents, d_labitems
- `mimiciv_icu`: icustays
- `mimiciv_derived`: sepsis3, kdigo_stages, charlson, ventilation, rrt, vasoactive_agent
- `eicu_crd`: patient, diagnosis, lab, apachepatientresult

The six `mimiciv_derived` concepts can be obtained from the MIMIC Code Repository derived concepts or exported from an existing local MIMIC-IV derived schema. The SQL files use the column names of the v3.1 concepts.

## Accepted file formats

For each schema/table pair, place one of these under the data directory:

- `<data-dir>/mimiciv_hosp/<table>.parquet`
- `<data-dir>/mimiciv_hosp/<table>.csv.gz`
- `<data-dir>/mimiciv_hosp/<table>.csv`
- or a folder `<data-dir>/mimiciv_hosp/<table>/*.parquet`

The runner also accepts schema aliases `hosp`, `icu`, `derived`, `regen`, and `eicu`. Flat names such as `mimiciv_hosp.patients.parquet` are accepted too.

`regen_derived.kdigo_stages` is a legacy compatibility name used by some older SQL snippets. If no separate regen file is supplied, the runner maps it to `mimiciv_derived/kdigo_stages`.

## Run

```text
python run_sodium_all.py --data-dir /path/to/local/data --preflight
python run_sodium_all.py --data-dir /path/to/local/data --verify
```

On Windows, edit `run_sodium_config.ini` and run `run_sodium_all.cmd`. On macOS/Linux, run `./run_sodium_all.sh`.

## Privacy

Raw patient-level tables and row-level intermediates stay on the local machine. Do not commit `data/` or `out/` to a public repository. Only aggregate outputs may be shared.
