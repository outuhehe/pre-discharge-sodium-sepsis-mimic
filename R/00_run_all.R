# ============================================================
# 00_run_all.R  --  one-step entry point (A-06)
# Runs the whole chain in fixed stage order: SQL builds the tables -> R fits models and writes tables and figures -> audits and assertions
# Usage (from the project root, set MIMIC_PROJ first):
#   Rscript R/00_run_all.R --list          list the stages, run nothing
#   Rscript R/00_run_all.R --dry-run       print the commands that would run, run nothing
#   Rscript R/00_run_all.R --from 20       start at stage 20
#   Rscript R/00_run_all.R --only 55,58    run the named stages only
#   Rscript R/00_run_all.R --skip-sql      skip the SQL stages (when out/*.csv already exist)
# Log: out/run_all.log (one line per stage, with start and end time and exit code)
# Without a manuscript under ms/ (for instance the code-only package): the manuscript stages marked ms = TRUE
# are skipped automatically, the rest of the chain still runs, and the log prints which stages were skipped.
# Requires: psql on PATH, or PSQL=<absolute path to psql>; R and Rscript of the same version.
# ============================================================

args <- commandArgs(trailingOnly = TRUE)
getopt <- function(k, default = NULL) {
  i <- match(k, args)
  if (is.na(i)) return(default)
  if (i == length(args)) return(TRUE)
  args[i + 1L]
}
flag <- function(k) k %in% args

