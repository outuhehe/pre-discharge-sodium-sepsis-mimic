# 92_incremental_extra.R : corrected DeLong intervals, NRI components,
# cross-validated calibration, sodium-only discrimination
suppressPackageStartupMessages({ library(data.table); library(pROC); library(rms) })
set.seed(20261210)
base_dir <- "out"
out_dir  <- "out"
sink(file.path(out_dir, "92_incremental_extra.txt"), split = TRUE)

pf <- readRDS(file.path(base_dir, "t1_pf.rds"))
cov11 <- c("anchor_age", "gender_m", "charlson", "sofa_max", "vent_invasive",
           "vent_noninvasive", "rrt_any", "careunit_grp", "los_hosp", "cr", "hb")
d <- pf[complete.cases(pf[, c("death30", "band", "na", cov11), with = FALSE])]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
d[, careunit_grp := factor(careunit_grp)]
dd <- datadist(d); options(datadist = "dd")

f_base <- as.formula(paste("death30 ~", paste(cov11, collapse = " + ")))
f_band <- as.formula(paste("death30 ~ band +", paste(cov11, collapse = " + ")))
f_spl  <- as.formula(paste("death30 ~ rcs(na, 4) +", paste(cov11, collapse = " + ")))
f_na   <- death30 ~ band

fit <- list(na_only = glm(f_na, data = d, family = binomial),
            base = glm(f_base, data = d, family = binomial),
            band = glm(f_band, data = d, family = binomial),
            spl  = glm(f_spl,  data = d, family = binomial))
p <- lapply(fit, fitted)
auc_v <- sapply(p, function(x) as.numeric(auc(roc(d$death30, x, quiet = TRUE))))
cat("AUC\n"); print(round(auc_v, 4))
cat("\npredicted risk quantiles (full model, band)\n")
print(round(quantile(p$band, c(0.01, 0.25, 0.5, 0.75, 0.90, 0.99)), 4))

cat("\nDeLong, base as reference (sign corrected so that positive means the larger model wins)\n")
for (k in c("band", "spl")) {
  tt <- roc.test(roc(d$death30, p$base, quiet = TRUE), roc(d$death30, p[[k]], quiet = TRUE), method = "delong")
  ci <- sort(-as.numeric(tt$conf.int))
  cat(sprintf("  %-4s dAUC = %+.4f (%.4f to %.4f), Z = %.2f, p = %.4g\n",
              k, auc_v[k] - auc_v["base"], ci[1], ci[2], unname(tt$statistic), tt$p.value))
}

cat("\ncontinuous NRI components (10% event rate categories also reported)\n")
nri_parts <- function(p0, p1, y, br = NULL) {
  if (is.null(br)) {
    up <- p1 > p0; dn <- p1 < p0
  } else {
    c0 <- cut(p0, c(-Inf, br, Inf)); c1 <- cut(p1, c(-Inf, br, Inf))
    up <- as.integer(c1) > as.integer(c0); dn <- as.integer(c1) < as.integer(c0)
  }
  c(events_up = mean(up[y == 1]), events_down = mean(dn[y == 1]),
    nonev_down = mean(dn[y == 0]), nonev_up = mean(up[y == 0]),
    nri_plus = mean(up[y == 1]) - mean(dn[y == 1]),
    nri_minus = mean(dn[y == 0]) - mean(up[y == 0]),
    nri = mean(up[y == 1]) - mean(dn[y == 1]) + mean(dn[y == 0]) - mean(up[y == 0]))
}
y <- d$death30
for (k in c("band", "spl")) {
  cat(" ", k, "continuous: "); print(round(nri_parts(p$base, p[[k]], y), 4))
  cat(" ", k, "categorical 5/10%: "); print(round(nri_parts(p$base, p[[k]], y, br = c(0.05, 0.10)), 4))
  cat(" ", k, "categorical 2.5/5/10%: "); print(round(nri_parts(p$base, p[[k]], y, br = c(0.025, 0.05, 0.10)), 4))
}

cat("\n10-fold cross-validated predictions: calibration slope, intercept, Brier\n")
set.seed(20261210)
K <- 10
fold <- sample(rep(1:K, length.out = nrow(d)))
cv <- function(f, name) {
  pr <- numeric(nrow(d))
  for (k in 1:K) {
    tr <- d[fold != k]; te <- d[fold == k]
    m <- glm(f, data = tr, family = binomial)
    pr[fold == k] <- predict(m, newdata = te, type = "response")
  }
  sl <- unname(coef(glm(y ~ qlogis(pr), family = binomial))[2])
  it <- unname(coef(glm(y ~ offset(qlogis(pr)), family = binomial))[1])
  br <- mean((pr - y)^2)
  cat(sprintf("  %-5s slope %.3f, intercept %+.3f, Brier %.5f\n", name, sl, it, br))
  invisible(pr)
}
pr_base <- cv(f_base, "base"); pr_band <- cv(f_band, "band"); pr_spl <- cv(f_spl, "spl")
cat(sprintf("  CV dAUC: band %+.4f, spline %+.4f\n",
            as.numeric(auc(roc(y, pr_band, quiet = TRUE))) - as.numeric(auc(roc(y, pr_base, quiet = TRUE))),
            as.numeric(auc(roc(y, pr_spl, quiet = TRUE))) - as.numeric(auc(roc(y, pr_base, quiet = TRUE)))))
sink()
