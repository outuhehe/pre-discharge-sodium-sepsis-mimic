# synth/ - a synthetic panel that runs without MIMIC (audit item A-20)

## Why this exists

MIMIC-IV needs credentialed access, so reviewers and readers cannot obtain the raw data.
This synthetic panel is not de-identified real data, and contains no real patient record.
It is a stand-in with the **same structure as the real panel**:

- the column names, types, missingness rates and value ranges all come from the aggregates
  in `out/data_dictionary.csv`, that is, from numbers already published in the paper;
- the association structure is an effect planted in the generator, not fitted to real data.

It answers one question: **on a machine with no database and no raw data, does this R code
run, and does it recover the effect that was planted**. It does not answer a second question:
whether the specific numbers of the paper can be reproduced.

## Files

| File | Purpose |
|---|---|
| `schema.csv` | dtype, role, n, missingness (%), min-p50-max, unit and provenance for the 20 columns |
| `schema_levels.csv` | levels and shares of the three character columns |
| `schema_bands.csv` | shares and overall event rate of the five sodium bands |
| `make_schema.R` | re-exports the three aggregate files above from `out/data_dictionary.csv` and `out/t1_pf.csv` |
| `make_synth_data.R` | `make_synth_panel(n, seed)`, which builds a structured 20-column panel |
| `demo.R` | end-to-end demo: generate, complete-case logistic, MI (m = 20), cluster-robust errors, 13 assertions |
| `out/DEMO_OUTPUT.txt` | full log of the most recent demo, written under the run directory |

## How to run

```bash
Rscript synth/demo.R                  # 12,000 patients by default, seed 20261207
Rscript synth/demo.R --n 8000 --seed 7
```

The script builds a temporary `MIMIC_PROJ` under `tempdir()`, reads none of the real data in
`out/`, and writes nothing to `out/`.

## Result of the most recent run (2026-12-08, out/DEMO_OUTPUT.txt)

12,000 patients, event rate 6.05%, 10,736 complete cases; the planted exposure 142-145 gives
an OR of 1.944 (1.522-2.484), MI gives 1.857 (1.473-2.342, 4.5% below the complete-case
estimate) and the clustered model 1.943 (1.500-2.518); the planted truth is log-OR 0.55
(OR 1.733). All ten assertions pass.

The assertions test whether the code path behaves (row counts, full rank, positive direction,
a confidence interval excluding 1, a point estimate near the planted value, MI close to the
complete-case estimate, unchanged direction after clustering, no NA in the estimates).
They do not test whether the result resembles the paper. The 1.94 in the demo has nothing to
do with the 1.45 of the paper, and the two are not comparable.

## Boundaries

- The synthetic panel does not exercise the SQL layer: the cohort logic in `sql/*.sql` is
  already pinned by the closed counts in `sql/31_dlab_flow.sql` and by the assertions in
  `py/87_verify_outputs.py`, so it does not need a second test through synthetic data.
- It does not exercise the figure scripts either, since the figures depend on the sample sizes
  of the real bands.
- Extending it to the SQL layer would mean building twenty-odd native MIMIC tables, which is
  disproportionate to the benefit, so it is not done.
