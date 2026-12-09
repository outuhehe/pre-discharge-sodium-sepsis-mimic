#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""make_data_dictionary.py -- F-12: a per-variable data dictionary, measured on the exports and traced back to its definition.

Usage: python py/69_make_data_dictionary.py
Output: out/data_dictionary.csv (written row by row with csv.DictWriter; make_manifest reads this file to attribute producers)

Columns:
  table, variable, dtype, n, missing_pct, min, p50, max   <- measured from out/*.csv, never typed by hand
  defined_in                                              <- sql or R file:line where the column is defined (traced)
  itemid_on_line                                          <- a 5-digit itemid on that definition line, if any
  unit                                                    <- filled only where the manuscript or the SQL states a unit; otherwise blank
The rule is "record what can be traced, leave blank what cannot": no itemid or unit is filled from background knowledge. Blank cells are described in README section 7.
"""
import csv
import os
import re
import statistics
from collections import Counter

PROJ = os.environ.get("MIMIC_PROJ") or os.path.dirname(
    os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(PROJ, "out")
DEST = os.path.join(OUT, "data_dictionary.csv")

TABLES = ["t1_pf.csv", "t1_pa.csv"]

# Fill only columns whose unit is stated in the manuscript or the SQL; leave the rest blank rather than guessing
UNIT = {
    "na": "mmol/L", "bun": "mg/dL", "cr": "mg/dL", "hb": "g/dL",
    "wbc": "K/uL", "plt": "K/uL", "lactate": "mmol/L", "bicarb": "mmol/L",
    "chloride": "mmol/L", "potassium": "mmol/L", "glucose": "mg/dL",
    "age": "years", "los_hosp": "days", "weight_kg": "kg",
}

ITEMID = re.compile(r"\b(5\d{4})\b")

# F-24: variable -> the term the manuscript actually uses. Only spellings that occur verbatim in this build are recorded;
# columns the manuscript never mentions stay blank rather than being paraphrased from the variable name.
TERM = {
    "na": "discharge serum sodium",
    "cr": "discharge creatinine",
    "hb": "discharge haemoglobin",
    "bun": "blood urea nitrogen",
    "anchor_age": "age",
    "gender_m": "sex",
    "charlson": "Charlson comorbidity index",
    "sofa_max": "maximum SOFA score",
    "vent_invasive": "invasive mechanical ventilation",
    "vent_noninvasive": "non-invasive ventilation",
    "rrt_any": "renal replacement therapy",
    "careunit_grp": "type of ICU",
    "los_hosp": "length of hospital stay",
    "is_home": "discharge disposition",
    "death30": "death within 30 days after discharge",
    "readm30": "readmission within 30 days",
}


def sql_lines():
    out = []
    d = os.path.join(PROJ, "sql")
    if not os.path.isdir(d):
        return out
    for n in sorted(os.listdir(d)):
        if n.endswith(".sql") and ("dlab_" in n or "e1_" in n):
            with open(os.path.join(d, n), encoding="utf-8", errors="replace") as f:
                for i, ln in enumerate(f, 1):
                    out.append(("sql/" + n, i, ln.rstrip("\n")))
    return out


def define_of(var, lines):
    """Prefer the line defining AS <var>; otherwise the first line that mentions the word"""
    pat_as = re.compile(r"\bAS\s+%s\b" % re.escape(var), re.I)
    pat_word = re.compile(r"\b%s\b" % re.escape(var))
    fallback = None
    for f, i, ln in lines:
        if ln.lstrip().startswith("--"):
            continue
        if pat_as.search(ln):
            return f, i, ln
        if fallback is None and pat_word.search(ln):
            fallback = (f, i, ln)
    return fallback if fallback else ("", "", "")


def stats(values):
    nums = []
    for v in values:
        if v in ("", "NA", "NaN", "None"):
            continue
        try:
            nums.append(float(v))
        except ValueError:
            nums = None
            break
    n = len(values)
    if nums is None:
        return n, "", "", "", ""
    nonmiss = len(nums)
    if not nonmiss:
        return n, "", "", "", ""
    return n, round(min(nums), 4), round(statistics.median(nums), 4), round(max(nums), 4), nonmiss


def main():
    lines = sql_lines()
    rows = []
    for t in TABLES:
        p = os.path.join(OUT, t)
        if not os.path.isfile(p):
            print("skipped (does not exist)", t)
            continue
        with open(p, encoding="utf-8", errors="replace", newline="") as f:
            rd = list(csv.reader(f))
        header, body = rd[0], rd[1:]
        for j, var in enumerate(header):
            col = [(r[j] if j < len(r) else "") for r in body]
            if var.endswith("_id"):  # identifier, no distribution statistics
                n, mn, med, mx, nonmiss = len(col), "", "", "", ""
            else:
                n, mn, med, mx, nonmiss = stats(col)
            types = Counter()
            for v in col:
                if v == "":
                    types["missing"] += 1
                elif re.fullmatch(r"-?\d+", v):
                    types["int"] += 1
                elif re.fullmatch(r"-?\d*\.\d+", v):
                    types["float"] += 1
                else:
                    types["str"] += 1
            dtype = types.most_common(1)[0][0]
            f, i, ln = define_of(var, lines)
            item = ""
            if ln:
                m = ITEMID.search(ln)
                item = m.group(1) if m else ""
            miss_pct = "" if not n else round(100.0 * types["missing"] / n, 2)
            rows.append({
                "table": t.replace(".csv", ""),
                "variable": var,
                "term": TERM.get(var, ""),
                "dtype": dtype,
                "n": n,
                "missing_pct": miss_pct,
                "min": mn,
                "p50": med,
                "max": mx,
                "unit": UNIT.get(var, ""),
                "defined_in": ("%s:%d" % (f, i)) if f else "",
                "itemid_on_line": item,
            })
    with open(DEST, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)
    no_def = sum(1 for r in rows if not r["defined_in"])
    no_unit = sum(1 for r in rows if not r["unit"])
    print("dictionary: %d columns (%s) -> out/data_dictionary.csv" % (len(rows), " + ".join(TABLES)))
    print("definition not found for %d columns; unit left blank for %d columns" % (no_def, no_unit))


if __name__ == "__main__":
    main()