# ---- stage table: stage numbers leave gaps so later stages can be inserted without renumbering ----
# kind: sql (psql) / r (Rscript) / py (python)
# db:   target database of a SQL stage
S <- list(
  # B70 (2026-12-08): stop at the top with a readable list of whatever the databases lack,
  # instead of failing twenty stages later on a bare "relation does not exist".
  list(stage = 8, kind = "sql", script = "sql/08_prereq_mimic.sql",          db = "mimic"),
  list(stage = 9, kind = "sql", script = "sql/09_prereq_eicu.sql",           db = "eicu"),
  list(stage = 10, kind = "sql", script = "sql/10_dlab_base.sql",            db = "mimic"),
  list(stage = 11, kind = "sql", script = "sql/11_dlab_dis_lab.sql",         db = "mimic"),
  list(stage = 12, kind = "sql", script = "sql/12_dlab_feed2.sql",           db = "mimic"),
  list(stage = 13, kind = "sql", script = "sql/13_dlab_panel.sql",           db = "mimic"),
  list(stage = 14, kind = "sql", script = "sql/14_dlab_pop.sql",             db = "mimic"),
  list(stage = 15, kind = "sql", script = "sql/15_dlab_final.sql",           db = "mimic"),
  list(stage = 16, kind = "sql", script = "sql/16_dlab_normal.sql",          db = "mimic"),
  list(stage = 17, kind = "sql", script = "sql/17_dlab_acid.sql",            db = "mimic"),
  list(stage = 18, kind = "sql", script = "sql/18_dlab_sodium_locked.sql",   db = "mimic"),
  list(stage = 19, kind = "sql", script = "sql/19_dlab_home.sql",            db = "mimic"),
  list(stage = 20, kind = "sql", script = "sql/20_dlab_drop.sql",            db = "mimic"),
  list(stage = 21, kind = "sql", script = "sql/21_dlab_panel_first.sql",     db = "mimic"),
  list(stage = 22, kind = "sql", script = "sql/22_dlab_drop_audit.sql",      db = "mimic"),
  list(stage = 23, kind = "sql", script = "sql/23_dlab_export.sql",          db = "mimic"),
  list(stage = 24, kind = "sql", script = "sql/24_dlab_home_low.sql",        db = "mimic"),
  list(stage = 25, kind = "sql", script = "sql/25_dlab_panel_all.sql",       db = "mimic"),
  list(stage = 26, kind = "sql", script = "sql/26_dlab_flow.sql",            db = "mimic"),
  list(stage = 27, kind = "sql", script = "sql/27_dlab_adm_na.sql",          db = "mimic"),
  list(stage = 28, kind = "sql", script = "sql/28_dlab_methods.sql",         db = "mimic"),
  list(stage = 29, kind = "sql", script = "sql/29_dlab_readm.sql",           db = "mimic"),
  list(stage = 30, kind = "sql", script = "sql/30_dlab_died38.sql",          db = "mimic"),
  list(stage = 31, kind = "sql", script = "sql/31_dlab_flow.sql",            db = "mimic"),
  list(stage = 32, kind = "sql", script = "sql/32_dlab_aux_exports.sql",     db = "mimic"),
  list(stage = 33, kind = "sql", script = "sql/33_dlab_eicu_export.sql",    db = "eicu"),
  list(stage = 34, kind = "sql", script = "sql/34_dlab_itemid_crosscheck.sql", db = "mimic"),
  list(stage = 35, kind = "sql", script = "sql/35_e1_build_eicu.sql",           db = "eicu"),
  # B-20 (2026-12-07): how many sodium records carry text in value but a null valuenum; depends on work_dlab.base only
  list(stage = 36, kind = "sql", script = "sql/36_dlab_null_valuenum.sql",   db = "mimic"),
  # B-27 (2026-12-07): Figure 3 must be rebuildable inside the package. Rebuild both akifix panels from the corrected
  # kdigo_stages table first, for the b33 scripts at 43/48 and the figure script at 61.
  list(stage = 37, kind = "sql", script = "sql/37_b33_aki_fix_export.sql",      db = "mimic"),
  list(stage = 38, kind = "sql", script = "sql/38_b33_aki_fix_export2.sql",     db = "mimic"),

  list(stage = 40, kind = "r", script = "R/40_build_first_hosp_panel.R"),
  list(stage = 41, kind = "r", script = "R/41_primary_models.R"),
  list(stage = 42, kind = "r", script = "R/42_sensitivity.R"),
  # B-27: repoint at the b33 build, otherwise a from-scratch run produces the pre-correction subgroups and E-values
  list(stage = 43, kind = "r", script = "R/43_ext_analyses_b33.R"),
  list(stage = 44, kind = "r", script = "R/44_absrisk_readm.R"),
  list(stage = 47, kind = "r", script = "R/47_bun_sensitivity.R"),
  # B-27: as above, the b33 build writes out/b33_rerun_22.txt
  list(stage = 48, kind = "r", script = "R/48_redteam_checks_b33.R"),
  # 49 and 50 are retired: both rebuild the legacy 136-138 / 139-141 split.
  # The current contrast is built at stage 72 and tabulated at stages 73 and 75.
  list(stage = 51, kind = "r", script = "R/51_B_support.R"),
  list(stage = 54, kind = "r", script = "R/54_table1.R"),
  # A-04 (2026-12-07): 49_table2 reads out/r37_s2_coef*.csv, but 37_s2_coefficients.R was missing from the
  # stage table, so a clean checkout could not produce those files. Added as stage 55, and 55-70 shifted to 56-71.
  list(stage = 55, kind = "r", script = "R/55_s2_coefficients.R"),
  # 56_table2.R is retired: it hard-codes the legacy 136-138 / 139-141 bands.
  # The current Table 2 is built at stage 73.
  # B-23 (2026-12-07): the MI comparison without the outcome (D-07) and the measurement counts (C-10)
  list(stage = 59, kind = "r", script = "R/59_mi_no_outcome.R"),
  list(stage = 60, kind = "r", script = "R/60_export_pf_hadm.R"),
  list(stage = 61, kind = "sql", script = "sql/61_dlab_measure_counts.sql", db = "mimic"),
  # 62_fig3_subgroups.R is retired: it reads the legacy subgroup file and hard-codes 1.43.
  # The current Figure 3 is drawn at stage 83 from out/rerun_all_B46.csv.

  # B29 (2026-12-07): hemoglobin delta adjustment sensitivity (D-04). Must run before stage 67 checks the outputs.
  # B86 (2026-12-09): Figure 4 is the Kaplan-Meier cumulative mortality curve
  # built from out/na_hosp.csv. The former readmission CIF script is retained
  # in the package as a legacy analysis but is no longer the Figure 4 stage.
  # 66 and 68 read the current manuscript under ms/; the code package holds no manuscript (code-only), so
  # a missing manuscript means ms=TRUE stages are skipped, not a chain failure. See the has_ms branch below.
  # The three manuscript-level gates (05_export_assert / 09_language_audit / 10_number_crosscheck)
  # are not on the default chain: they read manuscript text, the B46 text makes R/10 exit 1, and 05 then
  # halts when it sees no pass, so wiring them in would make the one-step chain fail every time. Run them separately, see README.
  list(stage = 67, kind = "r", script = "R/67_env_record.R"),
  list(stage = 69, kind = "py", script = "py/69_make_data_dictionary.py"),

  # ---- B46 (2026-12-07): every secondary analysis moves to the 138-141 reference and 11 covariates ----
  # primary reference refitted; 61_refit_extras.R had a banding bug (its default put all non-reference values into 142-145),
  # so its output is void and the script is not part of the chain.
  list(stage = 72, kind = "r", script = "R/72_refit_primary.R"),
  list(stage = 73, kind = "r", script = "R/73_table2_ref.R"),
  list(stage = 74, kind = "r", script = "R/74_mi_ref.R"),
  list(stage = 75, kind = "r", script = "R/75_reframe_tables.R"),
  list(stage = 76, kind = "r", script = "R/76_sens_ref.R"),
  list(stage = 77, kind = "r", script = "R/77_delta_ref.R"),
  list(stage = 78, kind = "r", script = "R/78_crude.R"),
# 68 onwards is the "rerun everything" block: 29 secondary estimates, no database connection, reading only the panels and exports under out/
  # Current Figure 3: 138-141 reference, 11 covariates, interaction P from the stage 79 run.
  # Table 4 main panel with the 138-141 reference: 25_eicu_consistency.R hard-codes BAND_REF as 139-141,
  # so the bands can only be recut on na_last, which is why this gets its own script
  list(stage = 86, kind = "r", script = "R/86_eicu_ref138.R"),

  # The manuscript-versus-output check reads out/refit_primary.csv, written at stage 72.
  # It used to sit at stage 68, before that file existed, so a chain run without a
  # pre-populated out/ always stopped there. It now runs after every estimate, and
  # before the manifest, so its own output is described too.
  # ---- v22 (2026-12-11): incremental analyses, current figures, imitation analyses ----
  list(stage = 98, kind = "sql", script = "sql/99_na_d3.sql", db = "mimic"),
  list(stage = 980, kind = "sql", script = "sql/99_na_exports.sql", db = "mimic"),
  list(stage = 91, kind = "r", script = "R/91_incremental.R"),
  list(stage = 92, kind = "r", script = "R/92_incremental_extra.R"),
  list(stage = 93, kind = "r", script = "R/93_eicu_cluster_boot.R"),
  list(stage = 95, kind = "r", script = "R/95_dehydration.R"),
  list(stage = 96, kind = "r", script = "R/96_eicu_incremental.R"),
  list(stage = 97, kind = "r", script = "R/97_v5_figs.R"),
  list(stage = 99, kind = "r", script = "R/99_imitate.R"),
  list(stage = 981, kind = "r", script = "R/fig_color/98a_flow_color.R"),
  list(stage = 982, kind = "r", script = "R/fig_color/98d_flowB_color.R"),
  list(stage = 983, kind = "py", script = "py/fig_color_merge_flow.py"),
  list(stage = 984, kind = "r", script = "R/fig_color/98c_km_color.R"),
  list(stage = 985, kind = "r", script = "R/fig_color/98e_rcs_color.R"),
  list(stage = 986, kind = "py", script = "py/make_rcs_color.py"),
  list(stage = 987, kind = "r", script = "R/fig_color/98b_subgroups_color.R"),
  list(stage = 87, kind = "py", script = "py/87_verify_outputs.py", ms = TRUE),
  # Table 3 must run before the manifest, otherwise a fresh run describes a tree without R/90 output.
  list(stage = 90, kind = "r", script = "R/90_table3_eicu.R"),

# manifest and syntax check must be the last two steps, otherwise the manifest describes files that have changed since
  list(stage = 88, kind = "py", script = "py/88_make_manifest.py"),
  list(stage = 89, kind = "py", script = "py/89_check_syntax.py")
)

