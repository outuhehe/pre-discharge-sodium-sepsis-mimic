# x2_na_traj_sens.R -- sensitivity versions of the early-sodium trajectory, and AKI interaction
# Same unit and window as 76: first admission, serum sodium 50983, [intime, intime+96h], delta = last - first
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
suppressPackageStartupMessages({library(data.table); library(splines)})
source("R/00_config.R")

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds")); setDT(pf)
tr <- fread(file.path(DIR_OUT, "na96_traj.csv"))
pf <- merge(pf, tr[, .(hadm_id, n_meas, delta_na, span_h)], by = "hadm_id", all.x = TRUE)
ak <- fread(file.path(DIR_OUT, "base_aki.csv"))[, .(hadm_id, aki_max)]
pf <- merge(pf, ak, by = "hadm_id", all.x = TRUE)
pf[, aki2 := as.integer(aki_max >= 2)]

cc <- pf[band %in% c("139-141", "142-145")]
cc[, expo := factor(band, levels = c("139-141", "142-145"))]
cc <- cc[complete.cases(cc[, c("death30", "expo", "delta_na", COVARS), with = FALSE])]
cv <- COVARS

or_row <- function(m, pat, lab) {
  b <- summary(m)$coefficients
  i <- grep(pat, rownames(b))
  data.table(model = lab, term = sub(pat, "", rownames(b)[i]),
             OR = round(exp(b[i, 1]), 2),
             lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 2),
             hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 2),
             p = signif(b[i, 4], 3))
}
fml <- function(rhs) as.formula(paste("death30 ~", rhs, "+", paste(cv, collapse = " + ")))

cat("=== 0) analytic sample (two bands, complete case) ===\n")
cat("n:", nrow(cc), " deaths:", sum(cc$death30), "\n")
cat("delta: p33/p67 =", round(quantile(cc$delta_na, c(1/3, 2/3)), 1), "\n\n")

# --- A) +/-2 cut (already in 76, recomputed here for the combined table)
cc[, traj2 := factor(fcase(delta_na >= 2, "rising", delta_na <= -2, "falling", default = "stable"),
                     levels = c("stable", "rising", "falling"))]
mA <- glm(fml("expo + traj2"), data = cc, family = binomial)
lA <- anova(glm(fml("expo"), data = cc, family = binomial), mA, test = "Chisq")

# --- B) tertiles of delta
q <- quantile(cc$delta_na, c(1/3, 2/3))
cc[, trajT := factor(fcase(delta_na <= q[1], "T1", delta_na <= q[2], "T2", default = "T3"),
                     levels = c("T1", "T2", "T3"))]
mB <- glm(fml("expo + trajT"), data = cc, family = binomial)
lB <- anova(glm(fml("expo"), data = cc, family = binomial), mB, test = "Chisq")

# --- C) continuous delta, per 1 mmol/L and per 5 mmol/L
mC <- glm(fml("expo + delta_na"), data = cc, family = binomial)
lC <- anova(glm(fml("expo"), data = cc, family = binomial), mC, test = "Chisq")
bC <- summary(mC)$coefficients["delta_na", ]
cat("=== C) continuous delta ===\n")
cat("per +1 mmol/L: OR", round(exp(bC[1]), 3), "(", round(exp(bC[1] - 1.96 * bC[2]), 3), "-",
    round(exp(bC[1] + 1.96 * bC[2]), 3), ") p =", signif(bC[4], 3), "\n")
cat("per +5 mmol/L: OR", round(exp(bC[1] * 5), 3), "(", round(exp((bC[1] - 1.96 * bC[2]) * 5), 3), "-",
    round(exp((bC[1] + 1.96 * bC[2]) * 5), 3), ")\n\n")

# --- D) restricted cubic spline vs linear
mD <- glm(as.formula(paste("death30 ~ expo + ns(delta_na, df = 3) +", paste(cv, collapse = " + "))),
          data = cc, family = binomial)
