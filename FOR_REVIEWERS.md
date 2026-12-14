# FOR_REVIEWERS.md - start here

This archive is the code package for the pre-discharge sodium analysis in
MIMIC-IV v3.1 and eICU-CRD v2.0. It contains no patient data. The two paths
below depend on whether you have PhysioNet credentials for those databases.

## 1. No PhysioNet credentials

You cannot run the 73-stage full chain. Run the no-data self-test:

```
run.bat demo
```

Expected result: `13 / 13 passed`, exit code 0. This uses synthetic data and
does not read PostgreSQL.

Then inspect these files in the archive:

- `EXPECTED_RESULTS.md`: the headline values and the output file behind each one
- `VERIFICATION_B86.txt`: the clean-room record from the machine that built the package
- `out/refit_primary.csv`: the primary refit output shipped with the archive
- `out/r52_hb_delta.csv`: the haemoglobin delta sensitivity output

## 2. Credentialed databases available

Prerequisites:

- R 4.5 or newer with the 119 packages pinned in `env/renv.lock`
- PostgreSQL 17 client, `psql` available
- MIMIC-IV v3.1 loaded in database `mimic` and eICU-CRD v2.0 loaded in database `eicu`
- the six concept tables listed in `REPRODUCE.md` section 2
- default connection `127.0.0.1:5431`, user `postgres`; set `PGHOST`, `PGPORT`,
  `PGUSER` or `PGPASSWORD` only if your installation differs

Run from the package root:

```
run.bat check
run.bat full
```

Expected:

- `run.bat check`: PASS, 119 / 119 packages present, 0 missing, 0 version mismatch
- `run.bat full`: `== all passed: 73 stage(s) ==`, exit code 0
- `out/87_verify_outputs.txt`: `[PASS] manuscript numbers match out/refit_primary.csv`

On a local PostgreSQL load the full chain takes about 5 to 12 minutes, depending
on disk speed and database cache. The clean-room record is in `VERIFICATION_B86.txt`.

## 3. What to compare

Do not compare logs or manifests byte for byte. Timestamps, absolute paths and
stage times differ between machines. Compare the numbers against
`EXPECTED_RESULTS.md`. The two key checksums are:

- `out/refit_primary.csv`:
  `32B40CDF4453A1E3F5286DB5DCE0A8E795A28DBAE16C8454B43AFA7948784DE1`
- `out/table3_eicu.csv`:
  `C05503A980AD139C037EA9C3BA782889909518E1365EAB352F68A861F2D3043B`

## 4. Full checklist

`REPRODUCE.md` is the detailed reviewer checklist: data prerequisites, software,
run order, tolerances, known boundaries and troubleshooting. `README.md` gives
the package overview and data access routes. `PACKAGE_INFO.md` is the inventory.

Contact: Qi Yang, MM, Department of Critical Care Medicine, Neijiang Hospital of
Traditional Chinese Medicine, Neijiang, Sichuan, China. Email 1451559143@qq.com.
