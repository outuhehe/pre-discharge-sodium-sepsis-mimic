# ============================================================
# 30_reband_support.R  --  supporting estimates for the new A and B bands
# Output: MI OR, cluster-robust OR, absolute risk and E-value for 143-145 / 142 / 142-145;
#         used to backfill Table 2 and the main text
# Requires: 29 has reproduced the original five bands (1.426 / 1.135-1.792) under the same definitions
# ============================================================
# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({
  library(data.table); library(mice); library(sandwich); library(lmtest)
})
source("R/00_config.R")

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
stopifnot(nrow(pf) == N_EXPECT_FIRST, sum(pf$death30) == EV_EXPECT_FIRST)
hdr <- function(x) cat("\n", strrep("=", 66), "\n", x, "\n", strrep("=", 66), "\n", sep = "")
f_cov <- paste(COVARS, collapse = " + ")

# A frame six bands
pf[, bandA := fifelse(na <  136, "<136",
               fifelse(na <  139, "136-138",
               fifelse(na <= 141, "139-141",
               fifelse(na == 142, "142",
               fifelse(na <= 145, "143-145", ">145")))))]
A_LV <- c("<136", "136-138", "139-141", "142", "143-145", ">145")

# ---------- 1. absolute risk ----------
hdr("1. absolute risk (30-day post-discharge death)")
ar <- pf[, .(n = .N, d = sum(death30), pct = 100 * sum(death30) / .N), by = bandA][order(match(bandA, A_LV))]
print(ar)
r_ref <- ar[bandA == "139-141", pct] / 100
r_142 <- ar[bandA == "142", pct] / 100
r_143 <- ar[bandA == "143-145", pct] / 100
rd  <- r_143 - r_ref
se  <- sqrt(r_143*(1-r_143)/ar[bandA=="143-145", n] + r_ref*(1-r_ref)/ar[bandA=="139-141", n])
cat(sprintf("\n143-145 vs 139-141 : RD = %.2f pp (95%% CI %.2f to %.2f), per 1000 %.1f (%.1f to %.1f)\n",
            100*rd, 100*(rd-1.96*se), 100*(rd+1.96*se), 1000*rd, 1000*(rd-1.96*se), 1000*(rd+1.96*se)))
cat(sprintf("142     vs 139-141 : RD = %.2f pp\n", 100*(r_142 - r_ref)))

# ---------- 2. E-value ----------
hdr("2. E-value (OR scale)")
ev <- function(o) if (o < 1) { o <- 1/o; o + sqrt(o*(o-1)) } else o + sqrt(o*(o-1))
fit0 <- function(d, ref) {
  d <- copy(d); d[, b := factor(bandA, levels = A_LV)]; d[, b := relevel(b, ref = ref)]
  cc <- d[complete.cases(d[, c("death30","b",COVARS), with = FALSE])]
  m <- glm(as.formula(paste("death30 ~ b +", f_cov)), data = cc, family = binomial)
  s <- summary(m)$coefficients; i <- grep("^b", rownames(s))
  data.table(band = sub("^b","",rownames(s)[i]), OR = exp(s[i,1]),
             lo = exp(s[i,1]-1.96*s[i,2]), hi = exp(s[i,1]+1.96*s[i,2]))
}
mA <- fit0(pf, "139-141")
for (b in c("142","143-145",">145")) {
  x <- mA[band == b]
  cat(sprintf("%-8s OR %.2f   E(point) = %.2f   E(CI bound) = %.2f\n", b, x$OR, ev(x$OR), ev(x$lo)))
}

# ---------- 3. cluster-robust SE (hadm-level panel) ----------
hdr("3. cluster-robust SE (all hadm + patient clusters)")
pa <- fread(IN_PANEL_ALL, encoding = "UTF-8", na.strings = c("","NA","NULL"))
nacol <- intersect(c("na","na_last","na_dis"), names(pa))[1]
cat(sprintf("sodium column in the hadm panel = %s; rows %d, events %d\n", nacol, nrow(pa), sum(pa$death30)))
setnames(pa, nacol, "na_v")
pa[, bandA := fifelse(na_v <  136, "<136",
               fifelse(na_v <  139, "136-138",
               fifelse(na_v <= 141, "139-141",
               fifelse(na_v == 142, "142",
               fifelse(na_v <= 145, "143-145", ">145")))))]
