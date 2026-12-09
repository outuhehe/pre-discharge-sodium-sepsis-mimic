suppressPackageStartupMessages({library(data.table)})
source("R/00_config.R")
cat("cmprsk:", requireNamespace("cmprsk", quietly=TRUE), " survival:", requireNamespace("survival", quietly=TRUE), "\n")

v <- fread(file.path(DIR_OUT, "t1_pf_v3_akifix.csv"), na.strings = c("", "NA", "NULL"))
h <- fread(file.path(DIR_OUT, "na_hosp.csv"), na.strings = c("", "NA", "NULL"))
r <- fread(file.path(DIR_OUT, "t1_readm.csv"), na.strings = c("", "NA", "NULL"))
y <- fread(file.path(DIR_OUT, "r44_hadm_year.csv"), na.strings = c("", "NA", "NULL"))
py <- unique(y, by = "hadm_id")
d <- merge(v, h[, .(hadm_id, death90, death365, pre_peak, nadir_na, peak_na, n_na)], by = "hadm_id", all.x = TRUE)
d <- merge(d, r[, .(hadm_id, readm30, comp30)], by = "hadm_id", all.x = TRUE)
d <- merge(d, py, by = "hadm_id", all.x = TRUE)
cat("n:", nrow(d), "death30:", sum(d$death30), "na_adm avail:", sum(!is.na(d$na_adm)),
    "pre_peak avail:", sum(!is.na(d$pre_peak)), "year NA:", sum(is.na(d$anchor_year_group)), "\n")

ab <- function(x) as.integer(toupper(as.character(x)) %in% c("T", "TRUE", "1"))
d[, `:=`(is_home = ab(is_home), vent_invasive = ab(vent_invasive), vent_noninvasive = ab(vent_noninvasive),
         rrt_any = ab(rrt_any), vaso_any = ab(vaso_any), gender_m = as.integer(gender == "M"))]