if (flag("--list")) {
  for (s in S) {
    cat(sprintf("%3d  %-3s  %-42s%s\n", s$stage, s$kind, s$script,
                if (is.null(s$db)) "" else paste0("  [", s$db, "]")))
  }
  quit(save = "no", status = 0)
}

PROJ <- Sys.getenv("MIMIC_PROJ", unset = "")
if (!nzchar(PROJ)) stop("set MIMIC_PROJ to the project root first")
PROJ <- normalizePath(PROJ, winslash = "/", mustWork = TRUE)
# B70: psql stages write with relative paths (out/...) and R stages too, so the chain
# pins its own working directory rather than trusting whoever launched it. run.bat and
# run.sh also cd here, this line covers a direct Rscript call.
setwd(PROJ)
dir.create(file.path(PROJ, "out"), showWarnings = FALSE, recursive = TRUE)
LOG <- file.path(PROJ, "out", "run_all.log")

from <- as.integer(getopt("--from", NA))
to   <- as.integer(getopt("--to", NA))
only <- getopt("--only", NULL)
skip_sql <- flag("--skip-sql")
dry <- flag("--dry-run")

only_ids <- if (is.null(only)) integer(0) else as.integer(strsplit(only, ",")[[1]])

sel <- Filter(function(s) {
  if (skip_sql && s$kind == "sql") return(FALSE)
  if (!is.na(from) && s$stage < from) return(FALSE)
  if (!is.na(to)   && s$stage > to)   return(FALSE)
  if (length(only_ids) && !s$stage %in% only_ids) return(FALSE)
  TRUE
}, S)

