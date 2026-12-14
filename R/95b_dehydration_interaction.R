# 95b_dehydration_interaction.R -- correct band-by-BUN interaction tests.
suppressPackageStartupMessages({ library(data.table) })
base_dir <- "C:/Users/14515/Doubao/mimic_probe/submission_B86/_code_check/out"
out_dir  <- "C:/Users/14515/Doubao/mimic_probe/B86_incremental/out"
sink(file.path(out_dir, "95b_dehydration_interaction.txt"), split = TRUE)
pf <- readRDS(file.path(base_dir, "t1_pf.rds"))
cov11 <- c("anchor_age", "gender_m", "charlson", "sofa_max", "vent_invasive",
           "vent_noninvasive", "rrt_any", "careunit_grp", "los_hosp", "cr", "hb")
d <- pf[complete.cases(pf[, c("death30", "band", "na", "bun", cov11), with = FALSE])]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
d[, bun10 := bun / 10][, ratio10 := (bun / cr) / 10]
cv <- paste(cov11, collapse = " + ")
f0 <- as.formula(paste("death30 ~ band +", cv, "+ bun10"))
f0i <- as.formula(paste("death30 ~ band * bun10 +", cv))
f1 <- as.formula(paste("death30 ~ band +", cv, "+ ratio10"))
f1i <- as.formula(paste("death30 ~ band * ratio10 +", cv))
a0 <- glm(f0, data = d, family = binomial); a0i <- glm(f0i, data = d, family = binomial)
a1 <- glm(f1, data = d, family = binomial); a1i <- glm(f1i, data = d, family = binomial)
cat("band x BUN interaction (4 df)\n")
print(anova(a0, a0i, test = "LRT"))
cat(sprintf("chi2 %.3f df %d p %.4f\n", anova(a0, a0i)$Deviance[2], anova(a0, a0i)$Df[2], anova(a0, a0i)$`Pr(>Chi)`[2]))
cat("\nband x ratio interaction (4 df)\n")
print(anova(a1, a1i, test = "LRT"))
cat(sprintf("chi2 %.3f df %d p %.4f\n", anova(a1, a1i)$Deviance[2], anova(a1, a1i)$Df[2], anova(a1, a1i)$`Pr(>Chi)`[2]))
cat("\nband ORs in the interaction model with BUN\n")
b <- summary(a0i)$coefficients
for (tm in rownames(b)[grep("^band", rownames(b))]) {
  cat(sprintf("  %-14s %.2f (%.2f to %.2f)\n", sub("^band", "", tm), exp(b[tm,1]),
              exp(b[tm,1]-1.96*b[tm,2]), exp(b[tm,1]+1.96*b[tm,2])))
}
sink()
