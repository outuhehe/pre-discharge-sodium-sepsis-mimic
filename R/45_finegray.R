# ============================================================
# 16_finegray.R  --  competing-risk analysis of 30-day readmission
#   event 1 = readmission; competing event 2 = death within 30 days without readmission
#   output: 30-day CIF by band and Fine-Gray subdistribution HR
# ============================================================
# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({
  library(data.table); library(survival); library(cmprsk)
})
source("R/00_config.R")

pf <- fread(file.path(DIR_OUT, "t1_pf_v3.csv"), encoding = "UTF-8", na.strings = c("", "NA", "NULL"))
rd <- fread(file.path(DIR_OUT, "t1_readm.csv"), encoding = "UTF-8", na.strings = c("", "NA", "NULL"))
nh <- fread(file.path(DIR_OUT, "na_hosp.csv"), encoding = "UTF-8", na.strings = c("", "NA", "NULL"))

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

d <- merge(pf, rd[, .(hadm_id, readm30, readm_days, comp30)], by = "hadm_id", all.x = TRUE)
d <- merge(d, nh[, .(hadm_id, days_to_death)], by = "hadm_id", all.x = TRUE)

# ---- construct competing-risk time and status ----
d[, dth_day := fifelse(death30 == 1, days_to_death, NA_real_)]
d[, ftime := pmin(30, fifelse(readm30 == 1, readm_days, Inf),
                      fifelse(!is.na(dth_day), dth_day, Inf))]
d[!is.finite(ftime), ftime := 30]
d[, fstatus := fifelse(readm30 == 1, 1L,
                fifelse(death30 == 1, 2L, 0L))]

cat("=== 0. event composition ===\n")
print(d[, .(n = .N, readm = sum(fstatus == 1), death_no_readm = sum(fstatus == 2),
            censored = sum(fstatus == 0))])
cat("readmission in the full cohort:", sprintf("%.2f%%", 100*mean(d$readm30)), "\n")
cat("readmitted among those who died:", d[death30 == 1 & readm30 == 1, .N], "/", d[death30 == 1, .N], "\n")

# ---- 1. 30-day CIF by band ----
cat("\n=== 1. 30-day readmission cumulative incidence (Aalen-Johansen) ===\n")
ci <- cuminc(d$ftime, d$fstatus, group = d$band)
nm <- names(ci)
for (g in levels(d$band)) {
  key <- nm[startsWith(nm, paste0(g, " ")) & grepl(" 1$", nm)]
  if (length(key)) {
    row <- ci[[key[1]]]
    idx <- which(row$time <= 30)
    cif <- if (length(idx)) row$est[max(idx)] else 0
    cat(sprintf("%-9s CIF=%.2f%%\n", g, 100*cif))
  } else cat(g, "no key\n")
}

# ---- 2. Fine-Gray ----
cat("\n=== 2. Fine-Gray subdistribution HR (failcode=1 readmission) ===\n")
cc <- d[complete.cases(d[, c(COVARS, "ftime", "fstatus"), with = FALSE])]
cat("n =", nrow(cc), " readmission =", sum(cc$fstatus == 1), " competing death =", sum(cc$fstatus == 2), "\n")

X <- model.matrix(~ band + anchor_age + gender_m + charlson + sofa_max +
                    vent_invasive + vent_noninvasive + rrt_any + careunit_grp +
                    los_hosp + is_home + cr + hb, data = cc)
X <- X[, -1, drop = FALSE]

set.seed(20261206)
fit <- crr(ftime = cc$ftime, fstatus = cc$fstatus, cov1 = X,
           failcode = 1, cencode = 0)
s <- summary(fit)
co <- s$coef
ci95 <- s$conf.int
labs <- c("<136", "136-137", "142-145", ">145")
for (i in seq_len(nrow(co))) {
  cat(sprintf("%-10s sHR=%.2f (%.2f-%.2f) p=%.4f\n", labs[i],
              co[i, "exp(coef)"], ci95[i, 3], ci95[i, 4], co[i, "p-value"]))
}

# ---- 3. comparator: standard logistic (with its known competing-event bias) ----
cat("\n=== 3. comparator: standard logistic (deaths treated as non-events) ===\n")
m <- glm(as.formula(paste("readm30 ~ band +", paste(COVARS, collapse = " + "))),
         data = cc, family = binomial)
cf <- summary(m)$coefficients
for (t in grep("^band", rownames(cf))) {
  cat(sprintf("%-24s OR=%.2f (%.2f-%.2f)\n", rownames(cf)[t],
              exp(cf[t,"Estimate"]),
              exp(cf[t,"Estimate"] - 1.96*cf[t,"Std. Error"]),
              exp(cf[t,"Estimate"] + 1.96*cf[t,"Std. Error"])))
}

# ---- 4. descriptive rate among survivors only ----
cat("\n=== 4. note on the denominator ===\n")
surv_n <- d[death30 == 0, .N]
cat("survived to 30 days:", surv_n, " readmitted among them:", d[death30 == 0 & readm30 == 1, .N],
    sprintf(" = %.2f%%\n", 100*d[death30 == 0 & readm30 == 1, .N]/surv_n))
cat("with the full-cohort denominator of 18,467: ", sprintf("%.2f%%\n", 100*mean(d$readm30)))

cat("\n---- done ----\n")
