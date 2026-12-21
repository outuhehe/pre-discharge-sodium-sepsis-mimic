#!/usr/bin/env python3
# run_sodium_all.py
# Cross-platform master pipeline for the pre-discharge sodium study.
# Reads local Parquet/CSV files through in-process DuckDB, runs the original
# SQL, R and Python stages, and verifies aggregate expected outputs.
# No database server is required. ASCII only.

from __future__ import annotations

import argparse
import configparser
import glob
import hashlib
import json
import locale
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

try:
    import duckdb
except Exception:
    duckdb = None


MIMIC_REQUIRED_TABLES = [
    ("mimiciv_hosp", "patients"),
    ("mimiciv_hosp", "admissions"),
    ("mimiciv_hosp", "labevents"),
    ("mimiciv_hosp", "d_labitems"),
    ("mimiciv_icu", "icustays"),
    ("mimiciv_derived", "sepsis3"),
    ("mimiciv_derived", "kdigo_stages"),
    ("mimiciv_derived", "charlson"),
    ("mimiciv_derived", "ventilation"),
    ("mimiciv_derived", "rrt"),
    ("mimiciv_derived", "vasoactive_agent"),
]

EICU_REQUIRED_TABLES = [
    ("eicu_crd", "patient"),
    ("eicu_crd", "diagnosis"),
    ("eicu_crd", "lab"),
    ("eicu_crd", "apachepatientresult"),
]

PACKAGE_REQUIRED_FILES = [
    "stages.json",
    "sql/10_dlab_base.sql",
    "sql/23_dlab_export.sql",
    "sql/35_e1_build_eicu.sql",
    "R/00_config.R",
    "R/41_primary_models.R",
    "R/72_refit_primary.R",
    "docs/DATA_SETUP.md",
    "environment/requirements-analysis.txt",
    "py/verify_expected_outputs.py",
]

SCHEMA_ALIASES = {
    "mimiciv_hosp": ["mimiciv_hosp", "hosp"],
    "mimiciv_icu": ["mimiciv_icu", "icu"],
    "mimiciv_derived": ["mimiciv_derived", "derived"],
    "regen_derived": ["regen_derived", "regen"],
    "eicu_crd": ["eicu_crd", "eicu", "eicu-crd"],
}


def decode_bytes(data: bytes) -> str:
    encs = ["utf-8", locale.getpreferredencoding(False) or "utf-8", "latin-1"]
    seen = set()
    for enc in encs:
        if not enc or enc in seen:
            continue
        seen.add(enc)
        try:
            return data.decode(enc)
        except UnicodeDecodeError:
            continue
    return data.decode("utf-8", errors="replace")


def read_config(path: Path) -> configparser.ConfigParser:
    cp = configparser.ConfigParser()
    if path.is_file():
        cp.read(str(path), encoding="utf-8")
    return cp


def cfg_get(cp: configparser.ConfigParser, section: str, key: str, default: str = "") -> str:
    try:
        value = cp.get(section, key)
    except Exception:
        return default
    return value.strip() if isinstance(value, str) else default


def pick(cli_value, env_name: str, cfg_value: str, default: str) -> str:
    if cli_value is not None and str(cli_value).strip() != "":
        return str(cli_value).strip()
    env_value = os.environ.get(env_name)
    if env_value is not None and env_value.strip() != "":
        return env_value.strip()
    if cfg_value is not None and str(cfg_value).strip() != "":
        return str(cfg_value).strip()
    return default


def glob_paths(patterns):
    found = []
    for pattern in patterns:
        if not pattern:
            continue
        for item in sorted(glob.glob(pattern), reverse=True):
            if item and os.path.isfile(item):
                found.append(item)
    return found


def resolve_executable(explicit: str, command_names, candidates) -> str:
    if explicit:
        exp = os.path.expanduser(explicit)
        if os.path.isfile(exp):
            return os.path.abspath(exp)
        found = shutil.which(explicit)
        if found:
            return found
        raise RuntimeError("Executable not found: " + explicit)
    for candidate in candidates:
        if candidate and os.path.isfile(candidate):
            return candidate
    for name in command_names:
        found = shutil.which(name)
        if found:
            return found
    return ""


