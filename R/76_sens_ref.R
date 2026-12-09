suppressPackageStartupMessages({library(data.table); library(mice); library(sandwich)})
source("R/00_config.R")
cv <- setdiff(COVARS, "is_home")
lv <- c("138-141", "<136", "136-137", "142-145", ">145")

prep <- function(d) {
  d[, bandN := fcase(na < 136, "<136", na >= 136 & na <= 137, "136-137",
                     na >= 138 & na <= 141, "138-141", na >= 142 & na <= 145, "142-145",
                     na > 145, ">145")]
  d[, bandN := factor(bandN, levels = lv)]
  d
}
show <- function(m, rn, label, vc = NULL, n = NULL, ev = NULL) {
  b <- summary(m)$coefficients
  if (is.null(vc)) { est <- b[rn, 1]; se <- b[rn, 2] } else {
    v <- vc[rn, rn]; est <- b[rn, 1]; se <- sqrt(v) }
  cat(sprintf("%-46s n=%s ev=%s  OR %.2f (%.2f-%.2f)\n", label,
              ifelse(is.null(n), "NA", format(n, big.mark = ",")),
              ifelse(is.null(ev), "NA", ev), exp(est), exp(est - 1.96 * se), exp(est + 1.96 * se)))
  invisible(c(exp(est), exp(est + 1.96 * se)))
}

pf <- prep(as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds"))))

cat("=== 1) BUN at discharge ===\n")
d1 <- pf[complete.cases(pf[, c(cv, "bun"), with = FALSE])]
m1 <- glm(as.formula(paste("death30 ~ bandN +", paste(cv, collapse = " + "), "+ bun")), data = d1, family = binomial)
show(m1, "bandN142-145", "with BUN", n = nrow(d1), ev = sum(d1$death30))
b <- summary(m1)$coefficients
cat(sprintf("BUN itself: %.3f (%.3f-%.3f) p=%.2g\n", exp(b["bun",1]),
            exp(b["bun",1]-1.96*b["bun",2]), exp(b["bun",1]+1.96*b["bun",2]), b["bun",4]))

cat("\n=== 2) Admission-level, cluster-robust ===\n")
pa <- fread(file.path(DIR_OUT, "t1_pa.csv"), na.strings = c("", "NA", "NULL"))
ab <- function(x) as.integer(toupper(as.character(x)) %in% c("T", "TRUE", "1"))
pa[, `:=`(is_home = ab(is_home), vent_invasive = ab(vent_invasive), vent_noninvasive = ab(vent_noninvasive),
          rrt_any = ab(rrt_any), gender_m = as.integer(gender == "M"))]
pa[, careunit_grp := fifelse(grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pa[, careunit_grp := factor(careunit_grp, levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]
pa <- prep(pa)
pa1 <- pa[complete.cases(pa[, c(cv), with = FALSE])]
m2 <- glm(as.formula(paste("death30 ~ bandN +", paste(cv, collapse = " + "))), data = pa1, family = binomial)
vc <- vcovCL(m2, cluster = pa1$subject_id, type = "HC0")
show(m2, "bandN142-145", "admission-level, cluster-robust", vc = vc, n = nrow(pa1), ev = sum(pa1$death30))

cat("\n=== 3) 38 same-day records counted as deaths ===\n")
dd <- fread(file.path(DIR_OUT, "t1_died38.csv"))
cat("rows:", nrow(dd), " with dod==discharge day:", sum(dd$dod_minus_disch_days == 0, na.rm = TRUE), "\n")
d3 <- copy(pf)
d3[hadm_id %in% dd[dod_minus_disch_days == 0, hadm_id], death30 := 1L]
d3 <- d3[complete.cases(d3[, c(cv), with = FALSE])]
m3 <- glm(as.formula(paste("death30 ~ bandN +", paste(cv, collapse = " + "))), data = d3, family = binomial)
show(m3, "bandN142-145", "38 same-day as deaths", n = nrow(d3), ev = sum(d3$death30))
show(m3, "bandN>145", "  >145 same-day as deaths")

cat("\n=== 4) Discharged home only, unadjusted ===\n")
dh <- pf[is_home == 1 & !is.na(bandN)]
r <- dh[bandN == "138-141", .(n = .N, dd = sum(death30))]
a <- dh[bandN == "142-145", .(n = .N, dd = sum(death30))]
o <- (a$dd / (a$n - a$dd)) / (r$dd / (r$n - r$dd))
se <- sqrt(1/a$dd + 1/(a$n - a$dd) + 1/r$dd + 1/(r$n - r$dd))
cat(sprintf("home only n=%s ev=%s  crude OR %.2f (%.2f-%.2f)\n", format(nrow(dh), big.mark=","), sum(dh$death30),
            o, exp(log(o) - 1.96*se), exp(log(o) + 1.96*se)))

cat("\n=== 5) MI, outcome withheld from imputation model ===\n")
dat <- pf[, c("death30", "bandN", cv), with = FALSE]
dat$careunit_grp <- as.factor(dat$careunit_grp)
ini <- mice(dat, maxit = 0); meth <- ini$method; meth[c("cr","hb")] <- "pmm"
pred <- ini$predictorMatrix
pred[, "death30"] <- 0
imp <- mice(dat, m = 20, maxit = 5, method = meth, predictorMatrix = pred, seed = 20261208, printFlag = FALSE)
qs <- list()
for (i in 1:20) {
  d <- complete(imp, i)
  m <- glm(as.formula(paste("death30 ~ bandN +", paste(cv, collapse = " + "))), data = d, family = binomial)
  b <- summary(m)$coefficients; i2 <- grep("^bandN", rownames(b))
  qs[[i]] <- data.table(lv = rownames(b)[i2], est = b[i2, 1], se = b[i2, 2])
}
Q <- rbindlist(qs)
for (k in unique(Q$lv)) {
  e <- Q[lv == k, est]; s <- Q[lv == k, se]
  W <- mean(s^2); Bn <- var(e); Tt <- W + (1 + 1/20) * Bn; df <- (19) * (1 + W/((1+1/20)*Bn))^2
  if (k == "bandN142-145") cat(sprintf("MI no outcome 142-145: OR %.2f (%.2f-%.2f)\n", exp(mean(e)),
    exp(mean(e) - qt(0.975, df)*sqrt(Tt)), exp(mean(e) + qt(0.975, df)*sqrt(Tt))))
}
cat("\n---- 66 done ----\n")
