## 70_finish2.R -- pooled era, 144 split by window, composite/readmission per band
suppressPackageStartupMessages({library(data.table); library(survival); library(cmprsk)})
source("R/00_config.R")

pf <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
ak <- as.data.table(fread(file.path(DIR_OUT, "t1_pf_v3_akifix.csv")))[, .(hadm_id, aki_max, vaso_any)]
nh <- as.data.table(fread(file.path(DIR_OUT, "na_hosp.csv")))[, .(hadm_id, death90, death365)]
rd <- as.data.table(fread(file.path(DIR_OUT, "t1_readm.csv")))[, .(hadm_id, readm_time, readm30, comp30)]
yr <- as.data.table(fread(file.path(DIR_OUT, "r44_hadm_year.csv")))[, .(hadm_id, anchor_year_group)]

d <- Reduce(function(a, b) merge(a, b, by = "hadm_id", all.x = TRUE), list(pf, ak, nh, rd, yr))
d[, band5 := fcase(na < 136, "<136", na <= 137, "136-137", na <= 141, "138-141",
                   na <= 145, "142-145", default = ">145")]
d[, band5 := relevel(factor(band5, levels = c("138-141","136-137","142-145","<136",">145")), ref = "138-141")]
d[, split144 := fcase(na >= 142 & na <= 143, "142-143", na >= 144 & na <= 145, "144-145",
                      na >= 138 & na <= 141, "138-141", default = NA_character_)]
d[, split144 := factor(split144, levels = c("138-141","142-143","144-145"))]
d[, vaso := as.integer(vaso_any)][, aki := as.integer(aki_max)][, male := as.integer(gender_m)]
d[, home := as.integer(is_home)]

cov <- setdiff(COVARS, "is_home")
base <- c("na","death30",cov)
cc <- d[complete.cases(d[, c(base, "band5"), with = FALSE])]

g <- function(dd, y, rhs) {
  f <- as.formula(paste(y, "~", rhs, "+", paste(cov, collapse = "+")))
  m <- glm(f, data = dd, family = binomial)
  b <- coef(m); v <- vcov(m); nm <- names(b)
  out <- lapply(grep(paste0(rhs, ""), nm, value = TRUE), function(term) {
    if (term == "(Intercept)") return(NULL)
    e <- exp(b[term]); s <- sqrt(v[term, term])
    sprintf("%s: %.2f (%.2f-%.2f) p=%.3g n=%d d=%d", term, e, exp(b[term]-1.96*s), exp(b[term]+1.96*s),
            2*pnorm(-abs(b[term]/s)), nobs(m), sum(dd[[y]]))
  })
  unlist(out)
}

cat("=== pooled four groups (excl 2017-2019) ===\n")
dd <- cc[anchor_year_group != "2017 - 2019"]
for (x in g(dd, "death30", "band5")) cat(x, "\n")

cat("=== 144 split, 30d ===\n")
dd <- cc[!is.na(split144)]
for (x in g(dd, "death30", "split144")) cat(x, "\n")

cat("=== 144 split, 90d ===\n")
dd <- d[complete.cases(d[, c(cov, "band5", "death90"), with = FALSE]) & !is.na(split144)]
for (x in g(dd, "death90", "split144")) cat(x, "\n")

cat("=== 144 split, 365d ===\n")
dd <- d[complete.cases(d[, c(cov, "band5", "death365"), with = FALSE]) & !is.na(split144)]
for (x in g(dd, "death365", "split144")) cat(x, "\n")

cat("=== composite 30d, per band (logistic) ===\n")
for (x in g(cc, "comp30", "band5")) cat(x, "\n")

cat("=== readmission sHR per band ===\n")
es <- cc[!is.na(readm_time)]; es[, readm_time := as.numeric(readm_time)]; es <- es[readm_time > 0]
es[, fstat := fcase(readm30 == 1, 1L, death30 == 1, 2L, default = 0L)]
X <- model.matrix(as.formula(paste("~ band5 +", paste(cov, collapse = "+"))), data = es)[, -1]
cr <- crr(ftime = es$readm_time, fstatus = es$fstat, cov1 = X, failcode = 1, cencode = 0)
for (term in grep("band5", colnames(X), value = TRUE)) {
  k <- match(term, colnames(X)); b <- cr$coef[k]; v <- cr$var[k, k]
  cat(sprintf("%s: sHR %.2f (%.2f-%.2f) p=%.3g\n", term, exp(b), exp(b-1.96*sqrt(v)), exp(b+1.96*sqrt(v)), 2*pnorm(-abs(b/sqrt(v)))))
}
cat("---- 70 done ----\n")
