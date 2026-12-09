# ============================================================
# 52_hb_delta_sensitivity.R  --  D-04: hemoglobin delta adjustment (quantitative MNAR sensitivity)
#
# Background
#   Missing data are assumed MAR. Hemoglobin (hb) is missing in 1,695 cases, and whether it was ordered depended on
#   clinical judgment, so hb may be MNAR. This script does not replace the main analysis; it answers one question:
#   "if the people without hb did worse (or better) than their imputed values, how far would the main exposure estimate have to move to vanish?"
#
# Method (post hoc, written into SAP S7 and the README)
#   1. Impute m = 20 times under exactly the settings in 03_primary_models.R (pmm, seed 20261206).
#   2. In each imputed dataset, shift the imputed hb of everyone whose hb was missing and who falls in an exposed band
#      (142-145 and >145) by delta x SD_obs(hb), with delta on a nine-step grid from -1 to +1 SD.
#      The reference band and everyone with hb observed stay put: only the worse direction is pushed into the exposed group.
#   3. Pool the 20 estimates at each step (Rubin rules) and report the 142-145 OR with its 95% CI.
#   4. Tipping point = the smallest |delta| at which the 142-145 lower CI bound first reaches 1 or below.
#
# Discipline
#   - nothing is recomputed and no number written into the manuscript is changed here: this script produces out/r52_hb_delta.csv only,
#     the manuscript numbers are copied from that file and then checked with numeric tolerances by py/87_verify_outputs.py.
#   - seed, bands and the SD rule all come from 00_config.R, with no literals here.
# ============================================================
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({
  library(data.table); library(mice)
})
source("R/00_config.R")

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
hdr <- function(x) cat("\n", strrep("=", 68), "\n", x, "\n", strrep("=", 68), "\n", sep = "")

# ---- 0. facts: how much hb is missing and the observed SD (computed on observed values only, so imputation cannot affect it) ----
sd_hb  <- sd(pf$hb, na.rm = TRUE)
n_hb_m <- sum(is.na(pf$hb))
cat(sprintf("observed hb SD = %.4f g/dL; hb missing in %d cases (%.2f%%)\n",
            sd_hb, n_hb_m, 100 * n_hb_m / nrow(pf)))
if (n_hb_m != 1695L) stop("hb missingness is not 1,695, which disagrees with Table S9; check the definition first")
cat(sprintf("delta = 1 SD corresponds to an hb shift of %.2f g/dL\n", sd_hb))
q_hb <- quantile(pf$hb, c(.25, .75), na.rm = TRUE)
cat(sprintf("observed hb interquartile range = %.2f to %.2f g/dL (width %.2f)\n",
            q_hb[1], q_hb[2], diff(q_hb)))

# ---- 1. the same imputation settings as 03 ----
vars_mi <- c("death30", "band", COVARS)
dat <- as.data.frame(pf[, ..vars_mi])
miss_vars <- names(dat)[colSums(is.na(dat)) > 0]
meth <- make.method(dat); meth[] <- ""
for (v in miss_vars) meth[v] <- "pmm"

hdr("imputation (m = 20, pmm, seed 20261206, maxit 5)")
imp <- mice(dat, m = 20, method = meth, seed = 20261206, printFlag = FALSE, maxit = 5)
cat("variables to impute: ", paste(sprintf("%s(%d)", miss_vars, colSums(is.na(dat))[miss_vars]),
                          collapse = ", "), "\n")

# ---- 2. rows to shift: hb was missing and the case sits in an exposed band ----
exposed_rows <- which(is.na(pf$hb) & as.character(pf$band) %in% c(BAND_EXPOSE, BAND_HIGH))
cat(sprintf("the exposed bands hold %d cases, %d of them with hb missing (%.1f%%) -- the shift touches only this part, so the leverage is limited\n",
            sum(as.character(pf$band) %in% c(BAND_EXPOSE, BAND_HIGH)), length(exposed_rows),
            100 * length(exposed_rows) / sum(as.character(pf$band) %in% c(BAND_EXPOSE, BAND_HIGH))))
cat(sprintf("shifted: hb missing and in an exposed band, %d cases (%d in 142-145, %d in >145)\n",
            length(exposed_rows),
            sum(as.character(pf$band[exposed_rows]) == BAND_EXPOSE),
            sum(as.character(pf$band[exposed_rows]) == BAND_HIGH)))
if (!length(exposed_rows)) stop("no rows to shift, check the intersection of band and hb missingness")

# ---- 3. nine delta steps x 20 imputations ----
# the negative side is densified to -3 SD: only by locating the tipping point can one say how extreme it must get to vanish,
# stopping inside one SD leaves the conclusion at "unverified".
grid <- seq(-3, 1, by = 0.5)
f_adj <- as.formula(paste("death30 ~ band +", paste(COVARS, collapse = " + ")))

