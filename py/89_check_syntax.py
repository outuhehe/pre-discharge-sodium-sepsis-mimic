# -*- coding: utf-8 -*-
"""A-16 syntax gate: runs the R / Python / SQL syntax checks in one pass.

Usage:   python py/89_check_syntax.py [project root]
Exit: 0 all files pass; 1 at least one file fails.

Checks
  R      every .R file is parsed with parse() (a syntax error fails); one Rscript process handles the batch.
         The checker itself is written to a temporary .R file and run, so multi-line code never has to fit in -e quotes.
  Python every .py file is compiled with py_compile (never executed).
  SQL    every .sql file gets two structural checks: parentheses balance; the last statement ends with a semicolon.
         Comments, single and double quoted text, and $$ blocks are stripped before checking.
         Files ending with a psql meta-command (\\copy, \\echo and the like) are exempt from the semicolon rule.
         When sqlfluff is installed these structural checks are followed by a lint pass under
         .sqlfluff (AM04/AL05/RF02/LT12 only) whose report goes to out/sql_lint.txt; lint findings
         never fail this gate. The two AKI re-export scripts (`*_b33_*.sql`) are excluded because
         their definitions are copied from the concept build. A linter that cannot start, for
         example one without a dialect, does fail the gate.
"""
import os
import re
import subprocess
import sys
import tempfile
import py_compile
import glob

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.getcwd()
fails = []


def rel(p):
    return os.path.relpath(p, ROOT).replace("\\", "/")


# ---------- R ----------
def find_rscript():
    """R is not always on PATH; look at RSCRIPT, then PATH, then the usual install directories."""
    import shutil
    env = os.environ.get("RSCRIPT")
    if env and os.path.exists(env):
        return env
    on_path = shutil.which("Rscript") or shutil.which("Rscript.exe")
    if on_path:
        return on_path
    for base in (r"C:\Program Files\R", r"C:\Program Files (x86)\R"):
        if os.path.isdir(base):
            for d in sorted(os.listdir(base), reverse=True):
                cand = os.path.join(base, d, "bin", "Rscript.exe")
                if os.path.exists(cand):
                    return cand
    return None


R_CHECK = r'''
fs <- commandArgs(TRUE)
bad <- character(0)
for (f in fs) {
  e <- tryCatch({parse(f); NA_character_}, error = function(x) conditionMessage(x))
  if (!is.na(e)) bad <- c(bad, paste0(f, ": ", e))
}
if (length(bad)) { cat(paste(bad, collapse = "\n")); quit(status = 1) }
cat(length(fs), " R files parsed\n")
'''

# env/ holds the package's own helper scripts. Do not recurse into env/rlib:
# an unpacked offline library contains third-party package sources, and some
# (for example MASS/scripts/ch16.R) are deliberately not syntactically valid.
r_files = sorted(
    glob.glob(os.path.join(ROOT, "R", "**", "*.R"), recursive=True)
    + glob.glob(os.path.join(ROOT, "synth", "**", "*.R"), recursive=True)
    + glob.glob(os.path.join(ROOT, "env", "*.R"))
)
rscript = find_rscript()
if r_files and not rscript:
    print("[R] Rscript not found, R syntax not checked (set RSCRIPT to Rscript.exe to enable)")
    fails.append("Rscript not found, R syntax not checked")
