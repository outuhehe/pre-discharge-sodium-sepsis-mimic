# ============================================================
# 22_redteam_checks.R -- response to the second round of comments (v6 review sheet)
#   A. what makes the three C1-C3 case counts fail to add up
#   B. exposed-cell cases and events in the female subgroup (P1-5)
#   C. adjustment model with missingness as a sixth category plus two-way extreme-allocation bounds (P0-3)
#   D. the 22,197 admissions plus a first-admission indicator (P1-3)
# ============================================================
suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")

as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T","TRUE","1"))

pf <- fread(file.path(DIR_OUT, "t1_pf_v3_akifix.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"))
nh <- fread(file.path(DIR_OUT, "na_hosp.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"),
            select = c("hadm_id","nadir_na","peak_na","pre_peak","n_na"))
pf <- merge(pf, nh, by = "hadm_id", all.x = TRUE)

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
pf[, band5 := factor(band, levels = BAND_LEVELS)]
pf[, band5 := relevel(band5, ref = BAND_REF)]

# ---------------- A. C1-C3 ----------------
cat("\n=== A. sodium-history categories add up ===\n")
cat("cohort n =", nrow(pf), " pre_peak missing =", sum(is.na(pf$pre_peak)), "\n")
pf[, hist4 := fifelse(is.na(pre_peak), "unclassified",
              fifelse(pre_peak <= 145 & na <= 145, "never_hi",
              fifelse(pre_peak >  145 & na <= 145, "fell_back",
              fifelse(pre_peak <= 145 & na >  145, "first_at_dc", "still_hi"))))]
print(pf[, .(n = .N, d = sum(death30), pct = round(100*mean(death30),2)), by = hist4][order(-n)])
cat("four categories total =", sum(!is.na(pf$pre_peak)), "; unclassified =", sum(is.na(pf$pre_peak)), "\n")

cat("\nin the >145 band (n =", pf[band5==">145", .N], "):\n")
print(pf[band5==">145", .(n=.N, d=sum(death30), miss=sum(is.na(pre_peak))), by = hist4][order(-n)])
cat("in the 142-145 band (n =", pf[band5=="142-145", .N], "):\n")
print(pf[band5=="142-145", .(n=.N, d=sum(death30), miss=sum(is.na(pre_peak))), by = hist4][order(-n)])

cat("\n=== profile of the 132 unclassified cases ===\n")
print(pf[is.na(pre_peak), .(n=.N, d=sum(death30), med_n_na=median(n_na, na.rm=TRUE),
                            med_los=median(los_hosp, na.rm=TRUE))])
cat("their n_na distribution:\n"); print(table(pf[is.na(pre_peak), n_na]))

# ---------------- B. female subgroup ----------------
cat("\n=== B. female 142-145 cell ===\n")
w <- pf[gender_m == 0]
cat("female n =", nrow(w), " events =", sum(w$death30), "\n")
print(w[, .(n=.N, d=sum(death30), pct=round(100*mean(death30),2)), by = band5][order(band5)])
cat("male 142-145:")
print(pf[gender_m==1 & band5=="142-145", .(n=.N, d=sum(death30))])

# ---------------- C. missing as a sixth category plus two-way extreme allocation ----------------
cat("\n=== C. missing-value bounds for the adjustment model (admission level, 8 covariates) ===\n")
pa <- fread(file.path(DIR_OUT, "t1_pa_full_akifix.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"))
pa[, `:=`(gender_m = as.integer(gender == "M"),
          is_home = as.integer(discharge_location %in% c("HOME","HOME HEALTH CARE")))]
pa[, `:=`(band_full = fifelse(is.na(na), "missing",
                     fifelse(na < 136, "<136",
                     fifelse(na <= 138, "136-138",
                     fifelse(na <= 141, "139-141",
                     fifelse(na <= 145, "142-145", ">145"))))))]

cov8 <- c("anchor_age","gender_m","sofa_max","los_hosp","is_home","cr","hb","aki_max")

run <- function(dt, tag) {
  dt <- copy(dt)
  dt[, band_full := factor(band_full, levels = c(BAND_LEVELS, "missing", "allref", "allexp"))]
  dt[, band_full := relevel(band_full, ref = BAND_REF)]
  cc <- dt[complete.cases(dt[, c("band_full", cov8, "death30"), with = FALSE])]
  m  <- glm(as.formula(paste("death30 ~ band_full +", paste(cov8, collapse=" + "))),
            data = cc, family = binomial)
  b <- coef(m); V <- vcov(m)
  get <- function(t) if (t %in% names(b)) sprintf("%.3f (%.3f-%.3f)",
            exp(b[t]), exp(b[t]-1.96*sqrt(V[t,t])), exp(b[t]+1.96*sqrt(V[t,t]))) else "NA"
  cat(sprintf("%-22s n=%d ev=%d | 142-145 %s | missing %s | >145 %s\n",
              tag, nrow(cc), sum(cc$death30),
              get("band_full142-145"), get("band_fullmissing"), get("band_full>145")))
  invisible(m)
}

run(pa, "missing as a sixth category")

a <- copy(pa); a[is.na(na), band_full := "139-141"];  a[, band_full := NULL]
a[, band_full := fifelse(is.na(na), "139-141",
                 fifelse(na < 136, "<136", fifelse(na <= 138, "136-138",
                 fifelse(na <= 141, "139-141", fifelse(na <= 145, "142-145", ">145")))))]
run(a, "all allocated to the reference band")

b2 <- copy(pa)
b2[, band_full := fifelse(is.na(na), "142-145",
                  fifelse(na < 136, "<136", fifelse(na <= 138, "136-138",
                  fifelse(na <= 141, "139-141", fifelse(na <= 145, "142-145", ">145")))))]
run(b2, "all allocated to 142-145")

# ---------------- D. 22,197 plus the first-admission indicator ----------------
cat("\n=== D. 22,197 admissions plus a first-admission indicator ===\n")
pa2 <- pa[!is.na(na)]
pa2[, band_full := fifelse(na < 136, "<136", fifelse(na <= 138, "136-138",
                   fifelse(na <= 141, "139-141", fifelse(na <= 145, "142-145", ">145"))))]
first_ids <- pf$hadm_id
pa2[, first_adm := as.integer(hadm_id %in% first_ids)]
pa2[, band_full := factor(band_full, levels = BAND_LEVELS)]
pa2[, band_full := relevel(band_full, ref = BAND_REF)]
cc <- pa2[complete.cases(pa2[, c("band_full", cov8, "death30"), with = FALSE])]
m1 <- glm(as.formula(paste("death30 ~ band_full +", paste(cov8, collapse=" + "))), data = cc, family = binomial)
m2 <- glm(as.formula(paste("death30 ~ band_full + first_adm +", paste(cov8, collapse=" + "))), data = cc, family = binomial)
f <- function(m, t) { b<-coef(m)[t]; s<-sqrt(vcov(m)[t,t]); sprintf("%.3f (%.3f-%.3f)", exp(b), exp(b-1.96*s), exp(b+1.96*s)) }
cat("without the indicator (22,197): 142-145", f(m1,"band_full142-145"), "\n")
cat("with the first-admission indicator: 142-145", f(m2,"band_full142-145"),
    " | first_adm", f(m2,"first_adm"), "\n")
cat("n =", nrow(cc), " events =", sum(cc$death30), "\n")

cat("\n---- done ----\n")
