# ============================================================
# 00_config.R  --  T1 global configuration
# Definition release: v1 (locked by the user on 2026-12-06)
# Discipline: every threshold, reference and path lives here; downstream scripts must not repeat literals
# ============================================================

# ---- paths ----
PROJ <- Sys.getenv("MIMIC_PROJ", unset = NA_character_)
if (is.na(PROJ) || !nzchar(PROJ)) {
  stop("Set MIMIC_PROJ to the project root before running any script, e.g.\n",
       "  Sys.setenv(MIMIC_PROJ='<path-to-mimic_probe>')\n",
       "No fallback is provided on purpose: a silent getwd() default fails\n",
       "on a different machine in a way that is hard to trace.")
}
PROJ <- normalizePath(PROJ, winslash = "/", mustWork = TRUE)
DIR_OUT  <- file.path(PROJ, "out")
DIR_FIG  <- file.path(PROJ, "fig")
DIR_MS   <- file.path(PROJ, "ms")
DIR_SUPP <- file.path(PROJ, "supp")
DIR_COL  <- file.path(PROJ, "color")
# T1-only directories: ms/ and fig/ also hold other projects, so scans and exports must stay inside the T1 subdirectories
DIR_T1_MS  <- file.path(DIR_MS,  "T1_sodium")
DIR_T1_FIG <- file.path(DIR_FIG, "T1_sodium")
for (d in c(DIR_OUT, DIR_FIG, DIR_MS, DIR_SUPP, DIR_T1_MS, DIR_T1_FIG, DIR_COL)) {
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)
}

IN_PANEL <- file.path(DIR_OUT, "t1_pf.csv")      # first-admission panel (18,467)
IN_PANEL_ALL <- file.path(DIR_OUT, "t1_pa.csv")  # hadm-level panel (22,197, used for clustering)
IN_DROP  <- file.path(DIR_OUT, "na_drop2.csv")   # peak / drop audit table

# ---- exposure and reference ----
BAND_LEVELS <- c("<136", "136-137", "138-141", "142-145", ">145")
BAND_REF    <- "138-141"   # reference band (contains the spline nadir)
BAND_EXPOSE <- "142-145"   # main exposure
BAND_HIGH   <- ">145"      # reported separately, never merged

# ---- thresholds and assertions ----
N_EXPECT_FIRST   <- 18467L  # first-admission case count (rn_subj=1 in t1_home)
EV_EXPECT_FIRST  <- 847L    # event count on the first-admission definition
N_EXPECT_ALL     <- 22197L  # hadm-level case count
EV_EXPECT_ALL    <- 1102L   # hadm-level event count
N_EXPECT_SUBJ    <- 18467L  # distinct patients inside the hadm-level panel
MIN_EVENTS       <- 40L     # per-cell event floor (below this, report the point estimate only)
N_CC_EXPECT      <- 16694L  # complete-case anchor (cr and hb both observed), measured in B29
EV_CC_EXPECT     <- 782L    # complete-case event anchor
EV_HOME_ANCHOR_N <- 1309L   # home-discharge first-admission 142-145 case anchor
EV_HOME_ANCHOR_D <- 21L     # home-discharge first-admission 142-145 event anchor

# Reporting thresholds for the >145 positive control (compared with the adjusted OR 1.87 from Boland 2016)
POS_CTRL_SIMILAR <- c(1.5, 3.0)   # inside this range: report direction agrees, magnitude similar
POS_CTRL_HIGHER  <- 3.5           # above this: report direction agrees, magnitude larger
BOLAND_OR        <- 1.87          # Boland 2016 adjusted OR; benchmark for the fold comparison only, never enters a model

# ---- covariates (11, kept under 15; no interaction terms) ----
COVARS <- c(
  "anchor_age",        # age
  "gender_m",          # sex (male = 1)
  "charlson",          # Charlson comorbidity index
  "sofa_max",          # SOFA
  "vent_invasive",     # invasive mechanical ventilation
  "vent_noninvasive",  # non-invasive ventilation
  "rrt_any",           # renal replacement therapy
  "careunit_grp",      # ICU type (merged into 6 groups)
  "los_hosp",          # length of hospital stay
  "is_home",           # discharge disposition (home = 1); hospice already excluded
  "cr",                # pre-discharge creatinine (secondary adjustment)
  "hb"                 # pre-discharge hemoglobin (secondary adjustment)
)
COVARS_CONT <- c("anchor_age", "charlson", "sofa_max", "los_hosp", "cr", "hb")

# ---- conclusion wording gate ----
BANNED_PHRASES <- c(
  "incremental discrimination", "AUC gain", "AUC increase", "discrimination gain", "prediction model", "prediction score",
  "robust at both ends", "monotone at the upper end", "first to show", "breakthrough"
)
REQUIRED_SAFE_PHRASE <- "independently associated"   # conclusions may only land here

# ---- figures ----
FIG_DPI <- 300

# ------------------------------------------------------------
# Manuscript resolution: one copy, shared by the stages that read the current draft
# (64-66 and 68), so no two scripts can drift into scanning B19 and B20 at once.
#
# Rule: the highest build number among ms/manuscript_v9_B*.md.
# Output: prints the file actually chosen and its sha256, so a reviewer can see which build ran.
# The text-level validation gate of the B29 build (R/10) was removed in this build; the
# numbers it guarded are now asserted by py/87_verify_outputs.py against the fitted table.
# ------------------------------------------------------------
file_sha256 <- function(path) {
  if (requireNamespace("digest", quietly = TRUE)) {
    return(digest::digest(file = path, algo = "sha256"))
  }
  out <- try(system2("certutil", c("-hashfile", shQuote(path), "SHA256"),
                     stdout = TRUE, stderr = FALSE), silent = TRUE)
  if (!inherits(out, "try-error")) {
    h <- gsub("\\s", "", out[grepl("^[0-9a-fA-F]{64}$", gsub("\\s", "", out))])
    if (length(h) == 1L) return(tolower(h))
  }
  warning("sha256 unavailable: digest is not installed and certutil returned no hash")
  NA_character_
}

resolve_current_ms <- function(validate = FALSE, quiet = FALSE) {
  cands <- list.files(DIR_MS, pattern = "^manuscript_v9_B[0-9]+\\.md$",
                      full.names = TRUE)
  if (!length(cands)) {
    stop("no manuscript_v9_B*.md under ms/, cannot anchor the current build")
  }
  ver <- as.integer(sub("^.*_B([0-9]+)\\.md$", "\\1", basename(cands)))
  ord <- order(ver, decreasing = TRUE)
  pick <- cands[ord][1]
  pick_ver <- ver[ord][1]

  if (isTRUE(validate)) {
    warning("the manuscript text gate was removed in this build; validate has no effect")
  }
  if (!quiet) {
    cat(sprintf("current manuscript: %s (B%d)  sha256 %s\n",
                basename(pick), pick_ver, file_sha256(pick)))
  }
  pick
}

# ---- environment record: every source of this file appends the current R session (with all package versions)
#      to out/sessionInfo.txt, which ships with the package. Without renv.lock this file is the version evidence. ----
if (!dir.exists(DIR_OUT)) dir.create(DIR_OUT, recursive = TRUE)
.si_path <- file.path(DIR_OUT, "sessionInfo.txt")
writeLines(
  c(paste("Recorded at:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
    paste("Platform  :", R.version$platform),
    paste("MIMIC_PROJ:", PROJ),
    "",
    capture.output(sessionInfo())),
  con = .si_path, useBytes = TRUE
)
rm(.si_path)
