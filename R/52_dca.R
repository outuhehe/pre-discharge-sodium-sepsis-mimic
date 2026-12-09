# 39_dca.R
# decision curve (net benefit) and discrimination, for the clinical-utility paragraph and Supplementary Figure S1
# Definitions: every number comes from this script's output; nothing is converted by hand.
# Strategies: no intervention / treat all / intervene on last sodium >= 144 / intervene on the 142-145 band /
#            full model (10-fold cross-validated predictions) / model without the sodium band (10-fold cross-validated predictions)
# Output: out/r39_dca.txt, out/r39_dca_curve.csv, out/r39_dca_points.csv

# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

options(stringsAsFactors = FALSE)
set.seed(20261206)

d <- readRDS("out/t1_pf.rds")
d$band <- factor(d$band, levels = c("139-141", "<136", "136-138", "142-145", ">145"))
d$band <- relevel(d$band, ref = "139-141")

covs <- c("anchor_age","gender_m","charlson","sofa_max","vent_invasive",
          "vent_noninvasive","rrt_any","careunit_grp","los_hosp","is_home","cr","hb")
f_full   <- as.formula(paste("death30 ~ band +", paste(covs, collapse = " + ")))
f_noband <- as.formula(paste("death30 ~", paste(covs, collapse = " + ")))

cc <- model.frame(f_full, data = d, na.action = na.omit)
cat("== 0. complete cases ==\n"); cat("n =", nrow(cc), " deaths =", sum(cc$death30),
    " prevalence =", sprintf("%.4f", mean(cc$death30)), "\n\n")

K <- 10
folds <- sample(rep(1:K, length.out = nrow(cc)))
cv_full <- rep(NA_real_, nrow(cc)); cv_nb <- rep(NA_real_, nrow(cc))
for (k in 1:K) {
  tr <- folds != k; te <- folds == k
  m1 <- glm(f_full,   family = binomial, data = cc[tr, ])
  m2 <- glm(f_noband, family = binomial, data = cc[tr, ])
  cv_full[te] <- predict(m1, newdata = cc[te, ], type = "response")
  cv_nb[te]   <- predict(m2, newdata = cc[te, ], type = "response")
}

y  <- cc$death30
na_val <- d$na[match(rownames(cc), rownames(d))]
treat_144 <- as.integer(na_val >= 144)
treat_band <- as.integer(na_val >= 142)
prev <- mean(y)
n <- length(y)

nb <- function(treat, pt) mean(treat & y == 1) - mean(treat & y == 0) * pt / (1 - pt)

grid <- seq(0.01, 0.30, by = 0.01)
cur <- data.frame(pt = grid,
                  none   = 0,
                  all    = sapply(grid, function(p) prev - (1 - prev) * p / (1 - p)),
                  na144  = sapply(grid, function(p) nb(treat_144, p)),
                  band   = sapply(grid, function(p) nb(treat_band, p)),
                  model  = sapply(grid, function(p) nb(as.integer(cv_full >= p), p)),
                  noband = sapply(grid, function(p) nb(as.integer(cv_nb   >= p), p)))
write.csv(cur, "out/r39_dca_curve.csv", row.names = FALSE)

cat("== 1. cross-validated discrimination ==\n")
auc <- function(score, y) {
  r <- rank(score); n1 <- sum(y == 1); n0 <- sum(y == 0)
  (sum(r[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
cat("AUC full model (CV)      =", sprintf("%.3f", auc(cv_full, y)), "\n")
cat("AUC model without sodium (CV)  =", sprintf("%.3f", auc(cv_nb, y)), "\n")
cat("AUC continuous sodium      =", sprintf("%.3f", auc(na_val, y)), "\n")
cat("AUC sodium five bands only (in-model) =", sprintf("%.3f", auc(predict(glm(death30 ~ band, family = binomial, data = cc), type = "response"), y)), "\n\n")

pts <- c(0.03, 0.05, 0.08, 0.10, 0.15, 0.20)
cat("== 2. net benefit at the key thresholds (per 100) ==\n")
show <- data.frame(pt = pts)
for (s in c("all","na144","band","model","noband")) {
  show[[s]] <- sapply(pts, function(p) nb(switch(s,
    all = rep(1L, n), na144 = treat_144, band = treat_band,
    model = as.integer(cv_full >= p), noband = as.integer(cv_nb >= p)), p) * 100)
}
print(round(show, 2), row.names = FALSE)
write.csv(show, "out/r39_dca_points.csv", row.names = FALSE)

cat("\n== 3. net benefit of the model minus the sodium rule at each threshold (per 100) ==\n")
diff_tab <- data.frame(pt = grid,
  model_minus_na144 = (cur$model - cur$na144) * 100,
  model_minus_band  = (cur$model - cur$band) * 100,
  model_minus_noband = (cur$model - cur$noband) * 100)
print(round(diff_tab[seq(1, nrow(diff_tab), by = 5), ], 2), row.names = FALSE)
write.csv(diff_tab, "out/r39_dca_diff.csv", row.names = FALSE)

cat("\n== 4. curve extrapolation and threshold range ==\n")
cat("upper threshold at which net benefit stays positive (by strategy):\n")
for (s in c("all","na144","band","model","noband")) {
  ok <- grid[cur[[s]] > 0]
  cat(sprintf("  %-7s %s\n", s, if (length(ok)) sprintf("%.2f", max(ok)) else "none"))
}
cat("\n== 5. done ==\n")
sink("out/r39_dca.txt")
cat("see console; csv written\n")
sink()
