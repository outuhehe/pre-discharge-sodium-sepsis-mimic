# ============================================================
# 12_ext_analyses.R  --  T1 v3 extended analyses
# Five parts: (1) reproduce the primary model (2) add admission sodium (3) shift the reference band to 139-141 (4) subgroups and interactions (5) E-value
# Discipline: numbers come from this script's own output only; existing estimates are never changed, only new ones added
# ============================================================
suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")

pf <- fread(file.path(DIR_OUT, "t1_pf_v3_akifix.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"))

as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T","TRUE","1"))
pf[, `:=`(is_home = as_bool(is_home), vent_invasive = as_bool(vent_invasive),
          vent_noninvasive = as_bool(vent_noninvasive), rrt_any = as_bool(rrt_any),
          vaso_any = as_bool(vaso_any), gender_m = as.integer(gender == "M"))]

pf[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pf[, careunit_grp := factor(careunit_grp,
      levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]

pf[, band := factor(band, levels = BAND_LEVELS)]
pf[, band := relevel(band, ref = BAND_REF)]

cat("== rows:", nrow(pf), " events:", sum(pf$death30), "\n")

# ---------------- shared: fit and pull the OR ----------------
base_rhs <- paste(COVARS, collapse = " + ")

fit_or <- function(d, extra = NULL, ref = NULL) {
  rhs <- base_rhs
  if (!is.null(extra)) rhs <- paste(rhs, extra, sep = " + ")
  f <- as.formula(paste("death30 ~ band +", rhs))
  m <- glm(f, data = d, family = binomial)
  b <- coef(m); s <- summary(m)$coefficients[, "Std. Error"]
  out <- data.table(term = names(b), est = exp(b),
                    lo = exp(b - 1.96*s), hi = exp(b + 1.96*s),
                    p = summary(m)$coefficients[, "Pr(>|z|)"])
  out[grepl("^band", term)]
}

fmt <- function(x) sprintf("%.2f", x)
show <- function(dt, lab) {
  cat("\n----", lab, "----\n")
  dt[, row := sprintf("%-28s %5.2f (%5.2f-%5.2f)  p=%s",
                      term, est, lo, hi, formatC(p, format = "e", digits = 2))]
  cat(paste(dt$row, collapse = "\n"), "\n")
  invisible(dt)
}

# ---------------- 1) reproduce the primary model (assert the definitions agree) ----------------
d_main <- pf[complete.cases(pf[, ..COVARS])]
cat("\n== complete cases:", nrow(d_main), " events:", sum(d_main$death30), "\n")
r1 <- fit_or(d_main)
show(r1, "1) primary model (complete cases)")
ref_expected <- c("1.179","1.426","1.799","3.066")
got <- fmt(r1$est[match(paste0("band", c("136-138","142-145","<136",">145")), r1$term)])
cat("reproduction check: expected", paste(ref_expected, collapse = "/"), " observed", paste(got, collapse = "/"), "\n")

# ---------------- 2) additional adjustment for admission sodium ----------------
cat("\n== na_adm coverage:", sum(!is.na(pf$na_adm)), "/", nrow(pf), "\n")
d2 <- pf[complete.cases(pf[, c(COVARS, "na_adm"), with = FALSE])]
cat("== complete cases after adding na_adm:", nrow(d2), " events:", sum(d2$death30), "\n")
r2 <- fit_or(d2, extra = "na_adm")
show(r2, "2a) additional adjustment for admission sodium (continuous, per mmol/L)")

m2 <- glm(as.formula(paste("death30 ~ band +", base_rhs, "+ na_adm")), data = d2, family = binomial)
cat(sprintf("admission sodium itself: OR=%.3f (%.3f-%.3f) p=%.4f\n",
            exp(coef(m2)["na_adm"]),
            exp(coef(m2)["na_adm"] - 1.96*summary(m2)$coefficients["na_adm","Std. Error"]),
            exp(coef(m2)["na_adm"] + 1.96*summary(m2)$coefficients["na_adm","Std. Error"]),
            summary(m2)$coefficients["na_adm","Pr(>|z|)"]))

# 2b split bands plus admission sodium
pf[, band2 := fifelse(na >= 142 & na <= 143, "142-143",
              fifelse(na >= 144 & na <= 145, "144-145", as.character(band)))]
pf[, band2 := factor(band2, levels = c("<136","136-137","138-141","142-143","144-145",">145"))]
pf[, band2 := relevel(band2, ref = "138-141")]
d2b <- pf[complete.cases(pf[, c(COVARS, "na_adm"), with = FALSE])]
m2b <- glm(as.formula(paste("death30 ~ band2 +", base_rhs, "+ na_adm")), data = d2b, family = binomial)
b <- coef(m2b); s <- summary(m2b)$coefficients[, "Std. Error"]
cat("\n---- 2b) split bands plus admission sodium ----\n")
for (t in c("band2142-143","band2144-145",">145")) {
  nm <- if (t == ">145") "band2>145" else t
  if (nm %in% names(b)) cat(sprintf("%-14s %.2f (%.2f-%.2f) p=%.4f\n",
      nm, exp(b[nm]), exp(b[nm]-1.96*s[nm]), exp(b[nm]+1.96*s[nm]),
      summary(m2b)$coefficients[nm,"Pr(>|z|)"]))
}

# ---------------- 3) move the reference band to 138-142 ----------------
pf[, band3 := fifelse(na < 136, "<136",
              fifelse(na < 138, "136-137",
              fifelse(na <= 142, "138-142",
              fifelse(na <= 145, "143-145", ">145"))))]
pf[, band3 := factor(band3, levels = c("<136","136-137","138-142","143-145",">145"))]
pf[, band3 := relevel(band3, ref = "138-142")]
d3 <- pf[complete.cases(pf[, ..COVARS])]
m3 <- glm(as.formula(paste("death30 ~ band3 +", base_rhs)), data = d3, family = binomial)
b3 <- coef(m3); s3 <- summary(m3)$coefficients[, "Std. Error"]
cat("\n---- 3) reference band shifted to 138-142 (aligned with Thongprayoon) ----\n")
cat("n =", nrow(d3), " events =", sum(d3$death30), "\n")
for (nm in grep("^band3", names(b3), value = TRUE)) {
  cat(sprintf("%-14s %.2f (%.2f-%.2f) p=%.4f\n",
      nm, exp(b3[nm]), exp(b3[nm]-1.96*s3[nm]), exp(b3[nm]+1.96*s3[nm]),
      summary(m3)$coefficients[nm,"Pr(>|z|)"]))
}

# 3b reference 138-142, exposure split into 143-144 and 145
pf[, band3b := fifelse(na < 136, "<136",
               fifelse(na < 138, "136-137",
               fifelse(na <= 142, "138-142",
               fifelse(na == 143 | na == 144, "143-144", ">=145"))))]
pf[, band3b := factor(band3b, levels = c("<136","136-137","138-142","143-144",">=145"))]
pf[, band3b := relevel(band3b, ref = "138-142")]
d3b <- pf[complete.cases(pf[, ..COVARS])]
m3b <- glm(as.formula(paste("death30 ~ band3b +", base_rhs)), data = d3b, family = binomial)
b3b <- coef(m3b); s3b <- summary(m3b)$coefficients[, "Std. Error"]
cat("\n---- 3b) reference 138-142, with 143-144 and >=145 reported separately ----\n")
for (nm in grep("^band3b", names(b3b), value = TRUE)) {
  cat(sprintf("%-14s %.2f (%.2f-%.2f) p=%.4f\n",
      nm, exp(b3b[nm]), exp(b3b[nm]-1.96*s3b[nm]), exp(b3b[nm]+1.96*s3b[nm]),
      summary(m3b)$coefficients[nm,"Pr(>|z|)"]))
}

# ---------------- 4) subgroups and interactions ----------------
cat("\n==== 4) subgroups (primary model definitions, no na_adm) ====\n")
pf[, `:=`(age65 = as.integer(anchor_age >= 65),
          sofa8 = as.integer(sofa_max >= 8),
          aki2  = as.integer(aki_max >= 2))]
d_main <- pf[complete.cases(pf[, ..COVARS])]   # rebuilt to carry the new columns
sub_rhs <- paste(setdiff(COVARS, "is_home"), collapse = " + ")

subs <- list(
  list(v = "age65",     lab = "age >=65",    lv = c(0,1), nm = c("<65","65+")),
  list(v = "gender_m",  lab = "sex",         lv = c(0,1), nm = c("female","male")),
  list(v = "is_home",   lab = "disposition", lv = c(0,1), nm = c("not home","home")),
  list(v = "sofa8",     lab = "SOFA >=8",    lv = c(0,1), nm = c("SOFA<8","SOFA8+")),
  list(v = "aki2",      lab = "AKI stage>=2",lv = c(0,1), nm = c("AKI0-1","AKI2-3")),
  list(v = "vaso_any",  lab = "vasopressor", lv = c(0,1), nm = c("no","yes"))
)

res <- list()
for (s in subs) {
  for (k in seq_along(s$lv)) {
    dd <- d_main[get(s$v) == s$lv[k]]
    if (nrow(dd) < 200 || sum(dd$death30) < 20) {
      cat(sprintf("%-14s %-10s n=%5d ev=%3d  -- too few events, skipped\n", s$lab, s$nm[k], nrow(dd), sum(dd$death30)))
      next
    }
    mm <- try(glm(as.formula(paste("death30 ~ band +", sub_rhs)), data = dd, family = binomial), silent = TRUE)
    if (inherits(mm, "try-error")) { cat(sprintf("%-14s %-10s fit failed\n", s$lab, s$nm[k])); next }
    bb <- coef(mm); ss <- summary(mm)$coefficients[, "Std. Error"]
    for (tr in c("band142-145","band144-145")) {
      if (!(tr %in% names(bb))) next
      res[[length(res)+1]] <- data.table(
        subgroup = s$lab, level = s$nm[k], term = sub("^band","",tr),
        n = nrow(dd), ev = sum(dd$death30),
        est = exp(bb[tr]), lo = exp(bb[tr]-1.96*ss[tr]), hi = exp(bb[tr]+1.96*ss[tr]),
        p = summary(mm)$coefficients[tr,"Pr(>|z|)"])
    }
  }
}
# the 142-145 split is outside the main band, so it is fitted separately with band2
pf[, band2 := fifelse(na >= 142 & na <= 143, "142-143",
              fifelse(na >= 144 & na <= 145, "144-145", as.character(band)))]
pf[, band2 := factor(band2, levels = c("<136","136-138","139-141","142-143","144-145",">145"))]
pf[, band2 := relevel(band2, ref = "139-141")]
d_split <- pf[complete.cases(pf[, ..COVARS])]
for (s in subs) {
  for (k in seq_along(s$lv)) {
    dd <- d_split[get(s$v) == s$lv[k]]
    if (nrow(dd) < 200 || sum(dd$death30) < 20) next
    mm <- try(glm(as.formula(paste("death30 ~ band2 +", sub_rhs)), data = dd, family = binomial), silent = TRUE)
    if (inherits(mm, "try-error")) next
    bb <- coef(mm); ss <- summary(mm)$coefficients[, "Std. Error"]
    for (tr in c("band2144-145")) {
      if (!(tr %in% names(bb))) next
      res[[length(res)+1]] <- data.table(
        subgroup = s$lab, level = s$nm[k], term = "144-145",
        n = nrow(dd), ev = sum(dd$death30),
        est = exp(bb[tr]), lo = exp(bb[tr]-1.96*ss[tr]), hi = exp(bb[tr]+1.96*ss[tr]),
        p = summary(mm)$coefficients[tr,"Pr(>|z|)"])
    }
  }
}
resdt <- rbindlist(res, fill = TRUE)
print(resdt[, .(subgroup, level, term, n, ev,
                or = sprintf("%.2f (%.2f-%.2f)", est, lo, hi))], nrows = 100)

# interaction LRT
cat("\n---- interaction test (band x subgroup, LRT) ----\n")
for (s in subs) {
  m0 <- glm(as.formula(paste("death30 ~ band +", sub_rhs, "+", s$v)), data = d_main, family = binomial)
  m1 <- glm(as.formula(paste("death30 ~ band *", s$v, "+", sub_rhs)), data = d_main, family = binomial)
  a <- anova(m0, m1, test = "LRT")
  cat(sprintf("%-14s LRT p = %.4f\n", s$lab, a$`Pr(>Chi)`[2]))
}

fwrite(resdt, file.path(DIR_OUT, "r12_subgroups_b33.csv"))

# ---------------- 5) E-value ----------------
cat("\n==== 5) E-value (VanderWeele; a 4.6% outcome is treated as rare, so RR is about OR) ====\n")
ev <- function(est, lo = NA, hi = NA, rare = TRUE) {
  rr  <- if (rare) est else sqrt(est)
  rrl <- if (rare) lo  else sqrt(lo)
  rrh <- if (rare) hi  else sqrt(hi)
  f <- function(x) if (is.na(x) || x < 1) NA_real_ else x + sqrt(x*(x-1))
  c(point = f(rr), ci = if (is.na(rrl) || rrl <= 1) 1 else f(rrl))
}
rp <- fread(file.path(DIR_OUT, "refit_primary.csv"))
get1 <- function(mm, ll) {
  z <- rp[model == mm & level == ll]
  if (nrow(z) != 1) stop(paste("missing refit row:", mm, ll))
  z[, .(est = OR, lo = lo, hi = hi)]
}
a145 <- get1("A: ref 138-141, no disposition", "142-145")
d144 <- get1("D: split, ref 138-141, no disposition", "144-145")
d142 <- get1("D: split, ref 138-141, no disposition", "142-143")
a145h <- get1("A: ref 138-141, no disposition", ">145")
targets <- data.table(
  band = c("142-145","144-145","142-143",">145"),
  est  = c(a145$est, d144$est, d142$est, a145h$est),
  lo   = c(a145$lo,  d144$lo,  d142$lo,  a145h$lo),
  hi   = c(a145$hi,  d144$hi,  d142$hi,  a145h$hi))
targets[, `:=`(ev_rare = ev(est, lo, hi, TRUE)[1],
               ev_rare_ci = ev(est, lo, hi, TRUE)[2],
               ev_sqrt = ev(est, lo, hi, FALSE)[1],
               ev_sqrt_ci = ev(est, lo, hi, FALSE)[2]), by = band]
print(targets[, .(band, est, lo, hi,
                  ev_rare = round(ev_rare,2), ev_rare_ci = round(ev_rare_ci,2),
                  ev_sqrt = round(ev_sqrt,2), ev_sqrt_ci = round(ev_sqrt_ci,2))])
fwrite(targets, file.path(DIR_OUT, "r12_evalue_b33.csv"))

cat("\n== done ==\n")
