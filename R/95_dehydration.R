# 95_dehydration.R -- is the pre-discharge sodium signal explained by prerenal
# azotaemia (a dehydration proxy)? MIMIC-IV panel, complete cases.
suppressPackageStartupMessages({ library(data.table) })
set.seed(20261210)
base_dir <- "out"
out_dir  <- "out"
sink(file.path(out_dir, "95_dehydration.txt"), split = TRUE)
hdr <- function(x) cat("\n", strrep("=", 68), "\n", x, "\n", strrep("=", 68), "\n", sep = "")

pf <- readRDS(file.path(base_dir, "t1_pf.rds"))
cov11 <- c("anchor_age", "gender_m", "charlson", "sofa_max", "vent_invasive",
           "vent_noninvasive", "rrt_any", "careunit_grp", "los_hosp", "cr", "hb")
d <- pf[complete.cases(pf[, c("death30", "band", "na", "bun", cov11), with = FALSE])]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
n <- nrow(d); ev <- sum(d$death30)
hdr("panel with discharge BUN available")
cat(sprintf("rows %d of %d (dropped %d), deaths %d, event rate %.2f%%\n",
            n, nrow(pf), nrow(pf) - n, ev, 100 * ev / n))
cat("\nbun summary\n"); print(summary(d$bun))
d[, ratio := bun / cr]
cat("\nbun/cr ratio summary\n"); print(summary(d$ratio))
cat("\nband x ratio>20 counts\n")
print(d[, .(n = .N, high = sum(ratio > 20), pct = round(100 * mean(ratio > 20), 1),
            deaths = sum(death30), mort = round(100 * mean(death30), 2)), by = band][order(band)])
cat("\nBUN by band\n")
print(d[, .(bun_med = median(bun), ratio_med = median(ratio)), by = band][order(band)])

f_base <- paste("death30 ~ band +", paste(cov11, collapse = " + "))
OR <- function(f, dat, drop = NULL) {
  m <- glm(as.formula(f), data = dat, family = binomial)
  b <- summary(m)$coefficients
  out <- list()
  for (tm in rownames(b)[grep("^band", rownames(b))]) {
    out[[tm]] <- sprintf("%.2f (%.2f to %.2f)", exp(b[tm, 1]),
                         exp(b[tm, 1] - 1.96 * b[tm, 2]), exp(b[tm, 1] + 1.96 * b[tm, 2]))
  }
  cat("  n =", nrow(dat), " deaths =", sum(dat$death30), "\n")
  for (k in names(out)) cat("   ", sub("^band", "", k), ":", out[[k]], "\n")
  invisible(m)
}

hdr("model 1: main model, no BUN (reference result)")
m0 <- OR(f_base, d)

hdr("model 2: main model plus discharge BUN, per 10 mg/dL")
d[, bun10 := bun / 10]
m1 <- OR(paste(f_base, "+ bun10"), d)
b <- summary(m1)$coefficients
cat(sprintf("   BUN per 10 mg/dL: %.2f (%.2f to %.2f)\n", exp(b["bun10", 1]),
            exp(b["bun10", 1] - 1.96 * b["bun10", 2]), exp(b["bun10", 1] + 1.96 * b["bun10", 2])))

hdr("model 3: main model plus BUN to creatinine ratio, per 10 units")
d[, ratio10 := ratio / 10]
m2 <- OR(paste(f_base, "+ ratio10"), d)
b <- summary(m2)$coefficients
cat(sprintf("   ratio per 10: %.2f (%.2f to %.2f)\n", exp(b["ratio10", 1]),
            exp(b["ratio10", 1] - 1.96 * b["ratio10", 2]), exp(b["ratio10", 1] + 1.96 * b["ratio10", 2])))

hdr("model 4: interaction of band with BUN, likelihood ratio test")
m4a <- glm(as.formula(paste(f_base, "+ bun10")), data = d, family = binomial)
m4b <- glm(as.formula(paste(f_base, "* bun10")), data = d, family = binomial)
lrt <- anova(m4a, m4b, test = "LRT")
print(lrt)
cat(sprintf("   interaction LRT: chi2 = %.3f, df = %d, p = %.4f\n",
            lrt$Deviance[2], lrt$Df[2], lrt$`Pr(>Chi)`[2]))

hdr("model 5: interaction of band with BUN to creatinine ratio")
m5a <- glm(as.formula(paste(f_base, "+ ratio10")), data = d, family = binomial)
m5b <- glm(as.formula(paste(f_base, "* ratio10")), data = d, family = binomial)
lrt2 <- anova(m5a, m5b, test = "LRT")
cat(sprintf("   interaction LRT: chi2 = %.3f, df = %d, p = %.4f\n",
            lrt2$Deviance[2], lrt2$Df[2], lrt2$`Pr(>Chi)`[2]))

hdr("model 6: stratified by BUN to creatinine ratio (20 cut), 11 covariates")
cat("\n-- ratio <= 20 --\n"); OR(f_base, d[ratio <= 20])
cat("\n-- ratio > 20 --\n");  OR(f_base, d[ratio > 20])

hdr("model 7: stratified by BUN (20 mg/dL cut)")
cat("\n-- BUN < 20 --\n"); OR(f_base, d[bun < 20])
cat("\n-- BUN >= 20 --\n"); OR(f_base, d[bun >= 20])

hdr("model 8: hypernatraemia band only, ratio <= 20 subgroup")
m8 <- OR(f_base, d[ratio <= 20])

hdr("sensitivity: crude mortality by band and ratio stratum")
print(dcast(d[, .(n = .N, d = sum(death30), m = round(100 * mean(death30), 2)),
                by = .(band, high = ratio > 20)],
            band ~ high, value.var = c("n", "d", "m")))
sink()