as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T","TRUE","1"))
pa[, gender_m := as.integer(gender == "M")]
pa[, is_home          := as_bool(is_home)]
pa[, vent_invasive    := as_bool(vent_invasive)]
pa[, vent_noninvasive := as_bool(vent_noninvasive)]
pa[, rrt_any          := as_bool(rrt_any)]
pa[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICUM|CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pa[, careunit_grp := factor(careunit_grp, levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]
pa[, b := factor(bandA, levels = A_LV)][, b := relevel(b, ref = "139-141")]
pacc <- pa[complete.cases(pa[, c("death30","b",COVARS), with = FALSE])]
cat(sprintf("complete cases: %d rows, %d events\n", nrow(pacc), sum(pacc$death30)))
mp <- glm(as.formula(paste("death30 ~ b +", f_cov)), data = pacc, family = binomial)
ct <- coeftest(mp, vcov. = vcovCL(mp, cluster = ~ subject_id, type = "HC0"))
i <- grep("^b", rownames(ct))
res_cl <- data.table(band = sub("^b","",rownames(ct)[i]),
                     OR = round(exp(ct[i,1]),3),
                     lo = round(exp(ct[i,1]-1.96*ct[i,2]),3),
                     hi = round(exp(ct[i,1]+1.96*ct[i,2]),3))
print(res_cl)

# ---------- 4. multiple imputation (m=20) ----------
hdr("4. multiple imputation m=20 (A frame six bands)")
dat <- as.data.frame(pf[, c("death30","bandA",COVARS), with = FALSE])
names(dat)[2] <- "band"
dat$band <- factor(dat$band, levels = A_LV)
dat$band <- relevel(dat$band, ref = "139-141")
miss_vars <- names(dat)[colSums(is.na(dat)) > 0]
cat("to impute: ", paste(sprintf("%s(%d)", miss_vars, colSums(is.na(dat))[miss_vars]), collapse = ", "), "\n")
meth <- make.method(dat); meth[] <- ""
for (v in miss_vars) meth[v] <- "pmm"
imp <- mice(dat, m = 20, method = meth, seed = 20261206, printFlag = FALSE, maxit = 5)
fits <- lapply(seq_len(20), function(k) glm(as.formula(paste("death30 ~ band +", f_cov)),
                                            data = complete(imp, k), family = binomial))
s <- summary(pool(fits))
i <- grep("^band", s$term); q <- qt(0.975, s$df[i])
res_mi <- data.table(band = sub("^band","",s$term[i]),
                     OR = round(exp(s$estimate[i]),3),
                     lo = round(exp(s$estimate[i]-q*s$std.error[i]),3),
                     hi = round(exp(s$estimate[i]+q*s$std.error[i]),3))
print(res_mi)

# ---------- 5. home-discharge subgroup (crude) ----------
hdr("5. home-discharge subgroup (unadjusted)")
hm <- pf[is_home == 1 & bandA %in% c("139-141","142","143-145"),
         .(n = .N, d = sum(death30)), by = bandA]
print(hm)
hh <- hm[bandA == "143-145"]; h0 <- hm[bandA == "139-141"]
cat(sprintf("143-145 unadjusted OR = %.2f (%d/%d vs %d/%d)\n",
            (hh$d/(hh$n-hh$d))/(h0$d/(h0$n-h0$d)), hh$d, hh$n-hh$d, h0$d, h0$n-h0$d))

hdr("6. summary table")
cat("band      | adjusted OR (95%CI)        | MI OR    | cluster OR\n")
for (b in c("142","143-145")) {
  a <- mA[band == b]; m2 <- res_mi[band == b]; c2 <- res_cl[band == b]
  cat(sprintf("%-9s | %.2f (%.2f-%.2f)   | %.2f (%.2f-%.2f) | %.2f (%.2f-%.2f)\n",
              b, a$OR, a$lo, a$hi, m2$OR, m2$lo, m2$hi, c2$OR, c2$lo, c2$hi))
}
cat("\n== 30 done ==\n")