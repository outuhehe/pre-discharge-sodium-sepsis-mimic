# ============================================================
# 32_B_support.R  --  the three supporting columns for the B frame (reference 138-141)
# Output:
#   1) MI (m=20) and cluster-robust OR for 142-145 vs 138-141
#   2) E-value for 142-145 (main analysis reference 138-142 = 1.426; sensitivity reference 138-141)
#   3) absolute risk difference (142-145 vs 138-141)
# Requires: 29 has reproduced the original five bands at 1.426 / 16,696 / 782
# ============================================================
# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({
  library(data.table); library(mice); library(sandwich); library(lmtest)
})
source("R/00_config.R")
pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
stopifnot(nrow(pf) == N_EXPECT_FIRST, sum(pf$death30) == EV_EXPECT_FIRST)
hdr <- function(x) cat("\n", strrep("=", 64), "\n", x, "\n", strrep("=", 64), "\n", sep = "")
f_cov <- paste(COVARS, collapse = " + ")

# ---- B frame five bands: <136 / 136-137 / 138-141 / 142-145 / >145, reference 138-141 ----
B_LV <- c("<136", "136-137", "138-141", "142-145", ">145")
pf[, bandB := fifelse(na <  136, "<136",
               fifelse(na <  138, "136-137",
               fifelse(na <= 141, "138-141",
               fifelse(na <= 145, "142-145", ">145"))))]
stopifnot(!anyNA(pf$bandB))
pf[, bandB := factor(bandB, levels = B_LV)][, bandB := relevel(bandB, ref = "138-141")]

hdr("0. B frame five-band counts (full cohort)")
print(pf[, .(n = .N, deaths = sum(death30), pct = round(100*sum(death30)/.N, 2)),
         by = bandB][order(match(bandB, B_LV))])

# ---- 1. primary model ----
vars_need <- c("death30", "bandB", COVARS)
cc <- pf[complete.cases(pf[, ..vars_need])]
fB <- as.formula(paste("death30 ~ bandB +", f_cov))
m <- glm(fB, data = cc, family = binomial)
s <- summary(m)$coefficients; i <- grep("^bandB", rownames(s))
res <- data.table(
  band = sub("^bandB","",rownames(s)[i]),
  n = as.integer(table(cc$bandB)[sub("^bandB","",rownames(s)[i])]),
  d = as.integer(tapply(cc$death30, cc$bandB, sum)[sub("^bandB","",rownames(s)[i])]),
  OR = round(exp(s[i,1]),3), lo = round(exp(s[i,1]-1.96*s[i,2]),3),
  hi = round(exp(s[i,1]+1.96*s[i,2]),3), p = signif(s[i,4],3))
hdr(sprintf("1. B frame adjusted OR (complete cases %d / events %d)", nrow(cc), sum(cc$death30)))
print(res)

# ---- 2. E-value ----
hdr("2. E-value")
ev <- function(o) { if (o < 1) o <- 1/o; o + sqrt(o*(o-1)) }
x <- res[band == "142-145"]
cat(sprintf("142-145 (ref 138-141, OR %.3f): E point = %.2f, E(CI lower %.3f) = %.2f\n",
            x$OR, ev(x$OR), x$lo, ev(x$lo)))
# the 1.426 for the main analysis reference 138-142 is given as well (the E-value must align with the main text)
cat(sprintf("142-145 (ref 138-142, OR 1.426): E point = %.2f, E(CI 1.135) = %.2f\n",
            ev(1.426), ev(1.135)))
cat(sprintf(">145 (ref 138-141, OR %.3f): E point = %.2f, E(CI %.3f) = %.2f\n",
            res[band==">145", OR], ev(res[band==">145", OR]),
            res[band==">145", lo], ev(res[band==">145", lo])))

# ---- 3. absolute risk difference ----
hdr("3. absolute risk difference (142-145 vs 138-141)")
ar <- pf[, .(n = .N, d = sum(death30), pct = 100*sum(death30)/.N), by = bandB][order(match(bandB, B_LV))]
print(ar)
r1 <- ar[bandB=="142-145", pct]/100; n1 <- ar[bandB=="142-145", n]
r0 <- ar[bandB=="138-141", pct]/100; n0 <- ar[bandB=="138-141", n]
rd <- r1-r0; se <- sqrt(r1*(1-r1)/n1 + r0*(1-r0)/n0)
cat(sprintf("\nRD = %.2f pp (95%% CI %.2f to %.2f); per 1000 %.1f (%.1f to %.1f)\n",
            100*rd, 100*(rd-1.96*se), 100*(rd+1.96*se), 1000*rd, 1000*(rd-1.96*se), 1000*(rd+1.96*se)))
