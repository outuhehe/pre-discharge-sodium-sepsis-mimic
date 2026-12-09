# env/ - environment lock (audit item A-24)

## What is here

| File | Purpose |
|---|---|
| `renv.lock` | exact versions of 119 packages (12 direct dependencies and 107 transitive), R 4.6.1 |
| `package_versions.csv` | the same list as a flat table, with the direct dependencies flagged |
| `check_env.R` | compares the local library with the lock package by package; exits 1 on any mismatch |
| `install_exact.R` | installs missing or version-mismatched packages from the lock (renv first, remotes as fallback) |
| `validate_lock.R` | checks the lock structure against renv's own draft-07 schema |
| `make_renv_lock.R` | regenerates the lock; rerun it after changing dependencies |
| `Dockerfile` | `rocker/r-ver:4.6.1` plus system libraries, `renv::restore()` and a self-check |
| `docker-compose.yml` | the R side plus `postgres:17` on port 5431, matching the connection string in README section 9 |
| `not_installed_deps.txt` | dependencies needed only at compile time, not installed here, therefore left out of the lock |
| `Rprofile_pkg.R` | the profile every launcher sets as `R_PROFILE_USER`: decimal point, C locale, no startup noise |
| `check_ascii.ps1` | fails if a code or documentation file contains a non-ASCII byte |
| `pack_offline_lib.ps1` | writes `env/rlib.zip` from the installed library (author side) |
| `unpack_offline_lib.ps1` | restores `env/rlib` from `env/rlib.zip` on a Windows reader's machine |
| `requirements-dev.txt` | Python tools used to check the package (`pypdf`, `python-docx`), not needed to run it |
| `README.md` | this file |

## Three commands

```bash
Rscript env/check_env.R        # does this machine match the lock
Rscript env/install_exact.R    # if not, install to match
Rscript env/validate_lock.R    # is the lock itself structurally valid
```

## How far this has been verified (2026-12-07, B46 build)

- `renv.lock` was generated from the library actually installed here: `renv` 1.3.1 parses it
  (119 packages, R 4.6.1), and it passes a strict JSON Schema check against renv's own
  `schema/draft-07.renv.lock.schema.json`.
- The versions of all 119 packages match `installed.packages()` one by one; `check_env.R`
  exits 0.
- The 12 direct dependencies agree with the record in `out/r28_pkg_versions.txt` (cmprsk 2.2.12,
  data.table 1.18.6.1, ggplot2 4.0.3, Hmisc 5.3.1, lme4 2.0.6, lmtest 0.9.40, mice 3.20.0,
  pROC 1.19.1, rms 8.2.1, sandwich 3.1.3, survival 3.8.6, tableone 0.13.2).

## What has not been verified (do not cite this as passing)

- `docker build` and `docker compose up` have never been run here: this machine has no Docker.
  The Dockerfile and the compose file follow the standard rocker/r-ver pattern, and the base
  image tag `rocker/r-ver:4.6.1` has to be confirmed as published on the first build elsewhere.
- `renv::restore()` was not executed, because it rewrites the local library and cannot be undone.
  What was done instead is a package-by-package comparison of the lock against the local library,
  which shows the restore target state is already met.
- `RcppArmadillo` is a LinkingTo dependency of one package, was not installed here, and is
  therefore absent from the lock (see `not_installed_deps.txt`). It is needed only when compiling
  from source and does not affect runtime reproducibility.

## MIMIC-IV raw data still has to be obtained separately

The data are neither in this repository nor in the image: PhysioNet's credentialed access does
not permit redistribution. Once the CSVs are in hand, load them into `postgres:17` with the
`\copy` procedure in README section 9, or start an empty database with
`docker compose -f env/docker-compose.yml up -d db` and point `PGPORT` at 5431 to match the
default connection string in `R/*.R`.
