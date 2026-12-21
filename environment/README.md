# Environment notes

- Python 3.9 or newer with `duckdb==1.5.5` and `pillow==13.0.0` (see `environment/requirements-analysis.txt`).
- R 4.6.1 with the packages listed in `session_info.txt` (platelet) or `sessionInfo.txt` and `renv.lock` (sodium).
- No PostgreSQL server, client, port or password is required. DuckDB reads local Parquet/CSV files in process.