elif r_files:
    fd, chk = tempfile.mkstemp(suffix=".R")
    os.close(fd)
    with open(chk, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(R_CHECK)
    try:
        # A Windows command line is capped near 8191 characters and many R files overflow it; feed in batches.
        n_ok = 0
        errs = []
        for i in range(0, len(r_files), 8):
            batch = r_files[i:i + 8]
            r = subprocess.run([rscript, chk] + batch, capture_output=True, text=True)
            if r.returncode != 0:
                errs.append((r.stdout or r.stderr).strip())
            else:
                n_ok += len(batch)
        print("[R] %d files, %d failed to parse" % (n_ok, len(errs)))
        if errs:
            fails.append("R parse failed: %s" % errs[0][:400])
    finally:
        os.remove(chk)

# ---------- Python ----------
py_files = sorted(glob.glob(os.path.join(ROOT, "py", "**", "*.py"), recursive=True))
bad_py = 0
for f in py_files:
    try:
        py_compile.compile(f, doraise=True)
    except Exception as exc:  # noqa: BLE001
        bad_py += 1
        fails.append("%s: %s" % (rel(f), str(exc)[:200]))
print("[Python] %d files, %d failed" % (len(py_files), bad_py))

# ---------- SQL ----------
DOLLAR = re.compile(r"\$[A-Za-z_]*\$.*?\$[A-Za-z_]*\$", re.S)


def strip_sql(t):
    t = DOLLAR.sub(" ", t)
    t = re.sub(r"/\*.*?\*/", " ", t, flags=re.S)
    out = []
    for line in t.splitlines():
        # psql meta-command lines (\echo, \copy, ...) are not SQL, so drop the whole line first,
        # otherwise the closing parenthesis inside \echo === 2) is counted as an SQL paren.
        if line.lstrip().startswith("\\"):
            out.append("")
            continue
        q = None
        buf = []
        i = 0
        while i < len(line):
            ch = line[i]
            if q:
                if ch == q:
                    q = None
                buf.append(" ")
            elif ch in ("'", '"'):
                q = ch
                buf.append(" ")
            elif ch == "-" and i + 1 < len(line) and line[i + 1] == "-":
                break
            else:
                buf.append(ch)
            i += 1
        out.append("".join(buf))
    return "\n".join(out)


META = re.compile(r"^\s*\\[a-zA-Z]+")


def ends_ok(body):
    """Does the last non-empty statement end with a semicolon? Files ending in psql meta-commands are exempt."""
    lines = [x for x in body.splitlines() if x.strip()]
    if not lines:
        return True
    last = lines[-1].strip()
    if META.match(last):
        return True
    return last.endswith(";")


sql_files = sorted(
    f for f in glob.glob(os.path.join(ROOT, "sql", "**", "*.sql"), recursive=True)
    # sql/b33/ holds derived-table definitions taken verbatim from mimic-code@303d26c and must match upstream
    # word for word, so this package's style rules do not apply there; every other file is checked.
    if os.sep + "b33" + os.sep not in f
)
bad_paren, bad_end = [], []
for f in sql_files:
    body = strip_sql(open(f, encoding="utf-8", errors="replace").read())
    if body.count("(") != body.count(")"):
        bad_paren.append("%s (%d open / %d close)" % (rel(f), body.count("("), body.count(")")))
    if not ends_ok(body):
        bad_end.append(rel(f))
print("[SQL] %d files, %d unbalanced, %d without a closing semicolon" % (len(sql_files), len(bad_paren), len(bad_end)))
for x in bad_paren:
    fails.append("unbalanced parentheses: " + x)
for x in bad_end:
    fails.append("no closing semicolon: " + x)

# ---------- SQL lint ----------
# The two structural checks above are not a linter. When sqlfluff is on PATH the same file set
# is linted with .sqlfluff at the project root and the report goes to out/sql_lint.txt.
# Lint findings are reported, not failed: this gate stays about syntax, and style debt
# must not break a run that reproduces published numbers. A linter that cannot start
# (missing dialect, broken config) is a different case and does fail, because a silent
# "0 findings" would claim a check that never ran.
import shutil as _shutil

sqlfluff = _shutil.which("sqlfluff")
# The two AKI re-export scripts carry definitions copied from the concept build. After the
# stage-number rename they sit at 37_b33_aki_fix_export.sql and 38_b33_aki_fix_export2.sql,
# so the exclusion matches the b33 tag anywhere in the name, not just at the start.
def _is_b33(path):
    return "_b33_" in os.path.basename(path) or os.path.basename(path).startswith("b33")

lint_files = [f for f in sql_files if not _is_b33(f)]
cfg = os.path.join(ROOT, ".sqlfluff")
if lint_files and sqlfluff:
    out_dir = os.path.join(ROOT, "out")
    if not os.path.isdir(out_dir):
        os.makedirs(out_dir)
    cmd = [sqlfluff, "lint", "--nocolor", "--disable-progress-bar"] + lint_files
    r = subprocess.run(cmd, capture_output=True, text=True)
    report = ((r.stdout or "") + (r.stderr or "")).strip()
    # keep the shipped lint report free of machine-local absolute paths
    report = report.replace(ROOT + os.sep, "").replace(ROOT + "/", "")
    codes = re.findall(r"\| ([A-Z]{2,4}\d{2})\s*\|", report)
    n_find = len(codes)
    with open(os.path.join(out_dir, "sql_lint.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("files linted: %d (b33 excluded: %d)\n" % (len(lint_files), len(sql_files) - len(lint_files)))
        fh.write("config: %s (%s)\n" % (".sqlfluff", "present" if os.path.isfile(cfg) else "absent"))
        fh.write("findings: %d\n" % n_find)
        if codes:
            from collections import Counter
            for code, k in sorted(Counter(codes).items()):
                fh.write("  %s %d\n" % (code, k))
        fh.write("\n" + report + "\n")
    print("[SQL-lint] sqlfluff exit %d, %d finding(s), report out/sql_lint.txt" % (r.returncode, n_find))
    if r.returncode >= 2 or "User Error" in report:
        fails.append("sqlfluff could not run: %s" % report.splitlines()[-1][:300])
else:
    print("[SQL-lint] sqlfluff not installed, lint skipped (structural checks above still ran)")
if lint_files and sqlfluff and not os.path.isfile(cfg):
    fails.append("sqlfluff ran without .sqlfluff at the project root")

# ---------- summary ----------
print("")
if fails:
    print("[FAIL] %d item(s)" % len(fails))
    for x in fails[:40]:
        print("  -", x)
    sys.exit(1)
print("[PASS] R %d / Python %d / SQL %d all pass" % (len(r_files), len(py_files), len(sql_files)))
sys.exit(0)