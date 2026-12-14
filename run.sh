#!/usr/bin/env bash
# ================================================================
# run.sh  -  one-click launcher for the pre-discharge sodium package
#
#   ./run.sh            full chain, SQL stages included
#                       needs psql on PATH and the mimic/eicu databases
#   ./run.sh full --from 58   resume at stage 58 after fixing a failing stage
#   ./run.sh full --only 87,90,88,89  run exactly those stages (--from filters by
#                             numeric id, so a high --from skips these low ids)
#   ./run.sh skipdb     R and Python stages only, reads the panels under out/
#   ./run.sh offline    same as skipdb, but with the bundled library under env/rlib
#   ./run.sh demo       synthetic end-to-end self-test, needs no data and no database
#   ./run.sh dry        print the commands that would run, run nothing
#   ./run.sh list       list every stage with its number
#   ./run.sh check      compare the local R library with env/renv.lock
#
# Arguments after the mode are passed through to R/00_run_all.R, so --from works.
# Optional overrides: PGHOST PGPORT PGUSER PGPASSWORD PSQL RSCRIPT
# ================================================================
set -u

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export MIMIC_PROJ="$PROJ"
MODE="${1:-full}"
# Arguments 2..N, forwarded to the R controller (--from and the like).
EXTRA=("${@:2}")

# B70: every stage writes relative paths (psql \copy out/..., R write.csv) and none of
# them sets a working directory, so the launcher pins the project root as the cwd.
cd "$PROJ"

# B70: pin the numeric locale and the R numeric format. verify_outputs.py compares
# decimal strings such as "1.04 (0.85-1.26)"; a comma separator fails every check.
export LC_ALL=C
export LANG=C
export R_PROFILE_USER="$PROJ/env/Rprofile_pkg.R"

# B86.5: on some Windows hosts the libpq GSS negotiation hangs the connection with
# no error text. Default it off; a reader who needs GSS can set PGGSSENCMODE before
# calling. PGSSLMODE is left to the reader (see REPRODUCE.md section 8).
export PGGSSENCMODE="${PGGSSENCMODE:-disable}"

RS="${RSCRIPT:-$(command -v Rscript || true)}"
if [ -z "$RS" ]; then
  echo "[error] Rscript not found. Install R 4.6.1 or set RSCRIPT to its full path." >&2
  exit 2
fi

echo "[run] project root: $PROJ"
echo "[run] Rscript:      $RS"
echo "[run] mode:         $MODE"

case "$MODE" in
  check)
    "$RS" "$PROJ/env/check_env.R"; RC=$?
    ;;
  list)
    "$RS" "$PROJ/R/00_run_all.R" --list; RC=$?
    ;;
  dry)
    "$RS" "$PROJ/R/00_run_all.R" --skip-sql --dry-run; RC=$?
    ;;
  skipdb)
    echo "[run] SQL stages skipped; reading the panels under out/"
    "$RS" "$PROJ/R/00_run_all.R" --skip-sql ${EXTRA[@]+"${EXTRA[@]}"}; RC=$?
    ;;
  offline)
    if [ ! -d "$PROJ/env/rlib" ]; then
      echo "[error] env/rlib is absent. Unpack the bundled library first:" >&2
      echo "        unzip env/rlib.zip -d env/" >&2
      exit 3
    fi
    export R_LIBS_USER="$PROJ/env/rlib"
    echo "[run] R library:     $R_LIBS_USER"
    "$RS" "$PROJ/R/00_run_all.R" --skip-sql ${EXTRA[@]+"${EXTRA[@]}"}; RC=$?
    ;;
  demo)
    echo "[run] synthetic demo: no database, no out/ panels, assertions only"
    "$RS" "$PROJ/synth/demo.R"; RC=$?
    ;;
  full)
    if ! command -v "${PSQL:-psql}" >/dev/null 2>&1; then
      echo "[error] psql not found and PSQL is not set. Use: ./run.sh skipdb" >&2
      exit 2
    fi
    "$RS" "$PROJ/R/00_run_all.R" ${EXTRA[@]+"${EXTRA[@]}"}; RC=$?
    ;;
  *)
    echo "[error] unknown mode '$MODE'. Use full, skipdb, offline, demo, dry, list or check." >&2
    exit 2
    ;;
esac

echo "[run] exit code: ${RC:-1}"
echo "[run] stage log: $PROJ/out/run_all.log"
exit "${RC:-1}"
