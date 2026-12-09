# x1_na_traj.R -- 96h sodium trajectory + discharge band: conditional effect and interaction
# Unit: subject (first admission, t1_pf.rds, n=18,467)
# Trajectory: delta = last - first serum sodium (itemid 50983) within [intime, intime+96h]
#   primary 3-level by clinical threshold: rising >= +2, falling <= -2, stable otherwise
#   sensitivity: tertiles of delta
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
suppressPackageStartupMessages({library(data.table)})
source("R/00_config.R")

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds")); setDT(pf)
tr <- fread(file.path(DIR_OUT, "na96_traj.csv"))
setnames(tr, "hadm_id", "hadm_id")
pf <- merge(pf, tr[, .(hadm_id, n_meas, first_na, last_na, delta_na, span_h)],
            by = "hadm_id", all.x = TRUE)

pf[, traj := fcase(is.na(delta_na), "missing",
                   delta_na >= 2, "rising",
                   delta_na <= -2, "falling",
                   default = "stable")]
pf[, traj := factor(traj, levels = c("stable", "rising", "falling", "missing"))]

cat("=== 0) merge check ===\n")
cat("rows:", nrow(pf), " matched 96h sodium:", sum(!is.na(pf$delta_na)),
    " (", round(100 * sum(!is.na(pf$delta_na)) / nrow(pf), 1), "% )\n", sep = "")
cat("deaths:", sum(pf$death30), "\n")
print(pf[, .(n = .N), by = traj][order(traj)])

cat("\n=== 1) crude 3x3: trajectory x discharge band (first admission) ===\n")
tab <- dcast(pf[, .(n = .N, d = sum(death30)), by = .(band, traj)], band ~ traj, value.var = c("n", "d"))
print(tab)

cat("\n=== 2) trajectory marginal ===\n")
print(pf[, .(n = .N, d = sum(death30), pct = round(100 * sum(death30) / .N, 2)), by = traj][order(traj)])

# ---- models on the two-band contrast (142-145 vs 139-141) ----
cc <- pf[band %in% c("139-141", "142-145")]
cc[, expo := factor(band, levels = c("139-141", "142-145"))]
cc[, traj3 := factor(as.character(traj), levels = c("stable", "rising", "falling"))]
cc <- cc[complete.cases(cc[, c("death30", "expo", "traj3", COVARS), with = FALSE])]

cat("\n=== 3) model sample (two-band, complete case) ===\n")
cat("n:", nrow(cc), " deaths:", sum(cc$death30), "\n")
print(cc[, .(n = .N, d = sum(death30), pct = round(100 * sum(death30) / .N, 2)), by = .(band, traj3)])

cv <- COVARS
get_or <- function(m, pat) {
  b <- summary(m)$coefficients
  i <- grep(pat, rownames(b))
  data.table(term = sub(pat, "", rownames(b)[i]),
             OR = round(exp(b[i, 1]), 2),
             lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 2),
             hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 2),
             p = signif(b[i, 4], 3))
}

f0 <- as.formula(paste("death30 ~ expo +", paste(cv, collapse = " + ")))
f1 <- as.formula(paste("death30 ~ expo + traj3 +", paste(cv, collapse = " + ")))
f2 <- as.formula(paste("death30 ~ expo * traj3 +", paste(cv, collapse = " + ")))

m0 <- glm(f0, data = cc, family = binomial)
m1 <- glm(f1, data = cc, family = binomial)
m2 <- glm(f2, data = cc, family = binomial)

res <- rbind(
  cbind(model = "M0 expo only", get_or(m0, "^expo")),
  cbind(model = "M1 expo + traj", get_or(m1, "^expo")),
  cbind(model = "M1 expo + traj", get_or(m1, "^traj3")),
  cbind(model = "M2 expo*traj", get_or(m2, "^expo"))
)
cat("\n=== 4) adjusted ORs (strip 5 of model text before reporting) ===\n")
print(res)

cat("\n=== 5) LR tests ===\n")
a1 <- anova(m0, m1, test = "Chisq")
cat("add traj3 (2 df): LR chi2 =", round(a1$Deviance[2], 2), " p =", signif(a1$`Pr(>Chi)`[2], 3), "\n")
a2 <- anova(m1, m2, test = "Chisq")
cat("add interaction (2 df): LR chi2 =", round(a2$Deviance[2], 2), " p =", signif(a2$`Pr(>Chi)`[2], 3), "\n")

cat("\n=== 6) stratum-specific OR of 142-145 vs 139-141 (from M2) ===\n")
b <- summary(m2)$coefficients
i <- grep("^expo", rownames(b))
print(data.table(term = rownames(b)[i],
                 OR = round(exp(b[i, 1]), 2),
                 lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 2),
                 hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 2),
                 p = signif(b[i, 4], 3)))

cat("\n=== 7) trajectory main effect within the whole cohort (5 bands, ref 139-141) ===\n")
cc2 <- copy(pf)
cc2[, bandR := fcase(na >= 138 & na <= 141, "138-141",
                     na >= 136 & na <= 137, "136-137",
                     na < 136, "<136",
                     na > 145, ">145",
                     default = "142-145")]
cc2[, traj3 := factor(as.character(traj), levels = c("stable", "rising", "falling"))]
cc2 <- cc2[complete.cases(cc2[, c("death30", "bandR", "traj3", COVARS), with = FALSE])]
m3 <- glm(as.formula(paste("death30 ~ traj3 +", paste(cv, collapse = " + "))), data = cc2, family = binomial)
print(get_or(m3, "^traj3"))

fwrite(res, file.path(DIR_OUT, "76_na_traj_models.csv"))
cat("\nwrote out/76_na_traj_models.csv\n")