d[, careunit_grp := fifelse(grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
d[, careunit_grp := factor(careunit_grp, levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]
lv <- c("138-141", "<136", "136-137", "142-145", ">145")
d[, bandN := factor(fcase(na < 136, "<136", na >= 136 & na <= 137, "136-137",
                          na >= 138 & na <= 141, "138-141", na >= 142 & na <= 145, "142-145",
                          na > 145, ">145"), levels = lv)]
cv <- setdiff(COVARS, "is_home")
cv2 <- setdiff(cv, "is_home")
R <- function(m, rn = "bandN142-145") {
  b <- summary(m)$coefficients
  if (!rn %in% rownames(b)) return(c(NA, NA, NA, NA))
  c(exp(b[rn,1]), exp(b[rn,1]-1.96*b[rn,2]), exp(b[rn,1]+1.96*b[rn,2]), b[rn,4])
}
rhs <- paste(cv2, collapse = " + ")
fit <- function(data, y = "death30", extra = NULL, band_var = "bandN") {
  f <- paste(y, "~", band_var, "+", rhs, if (!is.null(extra)) paste("+", extra) else "")
  glm(as.formula(f), data = data, family = binomial)
}
out <- data.table()
add <- function(label, n, ev, o) out <<- rbind(out, data.table(item = label, n = n, events = ev,
  OR = round(o[1],2), lo = round(o[2],2), hi = round(o[3],2), p = signif(o[4],3)))

cc <- d[complete.cases(d[, c("death30","bandN",cv2), with = FALSE])]
add("main 30d", nrow(cc), sum(cc$death30), R(fit(cc)))

d1 <- d[!is.na(na_adm)]
d1 <- d1[complete.cases(d1[, c("death30","bandN",cv2,"na_adm"), with = FALSE])]
m1 <- fit(d1, extra = "na_adm"); add("with admission sodium", nrow(d1), sum(d1$death30), R(m1))
b <- summary(m1)$coefficients
cat(sprintf("na_adm itself: %.4f (%.4f-%.4f) p=%.3f\n", exp(b["na_adm",1]),
  exp(b["na_adm",1]-1.96*b["na_adm",2]), exp(b["na_adm",1]+1.96*b["na_adm",2]), b["na_adm",4]))

d2 <- d[!is.na(nadir_na) & !is.na(peak_na) & nadir_na >= 135 & peak_na <= 145]
d2 <- d2[complete.cases(d2[, c("death30","bandN",cv2), with = FALSE])]
add("sodium never left 135-145", nrow(d2), sum(d2$death30), R(fit(d2)))

d3 <- d[!is.na(pre_peak)]
d3 <- d3[complete.cases(d3[, c("death30","bandN",cv2,"pre_peak"), with = FALSE])]
m3 <- fit(d3, extra = "pre_peak"); add("with earlier peak", nrow(d3), sum(d3$death30), R(m3))

d4 <- cc[!is.na(n_na)]
d4[, n_per_day := n_na / pmax(los_hosp, 0.25)]
d4 <- d4[is.finite(n_per_day)]
m4 <- fit(d4, extra = "n_per_day"); add("with sodium measurement rate", nrow(d4), sum(d4$death30), R(m4))
m4b <- fit(d4, extra = "n_na"); add("with sodium measurement count", nrow(d4), sum(d4$death30), R(m4b))

for (yy in c("death90", "death365")) {
  dx <- d[complete.cases(d[, c(yy,"bandN",cv2), with = FALSE])]
  add(yy, nrow(dx), sum(dx[[yy]]), R(fit(dx, y = yy)))
}

ord <- copy(cc)
ord[, bandO := as.integer(bandN)]
add("ordinal 5 bands", nrow(ord), sum(ord$death30), R(fit(ord, band_var = "bandO"), "bandO"))
up <- ord[bandN != "<136" & bandN != "136-137"]
up[, bandO2 := as.integer(factor(as.character(bandN), levels = c("138-141","142-145",">145")))]
add("ordinal upper 3 bands", nrow(up), sum(up$death30), R(fit(up, band_var = "bandO2"), "bandO2"))

lo <- cc[na < 140]; mlo <- glm(as.formula(paste("death30 ~ na +", rhs)), data = lo, family = binomial)
add("per mmol below 140", nrow(lo), sum(lo$death30), R(mlo, "na"))
hi <- cc[na >= 140]; mhi <- glm(as.formula(paste("death30 ~ na +", rhs)), data = hi, family = binomial)
add("per mmol at/above 140", nrow(hi), sum(hi$death30), R(mhi, "na"))
inb <- cc[bandN == "142-145"]; mib <- glm(as.formula(paste("death30 ~ na +", rhs)), data = inb, family = binomial)
add("per mmol inside 142-145", nrow(inb), sum(inb$death30), R(mib, "na"))

# ---- period split (two eras) ----
d[, era := fifelse(anchor_year_group %in% c("2008 - 2010","2011 - 2013"), "2008-2013",
                   fifelse(anchor_year_group %in% c("2014 - 2016","2017 - 2019","2020 - 2022"), "2014-2022", NA_character_))]
cat("era NA:", sum(is.na(d$era)), "\n")
for (e in c("2008-2013","2014-2022")) {
  de <- d[era == e]
  de <- de[complete.cases(de[, c("death30","bandN",cv2), with = FALSE])]
  add(paste("period", e), nrow(de), sum(de$death30), R(fit(de)))
}
dp <- d[!is.na(era)]
dp <- dp[complete.cases(dp[, c("death30","bandN",cv2,"era"), with = FALSE])]
mi <- glm(as.formula(paste("death30 ~ bandN*era +", rhs)), data = dp, family = binomial)
m0 <- glm(as.formula(paste("death30 ~ bandN + era +", rhs)), data = dp, family = binomial)
cat(sprintf("interaction LR p (band x era): %.3f\n", anova(m0, mi, test = "LRT")$`Pr(>Chi)`[2]))

# ---- subgroups ----
sub <- list(age65 = function(x) x$anchor_age >= 65, male = function(x) x$gender_m == 1,
            home = function(x) x$is_home == 1, sofa8 = function(x) x$sofa_max >= 8,
            aki2 = function(x) x$aki_max >= 2, vaso = function(x) x$vaso_any == 1)
ints <- data.table(group = character(), p = numeric())
for (k in names(sub)) {
  cc[, flag := sub[[k]](.SD)]
  for (vflag in c(TRUE, FALSE)) {
    ds <- cc[flag == vflag]
    add(sprintf("subgroup %s=%s", k, vflag), nrow(ds), sum(ds$death30), R(fit(ds)))
  }
  mi2 <- glm(as.formula(paste("death30 ~ bandN*flag +", rhs)), data = cc, family = binomial)
  m02 <- glm(as.formula(paste("death30 ~ bandN + flag +", rhs)), data = cc, family = binomial)
  p_int <- anova(m02, mi2, test = "LRT")$`Pr(>Chi)`[2]
  ints <- rbind(ints, data.table(group = k, p = p_int))
  cat(sprintf("interaction p (band x %s): %.3f\n", k, p_int))
}
cc[, flag := NULL]

# ---- readmission / composite ----
dc <- d[complete.cases(d[, c("readm30","comp30","bandN",cv2), with = FALSE])]
add("readmission 30d (logistic)", nrow(dc), sum(dc$readm30), R(fit(dc, y = "readm30")))
add("composite 30d (logistic)", nrow(dc), sum(dc$comp30), R(fit(dc, y = "comp30")))

fwrite(ints, file.path(DIR_OUT, "subgroup_interactions.csv"))
print(out)
fwrite(out, file.path(DIR_OUT, "rerun_all_B46.csv"))
cat("\n---- 68 done ----\n")
