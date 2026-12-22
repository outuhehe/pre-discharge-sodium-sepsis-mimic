# ============================================================
# 01_build_first_hosp_panel.R  --  read the first-admission panel and assert its structure
# Requires: sql/21_dlab_panel_first.sql has run; out/t1_pf.csv has been exported
# This step only reads, asserts and factorises; no analysis
# ============================================================
suppressPackageStartupMessages({
  library(data.table)
})

source("R/00_config.R")

# ---- read ----
pf <- fread(IN_PANEL, encoding = "UTF-8", na.strings = c("", "NA", "NULL"))

# ---- assertion A1: row count ----
stopifnot(
  "row count does not match the number of first admissions" = nrow(pf) == N_EXPECT_FIRST
)

# ---- assertion A2: hadm / subject unique ----
if (nrow(pf) != uniqueN(pf$hadm_id))   stop("hadm_id is not unique, likely a fan-out")
if (nrow(pf) != uniqueN(pf$subject_id)) stop("subject_id is not unique, the first-admission definition is broken")

# ---- assertion A3: event count ----
n_ev <- sum(pf$death30, na.rm = TRUE)
if (n_ev != EV_EXPECT_FIRST) stop(sprintf("events %d != expected %d", n_ev, EV_EXPECT_FIRST))

# ---- assertion A4: groups complete, nothing out of range ----
# Recut the exported band column by value. The SQL export keeps the legacy
# 136-138 / 139-141 cut, so the band column must not be used as delivered.
pf[, band := fcase(
  is.na(na), NA_character_,
  na <  136, "<136",
  na <  138, "136-137",
  na <= 141, "138-141",
  na <= 145, "142-145",
  default = ">145")]
if (!all(pf$band %in% BAND_LEVELS)) {
  stop("band holds unexpected values: ", paste(setdiff(unique(pf$band), BAND_LEVELS), collapse = ", "))
}

# ---- factorisation ----
pf[, band := factor(band, levels = BAND_LEVELS)]
pf[, band := relevel(band, ref = BAND_REF)]

# [known trap] PostgreSQL exports boolean columns as t/f, and as.integer("t") silently turns them into NA
# must convert through a character whitelist first (see MIMIC query notes, section 3)
as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T", "TRUE", "1"))

pf[, gender_m := as.integer(gender == "M")]
pf[, is_home         := as_bool(is_home)]
pf[, vent_invasive   := as_bool(vent_invasive)]
pf[, vent_noninvasive := as_bool(vent_noninvasive)]
pf[, rrt_any         := as_bool(rrt_any)]

# no missing values may remain after the conversion (the source column is not null)
for (v in c("is_home", "vent_invasive", "vent_noninvasive", "rrt_any")) {
  if (any(is.na(pf[[v]]))) stop(sprintf("boolean conversion failed: NA in %s, check the export format", v))
}

# ---- ICU type merge: 16 categories -> 6 groups (avoids a dummy explosion) ----
pf[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER"))))
)]
pf[, careunit_grp := factor(careunit_grp,
                            levels = c("MICU", "MICU_SICU", "SICU", "CVICU_CCU", "NEURO", "OTHER"))]

# ---- missingness profile (never enters a model, printed for audit only) ----
miss <- sapply(COVARS, function(v) sum(is.na(pf[[v]])))

cat("== 01 panel built ==\n")
cat(sprintf("rows=%d  subjects=%d  events=%d (%.2f%%)\n",
            nrow(pf), uniqueN(pf$subject_id), n_ev, 100 * n_ev / nrow(pf)))
cat("bands:\n"); print(pf[, .N, by = band][order(band)])
cat("missing by covariate:\n"); print(miss[miss > 0])
cat("careunit_grp:\n"); print(pf[, .N, by = careunit_grp][order(-N)])

saveRDS(pf, file.path(DIR_OUT, "t1_pf.rds"))
cat("saved: out/t1_pf.rds\n")
