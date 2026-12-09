# 43_mi_no_outcome.R
# Purpose (D-07): the outcome is in the imputation model with no comparator, so add an MI run whose imputation model excludes the outcome
# Discipline: only the imputation model changes (death30 is not a predictor); the fitted model, m, seed and maxit stay the same, and the only difference is whether death30 enters imputation
# Hard constraint: the script reports numbers only and never writes whether the result is robust; that judgment is left to a reader

# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({
  library(data.table); library(mice)
})
source("R/00_config.R")

pf <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
f_adj    <- as.formula(paste("death30 ~ band +", paste(COVARS, collapse = " + ")))
vars_mi  <- c("death30", "band", COVARS)
dat      <- as.data.frame(pf[, ..vars_mi])

cat(sprintf("analysis set: %d rows; %d covariates\n", nrow(dat), length(COVARS)))

miss_vars <- names(dat)[colSums(is.na(dat)) > 0]
cat("variables to impute: ", paste(sprintf("%s(%d)", miss_vars, colSums(is.na(dat))[miss_vars]),
                          collapse = ", "), "\n")

meth <- make.method(dat)
meth[] <- ""
for (v in miss_vars) meth[v] <- "pmm"

# the single change: death30 is not a predictor for any variable
pred <- make.predictorMatrix(dat)
pred[, "death30"] <- 0
cat("the death30 column of predictorMatrix is zeroed (death30 has no missing values, so its method is empty)\n")

imp <- mice(dat, m = 20, method = meth, predictorMatrix = pred, seed = 20261206,
            printFlag = FALSE, maxit = 5)
cat("imputation finished: m = 20, maxit = 5, seed = 20261206\n\n")

fits   <- lapply(seq_len(20), function(i) glm(f_adj, data = complete(imp, i), family = binomial))
pooled <- pool(fits)
s      <- summary(pooled)
idx    <- grep("^band", s$term)
q      <- qt(0.975, s$df[idx])
res <- data.table(
  band = sub("^band", "", s$term[idx]),
  OR   = round(exp(s$estimate[idx]), 3),
  lo   = round(exp(s$estimate[idx] - q * s$std.error[idx]), 3),
  hi   = round(exp(s$estimate[idx] + q * s$std.error[idx]), 3),
  p    = signif(s$p.value[idx], 3)
)
print(res)

# D-06: fraction of missing information (FMI). Numbers only; whether it is "enough" is not judged here.
# summary.mipo only exposes term/estimate/std.error/statistic/df/p.value; fmi lives in mipo$pooled
fmi_one <- function(p, tag) {
  m <- as.data.table(p$pooled)[, .(term, fmi)]
  m <- m[term != "(Intercept)"]
  cat(sprintf("\n=== D-06 FMI:%s ===\n", tag))
  print(m[order(-fmi)])
  cat(sprintf("covariates %d; largest FMI %.3f (%s); >0.3 %d items; >0.5 %d items\n",
              nrow(m), max(m$fmi), m$term[which.max(m$fmi)],
              sum(m$fmi > 0.3), sum(m$fmi > 0.5)))
  invisible(m)
}
fmi_one(pooled, "this imputation (outcome excluded)")
p_main <- file.path(DIR_OUT, "r03_mi_pooled.rds")
if (file.exists(p_main)) fmi_one(readRDS(p_main), "main MI (r03 archive, outcome included)")

row <- res[band == BAND_EXPOSE]
cat(sprintf("\nMI without outcome:%s OR = %.3f(95%% CI %.3f-%.3f),p = %s\n",
            BAND_EXPOSE, row$OR, row$lo, row$hi, format(row$p)))
cat(sprintf("does the CI cross 1: %s\n", ifelse(row$lo < 1 && row$hi > 1, "yes", "no")))

f_old <- file.path(DIR_OUT, "r03_mi_or.rds")
if (file.exists(f_old)) {
  old <- as.data.table(readRDS(f_old))
  o <- old[band == BAND_EXPOSE]
  cat(sprintf("MI with outcome (archive): %s OR = %.3f (%.3f-%.3f)\n", BAND_EXPOSE, o$OR, o$lo, o$hi))
  cat(sprintf("difference between the runs = %+.3f; relative change = %+.1f%%\n", row$OR - o$OR, 100 * (row$OR - o$OR) / o$OR))
}

saveRDS(res, file.path(DIR_OUT, "r43_mi_no_outcome.rds"))
cat("\nwritten to out/r43_mi_no_outcome.rds\n")