lD <- anova(mC, mD, test = "Chisq")
cat("=== D) spline (3 df) vs linear: LR chi2 =", round(lD$Deviance[2], 2),
    " p =", signif(lD$`Pr(>Chi)`[2], 3), "\n\n")

# --- E) extremes only
cc[, trajE := factor(fcase(delta_na >= 4, "up>=4", delta_na <= -4, "down<=-4", default = "mid"),
                     levels = c("mid", "up>=4", "down<=-4"))]
mE <- glm(fml("expo + trajE"), data = cc, family = binomial)
lE <- anova(glm(fml("expo"), data = cc, family = binomial), mE, test = "Chisq")

res <- rbind(
  or_row(mA, "^expo", "A +/-2 cut")[, version := "A +/-2 cut"],
  or_row(mB, "^expo", "B tertile")[, version := "B tertile"],
  or_row(mC, "^expo", "C continuous")[, version := "C continuous"],
  or_row(mE, "^expo", "E extremes")[, version := "E extremes"]
)
res[, model := NULL]
cat("=== 1) discharge-band OR across trajectory parameterisations ===\n")
print(res[order(version)])

cat("\n=== 2) trajectory terms within each parameterisation ===\n")
print(rbind(or_row(mA, "^traj2", "A +/-2 cut"),
            or_row(mB, "^trajT", "B tertile"),
            or_row(mE, "^trajE", "E extremes")))

cat("\n=== 3) LR test for adding each trajectory parameterisation (df, chi2, p) ===\n")
print(data.table(version = c("A +/-2", "B tertile", "C continuous", "E extremes"),
                 df = c(lA$Df[2], lB$Df[2], lC$Df[2], lE$Df[2]),
                 chi2 = round(c(lA$Deviance[2], lB$Deviance[2], lC$Deviance[2], lE$Deviance[2]), 2),
                 p = signif(c(lA$`Pr(>Chi)`[2], lB$`Pr(>Chi)`[2], lC$`Pr(>Chi)`[2], lE$`Pr(>Chi)`[2]), 3)))

# --- F) AKI interaction on the discharge band
mF1 <- glm(fml("expo + aki2"), data = cc, family = binomial)
mF2 <- glm(fml("expo * aki2"), data = cc, family = binomial)
lF <- anova(mF1, mF2, test = "Chisq")
cat("\n=== 4) AKI (>=stage 2) interaction with discharge band ===\n")
cat("LR chi2 =", round(lF$Deviance[2], 2), " df =", lF$Df[2], " p =", signif(lF$`Pr(>Chi)`[2], 3), "\n")
b <- summary(mF2)$coefficients
i <- grep("^expo|^aki2|:", rownames(b))
print(data.table(term = rownames(b)[i], OR = round(exp(b[i, 1]), 2),
                 lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 2),
                 hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 2), p = signif(b[i, 4], 3)))
cat("\nby AKI stratum (n, events, crude %):\n")
print(cc[, .(n = .N, d = sum(death30), pct = round(100 * sum(death30) / .N, 2)), by = .(aki2, band)])

# --- G) complete case vs excluded, within the two-band cohort
tw <- pf[band %in% c("139-141", "142-145")]
tw[, cc_flag := as.integer(!is.na(delta_na) &
                             complete.cases(tw[, c("death30", COVARS), with = FALSE]))]
cat("\n=== 5) complete case vs excluded (two-band subjects) ===\n")
print(tw[, .(n = .N, age = round(mean(anchor_age, na.rm = TRUE), 1),
             pct_male = round(100 * mean(gender_m, na.rm = TRUE), 1),
             sofa = round(mean(sofa_max, na.rm = TRUE), 1),
             pct_aki2 = round(100 * mean(aki2, na.rm = TRUE), 1),
             los = round(mean(los_hosp, na.rm = TRUE), 1),
             pct_home = round(100 * mean(is_home, na.rm = TRUE), 1),
             d30 = sum(death30), pct_d30 = round(100 * mean(death30), 2)), by = cc_flag])

fwrite(res, file.path(DIR_OUT, "77_na_traj_sens.csv"))
cat("\nwrote out/77_na_traj_sens.csv\n")
