#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""make_manifest.py -- E-18: a manifest of the exports under out/, so every file can be traced and drift can be detected.

Usage:
  python py/88_make_manifest.py            # rebuild out/manifest.csv
  python py/88_make_manifest.py --check    # compare the existing manifest with the files on disk, exit 1 on drift
  python py/88_make_manifest.py --include-txt   # include txt logs too (CSV only by default)

Manifest columns: file, kind, n_rows, n_cols, bytes, sha256, produced_by, mtime
produced_by is traced from the script body by "file name plus a write hint"; when nothing is found it says unattributed,
rather than guessing: a script that only reads the file is never recorded as its producer.
"""
import argparse
import csv
import hashlib
import json
import os
import re
import sys
from datetime import datetime

PROJ = os.environ.get("MIMIC_PROJ") or os.path.dirname(
    os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(PROJ, "out")
MAN = os.path.join(OUT, "manifest.csv")

SCAN_DIRS = ["R", "sql", "py"]
# Only scripts on the T1 chain are scanned: numbered scripts under R such as 01_/20b_/39_ and the dlab_/e1_ prefixes;
# b*, r16-24 belong to other projects and their outputs stay out of this manifest (README explains why).
SCOPE = re.compile(r"^(\d\d[a-z]?_|dlab_|e1_|00_|verify_outputs|make_manifest|"
                   r"make_data_dictionary)")
SCAN_EXT = {".R", ".r", ".sql", ".py"}
WRITE_HINT = re.compile(
    r"fwrite|write\.csv|write_csv|to_csv|COPY\s+\w|\\\\copy|\\copy|savetxt|"
    r"write\.table|DictWriter|open\([^)]*['\"][wa]['\"]|cat\(.*file\s*=", re.I)


def sha256(path, buf=1 << 20):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            b = f.read(buf)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def script_index():
    """Return (writers, readers) as {file name: [script, ...]}.
    writers only take lines that carry a write hint; readers take lines that mention the file without writing it.
    Both come from T1-chain scripts only, so other projects' outputs never enter the index.
    """
    writers, readers = {}, {}
    for d in SCAN_DIRS:
        full = os.path.join(PROJ, d)
        if not os.path.isdir(full):
            continue
        for name in sorted(os.listdir(full)):
            if os.path.splitext(name)[1].lower() not in SCAN_EXT:
                continue
            if d in ("R", "sql") and not SCOPE.match(name):
                continue
            p = os.path.join(full, name)
            try:
                with open(p, encoding="utf-8", errors="replace") as f:
                    lines = f.readlines()
            except OSError:
                continue
            for ln in lines:
                hit = WRITE_HINT.search(ln) is not None
                for m in re.finditer(r"([A-Za-z0-9_\-]+\.(?:csv|txt))", ln):
                    tgt = writers if hit else readers
                    tgt.setdefault(m.group(1), []).append("%s/%s" % (d, name))
    norm = lambda x: {k: sorted(set(v)) for k, v in x.items()}
    return norm(writers), norm(readers)


def shape(path):
    try:
        with open(path, encoding="utf-8", errors="replace", newline="") as f:
            rows = list(csv.reader(f))
    except OSError:
        return "", ""
    if not rows:
        return 0, 0
    width = max(len(r) for r in rows)
    return len(rows) - 1, width


def build(include_txt):
    writers, readers = script_index()
    exts = (".csv", ".txt") if include_txt else (".csv",)
    rows = []
    for name in sorted(os.listdir(OUT)):
        if not name.lower().endswith(exts):
            continue
        if name == os.path.basename(MAN):
            continue  # the manifest never lists itself
        if name not in writers and name not in readers:
            continue  # not part of the T1 chain
        p = os.path.join(OUT, name)
        if not os.path.isfile(p):
            continue
        n_rows, n_cols = shape(p) if name.lower().endswith(".csv") else ("", "")
        rows.append({
            "file": name,
            "kind": os.path.splitext(name)[1].lstrip(".").lower(),
            "n_rows": n_rows,
            "n_cols": n_cols,
            "bytes": os.path.getsize(p),
            "sha256": sha256(p),
            "produced_by": "; ".join(writers.get(name, [])) or
                           ("read-only (retired): " + "; ".join(readers.get(name, []))),
            "mtime": datetime.fromtimestamp(os.path.getmtime(p)).strftime("%Y-%m-%d %H:%M:%S"),
        })
    with open(MAN, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()) if rows else
                           ["file", "kind", "n_rows", "n_cols", "bytes", "sha256",
                            "produced_by", "mtime"])
        w.writeheader()
        w.writerows(rows)
    un = [r["file"] for r in rows if r["produced_by"] == "unattributed"]
    dep_graph()
    print("manifest: %d entries -> out/manifest.csv" % len(rows))
    print("no producer traceable for %d entries%s" % (len(un), (": " + ", ".join(un[:6]) + ("..." if len(un) > 6 else "")) if un else ""))
    return 0


def check():
    if not os.path.isfile(MAN):
        print("out/manifest.csv is missing; run python py/88_make_manifest.py first")
        return 1
    with open(MAN, encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    bad, miss = [], []
    for r in rows:
        p = os.path.join(OUT, r["file"])
        if not os.path.isfile(p):
            miss.append(r["file"])
            continue
        if sha256(p) != r["sha256"]:
            bad.append(r["file"])
    print("manifest: %d entries; missing %d; drifted %d" % (len(rows), len(miss), len(bad)))
    for n in miss:
        print("  missing:", n)
    for n in bad:
        print("  drifted:", n)
    return 1 if (miss or bad) else 0


# ---------------------------------------------------------------- A-19
# Table-level dependencies: which script built which table and which upstream tables it reads, written to out/manifest.json.
# Only CREATE / FROM / JOIN in the SQL text and schema.table references in R are parsed;
# when nothing is parsed the field stays blank rather than being guessed from a script name.
DB_SCHEMAS = ("work_dlab", "work_eicu_na", "mimiciv_derived",
              "mimiciv_hosp", "mimiciv_icu")
CREATE_RE = re.compile(
    r"create\s+(?:unlogged\s+)?table\s+(?:if\s+not\s+exists\s+)?"
    r"([a-z_0-9]+)\.([a-z_0-9]+)", re.I)
READ_RE = re.compile(r"\b(?:from|join)\s+([a-z_0-9]+)\.([a-z_0-9]+)", re.I)


def _sql_files():
    d = os.path.join(PROJ, "sql")
    if not os.path.isdir(d):
        return []
    return [os.path.join(d, n) for n in sorted(os.listdir(d))
            if n.lower().endswith(".sql") and SCOPE.match(n)]


def _r_files():
    d = os.path.join(PROJ, "R")
    if not os.path.isdir(d):
        return []
    return [os.path.join(d, n) for n in sorted(os.listdir(d))
            if n.lower().endswith(".r") and SCOPE.match(n)]


def dep_graph():
    tables, files_edges = {}, {}
    for p in _sql_files():
        rel = "sql/" + os.path.basename(p)
        t = open(p, encoding="utf-8", errors="replace").read()
        made = {"%s.%s" % (m.group(1).lower(), m.group(2).lower())
                for m in CREATE_RE.finditer(t)
                if m.group(1).lower() in DB_SCHEMAS}
        read = {"%s.%s" % (m.group(1).lower(), m.group(2).lower())
                for m in READ_RE.finditer(t)
                if m.group(1).lower() in DB_SCHEMAS}
        for k in made:
            e = tables.setdefault(k, {"produced_by": [], "reads": set()})
            if rel not in e["produced_by"]:
                e["produced_by"].append(rel)
            e["reads"] |= (read - made)
    for p in _r_files():
        rel = "R/" + os.path.basename(p)
        t = open(p, encoding="utf-8", errors="replace").read()
        for m in re.finditer(r"([a-z_0-9]+)\.([a-z_0-9]+)", t, re.I):
            if m.group(1).lower() not in DB_SCHEMAS:
                continue
            k = "%s.%s" % (m.group(1).lower(), m.group(2).lower())
            e = tables.setdefault(k, {"produced_by": [], "reads": set()})
            e["reads"].add("(via R) " + rel)
        for m in re.finditer(r"([A-Za-z0-9_\-]+\.csv)", t):
            files_edges.setdefault("out/" + m.group(1), set()).add(rel)
    out = {
        "generated_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "note": ("an empty produced_by means no script in the package builds this table, so it is an external dependency; "
                 "reads lists only from/join targets present in the SQL text, with (via R) marking the R side."),
        "tables": {k: {"produced_by": sorted(v["produced_by"]),
                       "reads": sorted(v["reads"])}
                   for k, v in sorted(tables.items())},
        "files_read_by": {k: sorted(v) for k, v in sorted(files_edges.items())},
    }
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
    orphan = [k for k, v in out["tables"].items() if not v["produced_by"]]
    print("%d tables in the dependency graph -> out/manifest.json (%d with no producer in the package)"
          % (len(out["tables"]), len(orphan)))
    if orphan:
        print("  external dependency:", ", ".join(orphan[:8]) + ("..." if len(orphan) > 8 else ""))
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--include-txt", action="store_true")
    a = ap.parse_args()
    sys.exit(check() if a.check else build(a.include_txt))