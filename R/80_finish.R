## 69_finish.R  --  five-group fit, whole-range slope, readmission sHR (new frame)
suppressPackageStartupMessages({library(data.table); library(survival)})
source("R/00_config.R")

pf  <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
na  <- as.data.table(fread(file.path(DIR_OUT, "na_hosp.csv")))[, .(hadm_id, nadir_na, peak_na, n_na, death90, death365)]
rd  <- as.data.table(fread(file.path(DIR_OUT, "t1_readm.csv")))[, .(hadm_id, readm_time, readm30, readm_days, comp30)]
yr  <- as.data.table(fread(file.path(DIR_OUT, "r44_hadm_year.csv")))[, .(hadm_id, anchor_year_group)]

ak  <- as.data.table(fread(file.path(DIR_OUT, "t1_pf_v3_akifix.csv")))[, .(hadm_id, na_adm, aki_max, vaso_any)]
d <- merge(pf, ak, by = "hadm_id", all.x = TRUE)
d <- merge(d, na, by = "hadm_id", all.x = TRUE)
d <- merge(d, rd, by = "hadm_id", all.x = TRUE)
d <- merge(d, yr, by = "hadm_id", all.x = TRUE)
d[, band138 := fcase(na < 136, "<136",
                     na >= 136 & na <= 137, "136-137",
                     na >= 138 & na <= 141, "138-141",
                     na >= 142 & na <= 145, "142-145",
                     na > 145, ">145")]
d[, band138 := relevel(factor(band138, levels = c("138-141","136-137","142-145","<136",">145")), ref = "138-141")]
d[, home := as.integer(is_home)]
d[, male := as.integer(gender_m)]
d[, sofa := as.numeric(sofa_max)]
d[, vaso := as.integer(vaso_any)]
d[, aki := as.integer(aki_max)]

cov <- setdiff(COVARS, "is_home")   # 11
stopifnot(all(c("na","band138","death30",cov) %in% names(d)))
cc <- d[complete.cases(d[, c("na","band138","death30",cov), with = FALSE])]

fit1 <- function(dd, rhs = "band138") {
  f <- as.formula(paste("death30 ~", rhs, "+", paste(cov, collapse = "+")))
  m <- glm(f, data = dd, family = binomial)
  b <- coef(m); v <- vcov(m)
  k <- grep("band138142-145", names(b))
  est <- exp(b[k]); se <- sqrt(v[k,k])
  c(exp(b[k]), exp(b[k]-1.96*se), exp(b[k]+1.96*se), summary(m)$coef[k,4], nobs(m))
}
R <- function(x) sprintf("%.2f (%.2f-%.2f) p=%.3g n=%d", x[1], x[2], x[3], x[4], as.integer(x[5]))

## --- whole-range continuous slope
f2 <- as.formula(paste("death30 ~ na +", paste(cov, collapse = "+")))
m2 <- glm(f2, data = cc, family = binomial)
b2 <- coef(m2); s2 <- sqrt(vcov(m2)["na","na"])
cat("whole-range per mmol:", sprintf("%.3f (%.3f-%.3f) p=%.3g", exp(b2["na"]),
    exp(b2["na"]-1.96*s2), exp(b2["na"]+1.96*s2), summary(m2)$coef["na",4]), "\n")

## --- five anchor-year groups
ord <- c("2008 - 2010","2011 - 2013","2014 - 2016","2017 - 2019","2020 - 2022")
for (g in ord) {
  dd <- cc[anchor_year_group == g]
  cat(g, "n", nrow(dd), "d", sum(dd$death30),
      "share142", sprintf("%.1f", 100*mean(dd$band138 == "142-145")),
      "meanNa", sprintf("%.2f", mean(dd$na)),
      "est", tryCatch(R(fit1(dd)), error = function(e) "NA"), "\n", sep = " | ")
}

## --- period (two blocks) sanity
for (blk in c("early","late")) {
  dd <- cc[if (blk == "early") anchor_year_group %in% ord[1:2] else anchor_year_group %in% ord[3:5]]
  cat("period", blk, "n", nrow(dd), "d", sum(dd$death30), R(fit1(dd)), "\n")
}

## --- readmission sHR (Fine-Gray), death as competing event
es <- cc[!is.na(readm_time)]
es[, readm_time := as.numeric(readm_time)]
es <- es[readm_time > 0]
es[, fstat := fcase(readm30 == 1, 1L, death30 == 1, 2L, default = 0L)]
if (requireNamespace("cmprsk", quietly = TRUE)) {
  X <- model.matrix(as.formula(paste("~ band138 +", paste(cov, collapse = "+"))), data = es)[, -1]
  set.seed(1)
  cr <- cmprsk::crr(ftime = es$readm_time, fstatus = es$fstat, cov1 = X, failcode = 1, cencode = 0)
  nm <- colnames(X); k <- grep("band138142-145", nm)
  cat("readmission sHR 142-145:", sprintf("%.2f (%.2f-%.2f) p=%.3f",
      exp(cr$coef[k]), exp(cr$coef[k]-1.96*sqrt(cr$var[k,k])), exp(cr$coef[k]+1.96*sqrt(cr$var[k,k])), 2*pnorm(-abs(cr$coef[k]/sqrt(cr$var[k,k])))), "\n")
}
cat("---- 69 done ----\n")
