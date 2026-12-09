# ============================================================
# 17_died38_sens.R -- count the 38 cases whose dod equals the discharge date as 30-day deaths and refit the primary model
# ============================================================
suppressPackageStartupMessages({ library(data.table); library(survival) })
source("R/00_config.R")

pf <- fread(file.path(DIR_OUT, "t1_pf_v3.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"))
dd <- fread(file.path(DIR_OUT, "t1_died38.csv"), encoding = "UTF-8")

as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T","TRUE","1"))
pf[, `:=`(is_home = as_bool(is_home), vent_invasive = as_bool(vent_invasive),
          vent_noninvasive = as_bool(vent_noninvasive), rrt_any = as_bool(rrt_any),
          gender_m = as.integer(gender == "M"))]
pf[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pf[, careunit_grp := factor(careunit_grp, levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]
pf[, band := fcase(
  is.na(na), NA_character_,
  na <  136, "<136",
  na <  138, "136-137",
  na <= 141, "138-141",
  na <= 145, "142-145",
  default = ">145")]
pf[, band := factor(band, levels = BAND_LEVELS)]
pf[, band := relevel(band, ref = BAND_REF)]

hit <- pf[hadm_id %in% dd$hadm_id]
cat("=== hits inside the cohort ===\n")
cat("cases hit:", nrow(hit), " of which death30=1:", sum(hit$death30 == 1), "\n")
cat("\ndistribution by band:\n"); print(hit[, .N, by = band][order(band)])
cat("\ndeaths by band at baseline:\n"); print(pf[, .(n = .N, deaths = sum(death30)), by = band][order(band)])

# ---- primary model: as it stands vs the 38 recoded ----
run <- function(dat, tag) {
  cc <- dat[complete.cases(dat[, c(COVARS, "death30"), with = FALSE])]
  m <- glm(as.formula(paste("death30 ~ band +", paste(COVARS, collapse = " + "))),
           data = cc, family = binomial)
  cf <- summary(m)$coefficients
  cat(sprintf("\n=== %s ===  n=%d events=%d\n", tag, nrow(cc), sum(cc$death30)))
  for (t in grep("^band", rownames(cf))) {
    cat(sprintf("%-24s OR=%.3f (%.3f-%.3f)\n", rownames(cf)[t],
                exp(cf[t,"Estimate"]),
                exp(cf[t,"Estimate"] - 1.96*cf[t,"Std. Error"]),
                exp(cf[t,"Estimate"] + 1.96*cf[t,"Std. Error"])))
  }
  invisible(m)
}

pf0 <- copy(pf); run(pf0, "main analysis (original death definition)")

pf1 <- copy(pf); pf1[hadm_id %in% dd$hadm_id, death30 := 1L]
cat("\nfull-cohort events after recoding:", sum(pf1$death30), " (was", sum(pf0$death30), ")\n")
run(pf1, "sensitivity: the 38 cases counted as deaths")

cat("\n---- done ----\n")