def find_rscript(explicit: str) -> str:
    patterns = []
    if os.name == "nt":
        pf = os.environ.get("ProgramFiles", r"C:\Program Files")
        local = os.environ.get("LOCALAPPDATA", "")
        patterns += [
            os.path.join(pf, "R", "R-*", "bin", "Rscript.exe"),
            os.path.join(local, "R", "R-*", "bin", "Rscript.exe"),
            os.path.join(local, "Programs", "R", "R-*", "bin", "Rscript.exe"),
            r"D:\R\R-*\bin\Rscript.exe",
            r"D:\R-*\bin\Rscript.exe",
            r"C:\R-*\bin\Rscript.exe",
        ]
        explicit_candidates = [
            os.path.join(pf, "R", "R-4.6.1", "bin", "Rscript.exe"),
            os.path.join(pf, "R", "R-4.5.1", "bin", "Rscript.exe"),
        ]
    else:
        patterns += [
            "/Library/Frameworks/R.framework/Resources/bin/Rscript",
            "/usr/lib/R/bin/Rscript",
            "/opt/homebrew/opt/r/bin/Rscript",
        ]
        explicit_candidates = [
            "/usr/bin/Rscript",
            "/usr/local/bin/Rscript",
            "/opt/homebrew/bin/Rscript",
        ]
    candidates = glob_paths(patterns) + explicit_candidates
    return resolve_executable(explicit, ["Rscript", "rscript"], candidates)


def split_sql(text: str):
    """Split a DuckDB SQL script on semicolons outside comments and strings."""
    stmts = []
    buf = []
    i = 0
    n = len(text)
    in_s = False
    in_d = False
    while i < n:
        c = text[i]
        if in_s:
            buf.append(c)
            if c == "'":
                if i + 1 < n and text[i + 1] == "'":
                    buf.append("'")
                    i += 2
                    continue
                in_s = False
            i += 1
            continue
        if in_d:
            buf.append(c)
            if c == '"':
                if i + 1 < n and text[i + 1] == '"':
                    buf.append('"')
                    i += 2
                    continue
                in_d = False
            i += 1
            continue
        if c == "-" and i + 1 < n and text[i + 1] == "-":
            j = text.find("\n", i)
            if j < 0:
                break
            buf.append("\n")
            i = j + 1
            continue
        if c == "'":
            in_s = True
            buf.append(c)
            i += 1
            continue
        if c == '"':
            in_d = True
            buf.append(c)
            i += 1
            continue
        if c == ";":
            s = "".join(buf).strip()
            if s:
                stmts.append(s)
            buf = []
            i += 1
            continue
        buf.append(c)
        i += 1
    s = "".join(buf).strip()
    if s:
        stmts.append(s)
    return stmts


