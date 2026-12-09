# export_pf_hadm.R
# Purpose: export the hadm_id of the analysis set (t1_pf.rds) so the C-10 measurement counts can use the analysis set as denominator
# Discipline: read only, nothing fitted; no rds is modified

suppressPackageStartupMessages(library(data.table))
# project root: MIMIC_PROJ if set, otherwise the parent of the directory this script lives in
proj <- Sys.getenv("MIMIC_PROJ")
if (!nzchar(proj)) {
  here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)))
  proj <- normalizePath(file.path(if (length(here)) here else ".", ".."), mustWork = FALSE)
}
pf <- readRDS(file.path(proj, "out", "t1_pf.rds"))
setDT(pf)
stopifnot("hadm_id" %in% names(pf))
cat("analysis-set rows: ", nrow(pf), "\n")
fwrite(pf[, .(hadm_id)], file.path(proj, "out", "t1_pf_hadm.csv"))
cat("written out/t1_pf_hadm.csv, rows ", nrow(pf), "\n", sep = "")