cat(sprintf("(comparator: with reference 139-141 the RD for 142-145 is in R/30 at 2.47 pp; here the upper end of the reference band widens to 141)\n"))

# ---- 4. MI m=20 ----
hdr("4. multiple imputation m=20 (B frame five bands)")
dat <- as.data.frame(pf[, c("death30","bandB",COVARS), with = FALSE])
names(dat)[2] <- "band"
dat$band <- factor(dat$band, levels = B_LV); dat$band <- relevel(dat$band, ref = "138-141")
mv <- names(dat)[colSums(is.na(dat)) > 0]
cat("to impute: ", paste(sprintf("%s(%d)", mv, colSums(is.na(dat))[mv]), collapse=", "), "\n")
meth <- make.method(dat); meth[] <- ""
for (v in mv) meth[v] <- "pmm"
imp <- mice(dat, m = 20, method = meth, seed = 20261206, printFlag = FALSE, maxit = 5)
fits <- lapply(seq_len(20), function(k)
  glm(as.formula(paste("death30 ~ band +", f_cov)), data = complete(imp, k), family = binomial))
sp <- summary(pool(fits)); ip <- grep("^band", sp$term); q <- qt(0.975, sp$df[ip])
res_mi <- data.table(band = sub("^band","",sp$term[ip]),
                     OR = round(exp(sp$estimate[ip]),3),
                     lo = round(exp(sp$estimate[ip]-q*sp$std.error[ip]),3),
                     hi = round(exp(sp$estimate[ip]+q*sp$std.error[ip]),3))
print(res_mi)

# ---- 5. cluster-robust SE ----
hdr("5. cluster-robust SE (21,197 hadm, patient clusters)")
pa <- fread(IN_PANEL_ALL, encoding="UTF-8", na.strings=c("","NA","NULL"))
pa[, bandB := fifelse(na <  136, "<136",
               fifelse(na <  138, "136-137",
               fifelse(na <= 141, "138-141",
               fifelse(na <= 145, "142-145", ">145"))))]
as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T","TRUE","1"))
pa[, gender_m := as.integer(gender == "M")]
pa[, is_home := as_bool(is_home)]; pa[, vent_invasive := as_bool(vent_invasive)]
pa[, vent_noninvasive := as_bool(vent_noninvasive)]; pa[, rrt_any := as_bool(rrt_any)]
pa[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pa[, careunit_grp := factor(careunit_grp, levels=c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]
pa[, bandB := factor(bandB, levels = B_LV)][, bandB := relevel(bandB, ref = "138-141")]
pacc <- pa[complete.cases(pa[, c("death30","bandB",COVARS), with = FALSE])]
cat(sprintf("complete cases %d rows / %d events\n", nrow(pacc), sum(pacc$death30)))
mp <- glm(fB, data = pacc, family = binomial)
ct <- coeftest(mp, vcov. = vcovCL(mp, cluster = ~ subject_id, type = "HC0"))
ic <- grep("^bandB", rownames(ct))
res_cl <- data.table(band = sub("^bandB","",rownames(ct)[ic]),
                     OR = round(exp(ct[ic,1]),3),
                     lo = round(exp(ct[ic,1]-1.96*ct[ic,2]),3),
                     hi = round(exp(ct[ic,1]+1.96*ct[ic,2]),3))
print(res_cl)

# ---- 6. summary: the three columns of Table 2 ----
hdr("6. Table 2 backfill (B frame)")
t2 <- merge(res[, .(band, n, events=d, OR_cc=OR, lo_cc=lo, hi_cc=hi, p)],
            res_mi[, .(band, OR_mi=OR, lo_mi=lo, hi_mi=hi)], by="band", all.x=TRUE)
t2 <- merge(t2, res_cl[, .(band, OR_cl=OR, lo_cl=lo, hi_cl=hi)], by="band", all.x=TRUE)
print(t2)
cat("\n== 32 done ==\n")