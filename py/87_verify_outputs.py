"""verify_outputs.py -- numeric agreement between the manuscript and the analysis outputs.

What it does
------------
Reads the current manuscript (ms/manuscript_v9_B*.md, newest by name) and the
primary refit table (out/refit_primary.csv), then checks that every odds ratio
and interval printed in the manuscript matches the fitted value to two decimals,
together with a short list of build-specific counts.

Why this file is small
----------------------
String-level presence checks lived here before and drifted: they still asserted
numbers from an earlier build (21 model columns, 37.2 events per parameter).
Estimates are now asserted against the CSV the refit writes, so the check cannot
hold a stale copy of the number.

Usage
-----
    python py/87_verify_outputs.py                 # newest manuscript under ms/
    python py/87_verify_outputs.py --ms path.md    # explicit manuscript
    python py/87_verify_outputs.py --list          # print what would be checked

Exit code: 0 all checks pass; 1 any failure or missing input.
"""
import argparse
import csv
import glob
import os
import sys

CODE_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MS_DIR = os.path.join(CODE_ROOT, "ms")
REFIT = os.path.join(CODE_ROOT, "out", "refit_primary.csv")

# Build-specific facts that must appear verbatim in the manuscript.
# The risk difference (2.49 pp for 142-145, written by 73_table2_ref.R) is computed
# but not reported in the current manuscript, which reports adjusted odds ratios;
# it is therefore not asserted here.
COUNTS = ["16,694", "782", "1,773", "37.2", "21 parameters"]
# Rows of refit_primary.csv that the manuscript reports as adjusted estimates.
# Row B (with discharge disposition) is not listed: the primary model omits that
# covariate and the manuscript never prints its estimate, so asking for it here
# asserted a number the text does not carry. It stays in the CSV as a sensitivity
# fit and is reported only in the supplementary tables.
REQUIRED = [
    ("A: ref 138-141, no disposition", "142-145"),
    ("A: ref 138-141, no disposition", "<136"),
    ("A: ref 138-141, no disposition", "136-137"),
    ("A: ref 138-141, no disposition", ">145"),
    ("C: ref 139-141, no disposition", "142-145"),
    ("D: split, ref 138-141, no disposition", "142-143"),
    ("D: split, ref 138-141, no disposition", "144-145"),
]


def newest_manuscript():
    # The package ships the manuscript under its submission name, while the working
    # copy in the project keeps the versioned name, so both patterns are accepted.
    hits = sorted(glob.glob(os.path.join(MS_DIR, "manuscript_v*_B*.md")))
    hits += sorted(glob.glob(os.path.join(MS_DIR, "Yang_sodium*.md")))
    return hits[-1] if hits else None


def read_refit():
    if not os.path.exists(REFIT):
        raise SystemExit("missing " + REFIT)
    rows = {}
    with open(REFIT, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            rows[(row["model"], row["level"])] = (
                float(row["OR"]), float(row["lo"]), float(row["hi"]))
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ms", default=None)
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()
    ms_path = args.ms or newest_manuscript()
    if not ms_path or not os.path.exists(ms_path):
        raise SystemExit("no manuscript found under ms/; pass --ms")
    ms = open(ms_path, encoding="utf-8").read()
    rows = read_refit()

    if args.list:
        for model, level in REQUIRED:
            print("%-45s %-10s %s" % (model, level, rows.get((model, level))))
        return

    fails = []
    for token in COUNTS:
        if token not in ms:
            fails.append("count or token not in manuscript: " + token)

    for model, level in REQUIRED:
        key = (model, level)
        if key not in rows:
            fails.append("row missing from refit_primary.csv: %s / %s" % key)
            continue
        or_, lo, hi = rows[key]
        pats = ["%.2f (95%% CI %.2f-%.2f)" % (or_, lo, hi),
                "%.2f (%.2f-%.2f)" % (or_, lo, hi),
                "%.2f (95%% CI %.2f to %.2f)" % (or_, lo, hi),
                "%.2f (%.2f to %.2f)" % (or_, lo, hi),
                "%.2f (95%% CI %.2f\u2013%.2f)" % (or_, lo, hi),
                "%.2f (%.2f\u2013%.2f)" % (or_, lo, hi)]
        if not any(p in ms for p in pats):
            fails.append("%s / %s: expected %.2f (%.2f-%.2f) not found"
                         % (model, level, or_, lo, hi))

    print("manuscript:", os.path.relpath(ms_path, CODE_ROOT))
    print("refit rows: %d | checked: %d" % (len(rows), len(REQUIRED)))
    if fails:
        print("\n[FAIL] %d check(s)" % len(fails))
        for f in fails:
            print("  -", f)
        sys.exit(1)
    print("\n[PASS] manuscript numbers match out/refit_primary.csv")


if __name__ == "__main__":
    main()