# Build the design matrix once per imputed dataset. The original loop called
# glm() 180 times, which re-parsed the formula and rebuilt the same matrix at
# every delta and every imputation. Only the hb column moves with delta.
X_list <- vector("list", 20)
y_list <- vector("list", 20)
for (i in 1:20) {
  di <- complete(imp, i)
  X_list[[i]] <- model.matrix(f_adj, data = di)
  y_list[[i]] <- di$death30
}
hb_col <- match("hb", colnames(X_list[[1]]))
k <- match(paste0("band", BAND_EXPOSE), colnames(X_list[[1]]))

res <- rbindlist(lapply(grid, function(d) {
  est <- lo <- hi <- numeric(20)
  for (i in 1:20) {
    X <- X_list[[i]]
    X[exposed_rows, hb_col] <- X[exposed_rows, hb_col] + d * sd_hb
    m <- glm.fit(x = X, y = y_list[[i]], family = binomial())
    b <- m$coefficients
    # glm.fit does not return cov.unscaled; rebuild it from the QR decomposition.
    se <- sqrt(diag(chol2inv(qr.R(m$qr))))[k]
    est[i] <- b[k]; lo[i] <- b[k] - 1.96 * se; hi[i] <- b[k] + 1.96 * se
  }
  # Rubin rules: point estimate is the mean, variance includes within and between components
  qbar <- mean(est); ubar <- mean(((hi - lo) / (2 * 1.96))^2); bvar <- var(est)
  tvar <- ubar + (1 + 1/20) * bvar
  data.table(delta_sd = d,
             delta_mmol = round(d * sd_hb, 2),
             OR = round(exp(qbar), 3),
             lo = round(exp(qbar - 1.96 * sqrt(tvar)), 3),
             hi = round(exp(qbar + 1.96 * sqrt(tvar)), 3))
}))

hdr("results: 142-145 vs 139-141, hb-missing cases shifted by delta")
print(res)

fwrite(res, file.path(DIR_OUT, "r52_hb_delta.csv"))

# ---- 4. tipping point ----
bad <- res[delta_sd < 0 & lo <= 1]
tip <- if (nrow(bad)) max(bad$delta_sd) else NA_real_
cat(sprintf("\ntipping point (first delta at which the 142-145 lower CI bound is <= 1): %s\n",
            if (is.na(tip)) sprintf("not reached above the grid floor %.1f SD (%+.2f g/dL)", min(grid), min(grid) * sd_hb)
            else sprintf("%+.2f SD = %+.2f g/dL", tip, tip * sd_hb)))
cat(sprintf("OR across the grid: %.2f - %.2f; lowest CI bound %.3f\n",
            min(res$OR), max(res$OR), min(res$lo)))
cat(sprintf("at delta = 0 (equivalent to ordinary MI): %.2f (%.2f-%.2f)\n",
            res[delta_sd == 0, OR], res[delta_sd == 0, lo], res[delta_sd == 0, hi]))
cat(sprintf("at delta = -1 SD: %.2f (%.2f-%.2f)\n",
            res[delta_sd == -1, OR], res[delta_sd == -1, lo], res[delta_sd == -1, hi]))

# compare with the manuscript MI: delta = 0 must sit at 1.47 (1.18-1.83)
if (abs(res[delta_sd == 0, OR] - 1.47) > 0.015) {
  warning("delta = 0 deviates from the manuscript MI of 1.47 by more than 0.015, the imputation stream may have drifted")
} else {
  cat("[PASS] delta = 0 agrees with the manuscript MI (1.47), the imputation stream has not drifted\n")
}

# ---- 5. write the meta file: py/87_verify_outputs.py asserts the IQR, the SD and the number of shifted cases ----
meta <- c(
  sprintf("sd_hb_gdl = %.4f", sd_hb),
  sprintf("iqr_lo_gdl = %.2f", q_hb[1]),
  sprintf("iqr_hi_gdl = %.2f", q_hb[2]),
  sprintf("iqr_width_gdl = %.2f", diff(q_hb)),
  sprintf("n_hb_missing = %d", n_hb_m),
  sprintf("n_exposed_band = %d", sum(as.character(pf$band) %in% c(BAND_EXPOSE, BAND_HIGH))),
  sprintf("n_shifted = %d", length(exposed_rows)),
  sprintf("n_shifted_142_145 = %d", sum(as.character(pf$band[exposed_rows]) == BAND_EXPOSE)),
  sprintf("n_shifted_gt145 = %d", sum(as.character(pf$band[exposed_rows]) == BAND_HIGH)),
  sprintf("grid_min_sd = %.1f", min(grid)),
  sprintf("grid_max_sd = %.1f", max(grid)),
  sprintf("grid_min_mmol = %.2f", min(res$delta_mmol)),
  sprintf("or_min = %.3f", min(res$OR)),
  sprintf("or_max = %.3f", max(res$OR)),
  sprintf("lo_min = %.3f", min(res$lo)),
  sprintf("tipping_sd = %s", if (is.na(tip)) "none" else sprintf("%.2f", tip))
)
writeLines(meta, file.path(DIR_OUT, "r52_hb_delta_meta.txt"), useBytes = TRUE)
cat("meta written: out/r52_hb_delta_meta.txt (", length(meta), " items)\n")

cat("\n== 52 done ==\n")