# 37_s2_coefficients.R
# 1) full-model coefficients of the main analysis (five bands plus covariates) -> out/r37_s2_coef.csv / .txt, for Supplementary Table S2
# 2) sodium-history cross-tab four cells (n and 30-day deaths) -> written only when the data hold the variables, for Table 5
# Definitions: export the numbers of the model object itself; nothing is recomputed or converted.

options(stringsAsFactors = FALSE)
source("R/00_config.R")
dir.create(DIR_OUT, showWarnings = FALSE, recursive = TRUE)
sink(file.path(DIR_OUT, "r37_s2_coef.txt"), split = TRUE)

cat("== 0. session ==\n"); cat(R.version.string, "\n"); cat(format(Sys.time()), "\n\n")

d <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
cat("== 1. data ==\n"); cat("rows cols:", dim(d), "\n")
cat("cols:", paste(names(d), collapse = ", "), "\n\n")

d$band <- factor(d$band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))
d$band <- relevel(d$band, ref = "138-141")

cat("== 2. exposure by outcome (all rows) ==\n")
print(table(d$band, d$death30))
cat("\n")

m <- glm(death30 ~ band + anchor_age + gender_m + charlson + sofa_max +
           vent_invasive + vent_noninvasive + rrt_any + careunit_grp +
           los_hosp + is_home + cr + hb,
         family = binomial("logit"), data = d)

cat("== 3. model ==\n")
cat("n =", length(m$y), " events =", sum(m$y), " residual df =", m$df.residual, "\n")
cat("AIC =", AIC(m), "\n")
cat("EPV =", round(sum(m$y) / (length(coef(m)) - 1), 1), "\n\n")

b  <- summary(m)$coefficients
ci <- confint.default(m)
tab <- data.frame(term = rownames(b), beta = b[, 1], se = b[, 2],
                  OR = exp(b[, 1]), lcl = exp(ci[, 1]), ucl = exp(ci[, 2]),
                  p = b[, 4], row.names = NULL)
tab$OR_95CI <- sprintf("%.2f (%.2f-%.2f)", tab$OR, tab$lcl, tab$ucl)
tab$p_fmt   <- ifelse(tab$p < 0.001, "<0.001", sprintf("%.3f", tab$p))

cat("== 4. full coefficients (S2) ==\n")
print(tab[, c("term", "OR_95CI", "p_fmt")], row.names = FALSE)
cat("\n")
write.csv(tab, file.path(DIR_OUT, "r37_s2_coef.csv"), row.names = FALSE)
cat("wrote out/r37_s2_coef.csv\n\n")

cat("== 5. sodium bands only (reconcile with Table 2) ==\n")
print(tab[grepl("^band", tab$term), c("term", "OR_95CI", "p_fmt")], row.names = FALSE)
cat("\n")

# reference 138-141 as a separate frame: take 138 out of 136-138, refit once, for the second block of S2 and its reconciliation
cat("== 6. reference narrowed to 138-141 (reconciliation only) ==\n")
if ("na" %in% names(d)) {
  d$band2 <- as.character(d$band)
  d$band2[d$na >= 138 & d$na <= 141] <- "138-141"
  d$band2[d$na == 136 | d$na == 137] <- "136-137"
  d$band2[!is.na(d$na) & d$na < 136] <- "<136"
  d$band2[!is.na(d$na) & d$na >= 142 & d$na <= 145] <- "142-145"
  d$band2[!is.na(d$na) & d$na > 145] <- ">145"
  d$band2 <- factor(d$band2, levels = c("138-141", "<136", "136-137", "142-145", ">145"))
  print(table(d$band2, d$death30))
  m2 <- glm(death30 ~ band2 + anchor_age + gender_m + charlson + sofa_max +
              vent_invasive + vent_noninvasive + rrt_any + careunit_grp +
              los_hosp + is_home + cr + hb,
            family = binomial("logit"), data = d)
  b2 <- summary(m2)$coefficients; ci2 <- confint.default(m2)
  t2 <- data.frame(term = rownames(b2), OR = exp(b2[, 1]),
                   lcl = exp(ci2[, 1]), ucl = exp(ci2[, 2]), p = b2[, 4], row.names = NULL)
  t2$OR_95CI <- sprintf("%.2f (%.2f-%.2f)", t2$OR, t2$lcl, t2$ucl)
  t2$p_fmt <- ifelse(t2$p < 0.001, "<0.001", sprintf("%.3f", t2$p))
  print(t2[grepl("^band2", t2$term), c("term", "OR_95CI", "p_fmt")], row.names = FALSE)
  write.csv(t2, file.path(DIR_OUT, "r37_s2_coef_ref138.csv"), row.names = FALSE)
}
cat("\n")

# sodium history: this data frame holds no in-hospital sodium trajectory variable; print the four cells if a candidate exists
cand <- grep("hist|ever|max_na|na_max|dur|traj", names(d), value = TRUE)
cat("== 7. sodium-history candidates in t1_pf.rds ==\n"); print(cand); cat("\n")

cat("== 8. done ==\n")
sink()