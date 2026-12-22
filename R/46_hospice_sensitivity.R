# 46_hospice_sensitivity.R
# Fit the primary 11-covariate model with hospice discharges retained.
# Also refits the primary cohort as an anchor and reports a secondary model
# that adds discharge disposition (is_home). Writes:
#   out/hospice_sensitivity_models.csv
#   out/hospice_sensitivity_models_plus_is_home.csv
suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")

covars_nodisp <- c("anchor_age", "gender_m", "charlson", "sofa_max",
                   "vent_invasive", "vent_noninvasive", "rrt_any",
                   "careunit_grp", "los_hosp", "cr", "hb")

as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T", "TRUE", "1"))
as_bool_na <- function(x) {
  y <- toupper(as.character(x))
  out <- ifelse(y %in% c("T", "TRUE", "1"), 1L,
                ifelse(y %in% c("F", "FALSE", "0"), 0L, NA_integer_))
  out
}

prep_common <- function(d) {
  if ("na" %in% names(d)) {
    d[, band := fcase(
      is.na(na), NA_character_,
      na <  136, "<136",
      na <  138, "136-137",
      na <= 141, "138-141",
      na <= 145, "142-145",
      default = ">145")]
  }
  d[, band := factor(band, levels = c("<136", "136-137", "138-141", "142-145", ">145"))]
  d[, band := relevel(band, ref = "138-141")]
  d[, gender_m := as.integer(gender == "M")]
  d[, vent_invasive := as_bool(vent_invasive)]
  d[, vent_noninvasive := as_bool(vent_noninvasive)]
  d[, rrt_any := as_bool(rrt_any)]
  d[, careunit_grp := fcase(
    grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
    grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
    grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
    grepl("Neuro", first_careunit), "NEURO",
    grepl("MICU|Medical Intensive", first_careunit), "MICU",
    default = "OTHER"
  )]
  d[, careunit_grp := factor(careunit_grp,
      levels = c("MICU", "MICU_SICU", "SICU", "CVICU_CCU", "NEURO", "OTHER"))]
  d
}

fit_one <- function(d, variant) {
  vars_need <- c("death30", "band", covars_nodisp)
  cc <- d[complete.cases(d[, ..vars_need])]
  f <- as.formula(paste("death30 ~ band +", paste(covars_nodisp, collapse = " + ")))
  m <- glm(f, data = cc, family = binomial)
  b <- summary(m)$coefficients
  idx <- grep("^band", rownames(b))
  out <- data.table(
    variant = variant,
    n_total = nrow(d),
    events_total = sum(d$death30),
    n_cc = nrow(cc),
    events_cc = sum(cc$death30),
    term = sub("^band", "", rownames(b)[idx]),
    OR = round(exp(b[idx, 1]), 4),
    lo = round(exp(b[idx, 1] - 1.96 * b[idx, 2]), 4),
    hi = round(exp(b[idx, 1] + 1.96 * b[idx, 2]), 4),
    p = signif(b[idx, 4], 4)
  )
  cat("\n== ", variant, " ==\n", sep = "")
  cat(sprintf("total %d (deaths %d); complete cases %d (deaths %d)\n",
              nrow(d), sum(d$death30), nrow(cc), sum(cc$death30)))
  print(out[term == "142-145"])
  print(cc[, .(n = .N, deaths = sum(death30)), by = band][order(band)])
  out
}

# Anchor: primary cohort, same 11-covariate model.
pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
pf <- prep_common(pf)
res_anchor <- fit_one(pf, "primary_anchor")

# Hospice-retained panel from sql/45_hospice_panel.sql.
hs <- fread(file.path(DIR_OUT, "hosp_pf.csv"), na.strings = c("", "NA", "NULL"))
if (nrow(hs) != 18752) stop(sprintf("hosp_pf rows %d != 18752", nrow(hs)))
if (sum(hs$death30) != 1025) stop(sprintf("hosp_pf deaths %d != 1025", sum(hs$death30)))
hs <- prep_common(hs)
hs[, dispo_missing := as_bool(dispo_missing)]
hs[, hospice := as_bool(hospice)]
if (sum(hs$hospice) != 250) stop(sprintf("hospice count %d != 250", sum(hs$hospice)))
if (sum(hs$dispo_missing) != 43) stop(sprintf("missing disposition count %d != 43", sum(hs$dispo_missing)))
# Missing disposition makes is_home missing for the secondary disposition model.
hs[, is_home := ifelse(dispo_missing == 1L, NA_integer_, as_bool_na(is_home))]

res_all <- fit_one(hs, "hospice_all_retained")
res_only <- fit_one(hs[dispo_missing == 0], "hospice_only_known_disposition")

res <- rbind(res_anchor, res_all, res_only)
fwrite(res, file.path(DIR_OUT, "hospice_sensitivity_models.csv"))

cat("\n== Hospice subgroup in retained panel ==\n")
print(hs[, .(n = .N, deaths = sum(death30)), by = hospice][order(hospice)])
cat("\n== Complete-case band counts by variant ==\n")
vars_need <- c("death30", "band", covars_nodisp)
for (nm in c("hospice_all_retained", "hospice_only_known_disposition")) {
  d <- if (nm == "hospice_all_retained") hs else hs[dispo_missing == 0]
  cc <- d[complete.cases(d[, ..vars_need])]
  cat("\n", nm, "\n", sep = "")
  print(cc[, .(n = .N, deaths = sum(death30)), by = band][order(band)])
}

# Secondary sensitivity check with discharge disposition added.
fit_disp <- function(d, variant) {
  cv <- c(covars_nodisp, "is_home")
  cc <- d[complete.cases(d[, c("death30", "band", cv), with = FALSE])]
  f <- as.formula(paste("death30 ~ band +", paste(cv, collapse = " + ")))
  m <- glm(f, data = cc, family = binomial)
  b <- summary(m)$coefficients
  i <- grep("^band142-145$", rownames(b))
  cat(sprintf("\n[secondary +is_home] %s: n=%d deaths=%d OR=%.3f (%.3f-%.3f) p=%.4g\n",
              variant, nrow(cc), sum(cc$death30), exp(b[i, 1]),
              exp(b[i, 1] - 1.96 * b[i, 2]), exp(b[i, 1] + 1.96 * b[i, 2]), b[i, 4]))
  data.table(variant = paste0(variant, "_plus_is_home"),
             n_cc = nrow(cc), events_cc = sum(cc$death30),
             OR = round(exp(b[i, 1]), 4),
             lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 4),
             hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 4),
             p = signif(b[i, 4], 4))
}
res2 <- rbind(fit_disp(pf, "primary_anchor"),
              fit_disp(hs, "hospice_all_retained"),
              fit_disp(hs[dispo_missing == 0], "hospice_only_known_disposition"))
fwrite(res2, file.path(DIR_OUT, "hospice_sensitivity_models_plus_is_home.csv"))
cat("\n== hospice models written ==\n")