class Runner:
    def __init__(self, args, root: Path, config: configparser.ConfigParser):
        self.args = args
        self.root = root
        self.config = config
        self.sql_dir = root / "sql"
        self.r_dir = root / "R"
        self.py_dir = root / "py"
        self.out_dir = root / "out"
        self.results_dir = root / "results"
        self.log_dir = root / "out"
        self.stage_timings = []
        self.run_t0 = time.time()
        self.dry_run = bool(args.dry_run)
        data_default = str(root / "data")
        self.data_dir = Path(pick(args.data_dir, "SODIUM_DATA_DIR",
                                  cfg_get(config, "data", "dir"), data_default)).resolve()
        self.rscript = find_rscript(pick(args.rscript, "RSCRIPT",
                                        cfg_get(config, "executables", "rscript"), ""))
        self.env = os.environ.copy()
        self.env["MIMIC_PROJ"] = str(root)
        self.con = None
        self.duckdb_version = ""
        self.stage_output = []
        self.log_path = self.log_dir / "run_all.log"
        self.stages = self.load_stages()

    def load_stages(self):
        path = self.root / "stages.json"
        with open(path, encoding="ascii") as fh:
            stages = json.load(fh)
        return stages

    def append_run_log(self, line: str) -> None:
        with open(self.log_path, "a", encoding="ascii") as fh:
            fh.write(line + "\n")

    def log_timing(self, tag: str, seconds: float) -> None:
        self.stage_timings.append({"tag": tag, "seconds": round(seconds, 3)})

    def run_stream(self, cmd, tag: str, out_stem: str) -> None:
        out_path = self.out_dir / (out_stem + ".txt")
        t0 = time.time()
        with open(out_path, "wb") as fh:
            try:
                proc = subprocess.Popen(
                    cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    env=self.env, cwd=str(self.root),
                )
            except FileNotFoundError as exc:
                raise RuntimeError("Command not found for {}: {}".format(tag, exc))
            if proc.stdout is None:
                raise RuntimeError("No stdout pipe for " + tag)
            for raw in iter(proc.stdout.readline, b""):
                fh.write(raw)
                text = decode_bytes(raw)
                sys.stdout.write(text)
                sys.stdout.flush()
            rc = proc.wait()
        elapsed = time.time() - t0
        if rc != 0:
            self.append_run_log("FAILED {} {:.1f}s rc={}".format(tag, elapsed, rc))
            raise RuntimeError("Command failed ({}): {}; see {}".format(rc, tag, out_path))
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s".format(tag, elapsed))

    def table_source(self, schema: str, table: str):
        dirs = SCHEMA_ALIASES.get(schema, [schema])
        exts = [".parquet", ".csv.gz", ".csv"]
        for d in dirs:
            base = self.data_dir / d
            for ext in exts:
                p = base / (table + ext)
                if p.is_file():
                    kind = "parquet" if ext == ".parquet" else "csv"
                    return kind, str(p).replace("\\", "/")
            sub = base / table
            if sub.is_dir():
                parts = sorted(sub.glob("*.parquet"))
                if parts:
                    return "parquet", str(sub / "*.parquet").replace("\\", "/")
        for d in dirs:
            for ext in exts:
                p = self.data_dir / (d + "." + table + ext)
                if p.is_file():
                    kind = "parquet" if ext == ".parquet" else "csv"
                    return kind, str(p).replace("\\", "/")
        return None

    def make_view(self, schema: str, table: str, source) -> None:
        kind, path = source
        esc = path.replace("'", "''")
        if kind == "parquet":
            src = "read_parquet('{}', union_by_name=true)".format(esc)
        else:
            src = "read_csv_auto('{}', header=true, union_by_name=true)".format(esc)
        self.con.execute("CREATE SCHEMA IF NOT EXISTS " + schema)
        self.con.execute("CREATE OR REPLACE VIEW {}.{} AS SELECT * FROM {}".format(schema, table, src))

    def required_tables(self):
        return MIMIC_REQUIRED_TABLES + EICU_REQUIRED_TABLES

    def missing_data_message(self, missing) -> str:
        lines = [
            "Missing required input tables under {}: {}".format(self.data_dir, ", ".join(missing)),
            "Expected layout:",
            "  <data-dir>/mimiciv_hosp/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/mimiciv_icu/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/mimiciv_derived/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/eicu_crd/<table>.parquet|.csv.gz|.csv",
            "Aliases hosp, icu, derived, regen and eicu are also accepted. See docs/DATA_SETUP.md.",
        ]
        return "\n".join(lines)

    def prepare_duckdb(self) -> None:
        if duckdb is None:
            raise RuntimeError(
                "Python package 'duckdb' is not installed. Install it with: "
                "python -m pip install duckdb==1.5.5"
            )
        if self.con is not None:
            return
        self.duckdb_version = getattr(duckdb, "__version__", "unknown")
        self.env["DUCKDB_VERSION"] = self.duckdb_version
        self.con = duckdb.connect(":memory:")
        self.con.execute("SET preserve_insertion_order=false")
        try:
            cpu = os.cpu_count() or 2
            self.con.execute("SET threads=" + str(max(1, min(cpu, 8))))
        except Exception:
            pass
        required = self.required_tables()
        found = []
        missing = []
        for schema, table in required:
            src = self.table_source(schema, table)
            if src is None:
                missing.append("{}.{}".format(schema, table))
            else:
                found.append((schema, table, src))
        if missing:
            raise RuntimeError(self.missing_data_message(missing))
        for schema, table, src in found:
            self.make_view(schema, table, src)
        # regen_derived.kdigo_stages is a legacy compatibility schema.
        src = self.table_source("regen_derived", "kdigo_stages")
        if src is None:
            src = self.table_source("mimiciv_derived", "kdigo_stages")
        if src is not None:
            self.make_view("regen_derived", "kdigo_stages", src)
        for schema in ("work_dlab", "work_eicu_na", "work_b86"):
            self.con.execute("CREATE SCHEMA IF NOT EXISTS " + schema)

    def check_package_files(self) -> None:
        missing = [rel for rel in PACKAGE_REQUIRED_FILES if not (self.root / rel).is_file()]
        if missing:
            raise RuntimeError("Missing required package files: " + ", ".join(missing))
        if not (self.root / "stages.json").is_file():
            raise RuntimeError("Missing stages.json")

    def run_preflight(self) -> None:
        print("PREFLIGHT  checking package files and local data files")
        self.check_package_files()
        if duckdb is None:
            raise RuntimeError(
                "Python package 'duckdb' is not installed. Install it with: "
                "python -m pip install duckdb==1.5.5"
            )
        self.prepare_duckdb()
        for schema, table in self.required_tables():
            try:
                self.con.execute("SELECT * FROM {}.{} LIMIT 0".format(schema, table)).fetchall()
            except Exception as exc:
                raise RuntimeError("Cannot read {}.{}: {}".format(schema, table, exc))
        print("PREFLIGHT  data directory: {}".format(self.data_dir))
        print("PREFLIGHT  DuckDB version: {}".format(self.duckdb_version))
        print("PREFLIGHT RESULT: PASS")

    def execute_sql_file(self, rel: str, stage_id: int, tag: str) -> None:
        path = self.root / rel
        print("SQL  [{:>3}] {}".format(stage_id, rel))
        if self.dry_run:
            print("  duckdb {}", rel)
            return
        if not path.is_file():
            raise RuntimeError("Missing SQL file: " + str(path))
        text = path.read_text(encoding="utf-8")
        stmts = split_sql(text)
        t0 = time.time()
        lines = ["FILE " + rel, "STATEMENTS " + str(len(stmts))]
        for idx, stmt in enumerate(stmts, 1):
            try:
                res = self.con.execute(stmt)
                if res.description is not None:
                    rows = res.fetchall()
                    header = [d[0] for d in res.description]
                    lines.append("QUERY {} rows={}".format(idx, len(rows)))
                    lines.append("  " + " | ".join(header))
                    for row in rows[:60]:
                        lines.append("  " + " | ".join("" if v is None else str(v) for v in row))
                    if rows:
                        sys.stdout.write("  query {} rows={} first=".format(idx, len(rows)))
                        sys.stdout.write(" | ".join("" if v is None else str(v) for v in rows[0]) + "\n")
            except Exception as exc:
                lines.append("ERROR statement {}: {}".format(idx, exc))
                (self.out_dir / (Path(rel).stem + ".txt")).write_text("\n".join(lines) + "\n", encoding="utf-8")
                raise RuntimeError("DuckDB SQL failed in {} statement {}: {}".format(rel, idx, exc))
        (self.out_dir / (Path(rel).stem + ".txt")).write_text("\n".join(lines) + "\n", encoding="utf-8")
        elapsed = time.time() - t0
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s".format(tag, elapsed))

    def run_stage(self, stage) -> None:
        sid = int(stage["stage"])
        kind = stage["kind"]
        script = stage["script"]
        if stage.get("ms") and not self.has_manuscript():
            print("SKIP  [{:>3}] {} (no manuscript under ms/)".format(sid, script))
            return
        tag = "s{:03d}_{}".format(sid, Path(script).stem)
        if self.dry_run:
            print("DRY   [{:>3}] {} {}".format(sid, kind, script))
            return
        self.append_run_log("START {:>3} {} {}".format(sid, kind, script))
        t0 = time.time()
        if kind == "sql":
            self.execute_sql_file(script, sid, tag)
        elif kind == "r":
            if not self.rscript:
                raise RuntimeError("Rscript not found. Install R or pass --rscript / set RSCRIPT.")
            self.run_stream([self.rscript, str(self.root / script)], tag, Path(script).stem)
        elif kind == "py":
            self.run_stream([sys.executable, str(self.root / script)], tag, Path(script).stem)
        else:
            raise RuntimeError("Unknown stage kind: " + kind)
        if kind != "sql":
            print("  stage [{:>3}] ok in {:.1f}s".format(sid, time.time() - t0))

    def has_manuscript(self) -> bool:
        d = self.root / "ms"
        if not d.is_dir():
            return False
        return bool(list(d.glob("manuscript_*.md")) or list(d.glob("Yang_sodium*.md")))

    def selected_stages(self):
        stages = self.stages
        if self.args.only:
            ids = set(int(x) for x in self.args.only.split(",") if x.strip())
            stages = [s for s in stages if int(s["stage"]) in ids]
        if self.args.start_at is not None:
            stages = [s for s in stages if int(s["stage"]) >= int(self.args.start_at)]
        if self.args.stop_at is not None:
            stages = [s for s in stages if int(s["stage"]) <= int(self.args.stop_at)]
        if self.args.skip_sql:
            stages = [s for s in stages if s["kind"] != "sql"]
        if self.args.kind != "all":
            stages = [s for s in stages if s["kind"] == self.args.kind]
        return stages

    def write_summary(self, verified: bool) -> None:
        items = []
        if self.results_dir.is_dir():
            for path in sorted(self.results_dir.glob("*.csv")):
                data = path.read_bytes()
                items.append({"file": path.name, "bytes": len(data),
                              "sha256": hashlib.sha256(data).hexdigest()})
        summary = {
            "status": "PASS" if verified else "COMPLETED",
            "seconds": round(time.time() - self.run_t0, 3),
            "root": str(self.root),
            "out_dir": "out",
            "results_dir": "results" if self.results_dir.is_dir() else "",
            "engine": "duckdb",
            "duckdb_version": self.duckdb_version,
            "data_dir": str(self.data_dir),
            "rscript": self.rscript,
            "python": sys.executable,
            "python_version": sys.version.split()[0],
            "platform": sys.platform,
            "timings": self.stage_timings,
            "results": items,
        }
        path = self.out_dir / "run_summary.json"
        text = json.dumps(summary, indent=2, sort_keys=True) + "\n"
        with open(path, "w", encoding="ascii") as fh:
            fh.write(text)
        print("SUMMARY  wrote {}".format(path))

    def verify_outputs(self) -> bool:
        helper = self.py_dir / "verify_expected_outputs.py"
        if not helper.is_file():
            raise RuntimeError("Missing verifier: " + str(helper))
        cmd = [sys.executable, str(helper), "--root", str(self.root)]
        t0 = time.time()
        self.run_stream(cmd, "verify_expected", "verify_expected_outputs")
        if not self.dry_run:
            self.collect_results()
        return True

    def collect_results(self) -> None:
        expected_dir = self.root / "expected_output"
        expected_csv = sorted(expected_dir.glob("*.csv")) if expected_dir.is_dir() else []
        self.results_dir.mkdir(parents=True, exist_ok=True)
        for src in expected_csv:
            dst = self.results_dir / src.name
            cand = self.out_dir / src.name
            if not cand.is_file():
                raise RuntimeError("Missing output for results directory: " + src.name)
            shutil.copy2(str(cand), str(dst))
        print("RESULTS  copied {} verified CSVs to {}".format(len(expected_csv), self.results_dir))

    def run(self) -> int:
        os.chdir(str(self.root))
        print("Project root: {}".format(self.root))
        print("Engine: DuckDB (in-process; no database server)")
        print("Data dir: {}".format(self.data_dir))
        print("Rscript: {}".format(self.rscript or "<not found>"))
        print("Python: {}".format(sys.executable))
        if self.args.list:
            for s in self.stages:
                print("{:>4}  {:<3}  {}{}".format(s["stage"], s["kind"], s["script"],
                      "  [ms]" if s.get("ms") else ""))
            return 0
        if not self.dry_run:
            self.out_dir.mkdir(parents=True, exist_ok=True)
            for stale in ("run_all.log", "run_summary.json"):
                p = self.out_dir / stale
                if p.exists():
                    p.unlink()
            self.append_run_log("START {}".format(time.strftime("%Y-%m-%d %H:%M:%S")))
            self.append_run_log("ENGINE DUCKDB {}".format(self.duckdb_version or ""))
            self.append_run_log("DATADIR {}".format(self.data_dir))
        if self.args.preflight:
            self.run_preflight()
            return 0
        stages = self.selected_stages()
        need_sql = any(s["kind"] == "sql" for s in stages)
        if need_sql and not self.dry_run:
            self.run_preflight()
        else:
            self.check_package_files()
        if self.args.dry_run:
            print("DRY RUN: {} stage(s) selected".format(len(stages)))
        for stage in stages:
            self.run_stage(stage)
        if self.con is not None:
            self.con.close()
            self.con = None
        verified = False
        if not self.args.skip_verify:
            verified = self.verify_outputs()
        if not self.dry_run:
            self.write_summary(verified)
            self.append_run_log("FINISHED {:.1f}s".format(time.time() - self.run_t0))
        print("DONE. Private outputs are in {}".format(self.out_dir))
        return 0


