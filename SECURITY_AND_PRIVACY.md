# Security and privacy

## Included

- SQL cohort definitions and exports, all against credentialed databases
- R analysis, table and figure code
- Python verification, manifest and syntax checks
- Synthetic demo data and code: variable names, types, band edges and factor levels
- Documentation, the statistical analysis plan and aggregate checkpoint values
- Build files: `renv.lock`, `environment/requirements-analysis.txt`, `stages.json`
  and the cross-platform DuckDB launchers

## Excluded

- Raw MIMIC-IV or eICU-CRD tables
- Patient-, admission-, stay-, specimen- or hospital-level exports
- Any `out/` panel, estimate table or log produced from credentialed data
- Credentials, passwords, tokens, connection strings and `.Renviron` files
- The submitted `.docx` and `.pdf`, author forms, reviewer correspondence
- Local hospital material

## Safe use

Every generated file belongs under `out/`, which is excluded from version control
and from the archive. Before releasing a derivative of this package, run a
fixed-string scan for credentials, absolute user paths, patient identifiers and
prohibited data file names, and confirm that no file under `out/` is staged.

The package provides `py/89_check_syntax.py` for structural syntax checks and
keeps code, SQL and build files ASCII-only. The runner reads local Parquet or CSV
files through DuckDB without a database server or stored credentials. Check that
`out/`, `data/` and `results/` are not staged before sharing a derivative.

Identifier column names appear in SQL and R code where clustering, deduplication
or linkage requires them. No identifier values are present in the archive. The
synthetic demo uses invented rows and cannot be linked to any person.

## Contact

Qi Yang, MD, Department of Critical Care Medicine, Neijiang Hospital of
Traditional Chinese Medicine, Neijiang, Sichuan, China. Email 1451559143@qq.com.