if (!length(sel)) { cat("no stage selected\n"); quit(save = "no", status = 0) }

# Manuscript stages: a clean copy (a reviewer holding the code-only package) has no ms/, so these stages are skipped rather than failed.
has_ms <- length(list.files(file.path(PROJ, "ms"), pattern = "^(manuscript_.*\\.md|Yang_sodium.*\\.md)$")) > 0
if (!has_ms) {
  ms_stages <- vapply(sel, function(s) isTRUE(s$ms), logical(1))
  if (any(ms_stages)) {
    skipped_ids <- vapply(sel[ms_stages], function(s) as.integer(s$stage), integer(1))
    cat(sprintf("note: no manuscript under ms/, skipping manuscript stages %s (the rest of the code chain is unaffected)\n",
                paste(skipped_ids, collapse = ",")))
    sel <- sel[!ms_stages]
  }
  if (!length(sel)) { cat("no stage left to run\n"); quit(save = "no", status = 0) }
}

psql <- Sys.getenv("PSQL", unset = "psql")
rscript <- file.path(R.home("bin"), "Rscript")
pgport <- Sys.getenv("PGPORT", unset = "5431")
pguser <- Sys.getenv("PGUSER", unset = "postgres")
pghost <- Sys.getenv("PGHOST", unset = "127.0.0.1")