def build_parser():
    p = argparse.ArgumentParser(description="Run the sodium reproduction pipeline with DuckDB.")
    p.add_argument("--project-root", default=None, help="Package folder; defaults to MIMIC_PROJ or this script's folder.")
    p.add_argument("--config", default=None, help="Optional INI config; defaults to run_sodium_config.ini beside this script.")
    p.add_argument("--data-dir", default=None, help="Folder holding mimiciv_hosp, mimiciv_icu, mimiciv_derived and eicu_crd files.")
    p.add_argument("--rscript", default=None, help="Path to Rscript.")
    p.add_argument("--dry-run", action="store_true", help="Print planned commands without running them.")
    p.add_argument("--preflight", action="store_true", help="Check tools, DuckDB and required input files, then exit.")
    p.add_argument("--list", action="store_true", help="List all stages and exit.")
    p.add_argument("--from", dest="start_at", type=int, default=None, help="Start at this stage number.")
    p.add_argument("--to", dest="stop_at", type=int, default=None, help="Stop at this stage number.")
    p.add_argument("--only", default=None, help="Comma-separated stage numbers to run.")
    p.add_argument("--skip-sql", action="store_true", help="Skip SQL stages.")
    p.add_argument("--kind", choices=["all", "sql", "r", "py"], default="all", help="Run only one stage kind.")
    p.add_argument("--verify", action="store_true", help="Verify expected_output against out/ after the stages.")
    p.add_argument("--skip-verify", action="store_true", help="Skip expected-output verification.")
    return p


def main(argv=None) -> int:
    args = build_parser().parse_args(argv)
    default_root = Path(__file__).resolve().parent
    root = Path(args.project_root or os.environ.get("MIMIC_PROJ") or default_root).resolve()
    cfg_path = Path(args.config).resolve() if args.config else (root / "run_sodium_config.ini")
    if args.config and not cfg_path.is_file():
        print("ERROR: config file not found: {}".format(cfg_path), file=sys.stderr)
        return 1
    config = read_config(cfg_path)
    if cfg_path.is_file():
        print("Config: {}".format(cfg_path))
    try:
        runner = Runner(args, root, config)
        return runner.run()
    except Exception as exc:
        print("ERROR: {}".format(exc), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())