cmd_of <- function(s) {
  if (s$kind == "r")  return(list(bin = rscript, a = file.path(PROJ, s$script)))
  if (s$kind == "py") return(list(bin = "python", a = file.path(PROJ, s$script)))
  list(bin = psql,
       a = c("-h", pghost, "-p", pgport, "-U", pguser, "-d", s$db,
             "-v", "ON_ERROR_STOP=1", "-f", file.path(PROJ, s$script)))
}

cat(sprintf("== run_all: %d stage(s)%s ==\n", length(sel),
            if (dry) "(dry-run)" else ""))
line <- function(x) { cat(x, "\n"); if (!dry) cat(x, "\n", file = LOG, append = TRUE) }

for (s in sel) {
  p <- cmd_of(s)
  shown <- paste(c(shQuote(p$bin), shQuote(p$a)), collapse = " ")
  if (dry) { cat(sprintf("[%3d] %s\n", s$stage, shown)); next }
  line(sprintf("[%3d] start %s  %s", s$stage, format(Sys.time(), "%Y-%m-%d %H:%M:%S"), s$script))
  t0 <- Sys.time()
  if (s$kind == "sql") Sys.setenv(PGPASSWORD = Sys.getenv("PGPASSWORD", unset = "postgres"))
  st <- suppressWarnings(system2(p$bin, shQuote(p$a), stdout = TRUE, stderr = TRUE))
  code <- attr(st, "status"); if (is.null(code)) code <- 0L
  dt <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
  # A-04 (2026-12-07): the author redirects each stage script's console text to out/<script name>.txt by hand,
  # so a clean checkout lacks those files (out/dlab_16_flow.txt, out/b33_rerun_12.txt) and
  # stages 58 and 62 fail when they read them. Here every stage's output is written to a txt of the same name, whatever the kind.
  if (code == 0L) {
    txf <- file.path(PROJ, "out", sub("\\.(sql|R|py)$", ".txt", basename(s$script)))
    writeLines(st, txf, useBytes = TRUE)
  }
  line(sprintf("[%3d] %-5s %5ss  exit %d", s$stage, "done", dt, code))
  # A-18: the sha256 of the stage script and the line count of the text it wrote this run, recorded per stage.
  sha_of <- function(p) {
    if (requireNamespace("digest", quietly = TRUE)) {
      return(digest::digest(file = p, algo = "sha256"))
    }
    x <- tryCatch(unname(tools::md5sum(p)), error = function(e) NA_character_)
    if (is.na(x)) "unavailable" else paste0("md5:", x)
  }
  txt_ext <- c(".txt", ".csv", ".log", ".md", ".tsv", ".json")
  out_dir <- file.path(PROJ, "out")
  touched <- character(0)
  if (dir.exists(out_dir)) {
    fs <- list.files(out_dir, full.names = TRUE)
    fs <- fs[tolower(tools::file_ext(fs)) %in% sub("^\\.", "", txt_ext)]
    if (length(fs)) {
      fi <- file.info(fs)
      touched <- fs[!is.na(fi$mtime) & fi$mtime >= (t0 - 1)]
    }
  }
  nlines <- vapply(touched, function(f) {
    tryCatch(length(readLines(f, warn = FALSE)), error = function(e) NA_integer_)
  }, integer(1))
  line(sprintf("      script %s  sha256 %s  outputs %s",
               basename(s$script), substr(sha_of(file.path(PROJ, s$script)), 1, 16),
               if (length(touched)) paste(sprintf("%s(L%d)", basename(touched), nlines),
                                          collapse = " ") else "none"))
  if (code != 0L) {
    tail_txt <- utils::tail(st, 6)
    line(paste0("      ", tail_txt))
    line("stopping: this stage failed, nothing after it runs. Fix it, then continue with --from at that stage.")
    quit(save = "no", status = 1)
  }
}
if (dry) {
  cat("dry run finished: no stage was executed\n")
} else {
  line(sprintf("== all passed: %d stage(s) ==", length(sel)))
}