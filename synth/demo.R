# ============================================================
# demo.R  --  synthetic-data end-to-end demo: exercises the main model without touching MIMIC
#
# Three things:
#   1. build a synthetic panel with the same structure as out/t1_pf.csv using synth/make_synth_data.R
#   2. use a temporary directory as MIMIC_PROJ and apply the same factorisation and formula as R/03
#   3. run complete-case logistic plus multiple imputation and check that the planted effect is recovered
#
# Deliberately not done:
#   - no real data are read from out/ and nothing is written to out/ (only tempdir)
#   - paper numbers are not reproduced; the assertions ask "is the code path right", not "do the results look alike"
#
# Usage (from the project root):
#   Rscript synth/demo.R            # 12,000 cases by default
#   Rscript synth/demo.R --n 8000 --seed 7
# ============================================================
suppressPackageStartupMessages({
  library(data.table); library(mice); library(sandwich); library(lmtest)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default) {
  i <- match(flag, args)
  if (is.na(i)) return(default)
  args[i + 1L]
}
N_SYNTH  <- as.integer(get_arg("--n", 12000L))
SEED_SYN <- as.integer(get_arg("--seed", 20261207L))
BANNER <- strrep("!", 72)

stage <- file.path(tempdir(), "mimic_synth_stage")
unlink(stage, recursive = TRUE)
dir.create(file.path(stage, "out"), recursive = TRUE)
dir.create(file.path(stage, "R"), recursive = TRUE)
file.copy("R/00_config.R", file.path(stage, "R", "00_config.R"), overwrite = TRUE)

Sys.setenv(MIMIC_PROJ = stage)
source(file.path(stage, "R", "00_config.R"))   # borrows BAND_* and COVARS only; every path stays inside stage
source("synth/make_synth_data.R")

# The log goes under out/, which is a run directory and is not part of the checksum list,
# so running the demo cannot invalidate SHA256SUMS.txt the way a shipped log would.
dir.create("out", showWarnings = FALSE, recursive = TRUE)
log_path <- file.path("out", "DEMO_OUTPUT.txt")
con <- file(log_path, open = "wt")
sink(con, split = TRUE)

cat(BANNER, "\n")
cat("Synthetic-data demo -- every number printed here comes from synthetic data, not from the paper
")
cat(BANNER, "\n\n")
cat(sprintf("R %s.%s / n = %d / seed = %d\n", R.version$major, R.version$minor,
            N_SYNTH, SEED_SYN))
cat(sprintf("Temporary MIMIC_PROJ: %s\n\n", stage))

# ------------------------------------------------------------
# 1. Build the data and write the two CSVs under the names the real panel uses
# ------------------------------------------------------------
pf <- make_synth_panel(N_SYNTH, SEED_SYN, band_levels = BAND_LEVELS)
cat(sprintf("panel generated: %d rows x %d cols; events %d (%.2f%%); calibration intercept %.3f\n",
            nrow(pf), ncol(pf), sum(pf$death30),
            100 * mean(pf$death30), attr(pf, "intercept")))
cat(sprintf("hb missing %d (%.2f%%); cr missing %d (%.2f%%)\n",
            sum(is.na(pf$hb)), 100 * mean(is.na(pf$hb)),
            sum(is.na(pf$cr)), 100 * mean(is.na(pf$cr))))

# hadm-level panel: 20% of patients get a repeat admission, so the cluster branch is exercised
extra <- pf[sample.int(nrow(pf), round(0.2 * nrow(pf)))]
extra[, hadm_id := hadm_id + 500000L]
pa <- rbind(pf, extra, fill = TRUE)
fwrite(pf, file.path(stage, "out", "t1_pf.csv"), na = "")
fwrite(pa, file.path(stage, "out", "t1_pa.csv"), na = "")
cat(sprintf("written: t1_pf.csv %d rows; t1_pa.csv %d rows (%d patients)\n\n",
            nrow(pf), nrow(pa), uniqueN(pa$subject_id)))

# ------------------------------------------------------------
# 2. Read back and factorise with the same rules as R/01 and R/03
# ------------------------------------------------------------
pf <- fread(file.path(stage, "out", "t1_pf.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"))
pf[, band := factor(band, levels = BAND_LEVELS)]
pf[, band := relevel(band, ref = BAND_REF)]
pf[, gender_m := as.integer(gender == "M")]
pf[, is_home := as.integer(as.character(is_home) %in% c("T", "TRUE", "1"))]
pf[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
    fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
      fifelse(grepl("Neuro", first_careunit), "NEURO",
        fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))
]
pf[, careunit_grp := factor(careunit_grp,
                            levels = c("MICU", "MICU_SICU", "SICU", "CVICU_CCU",
                                       "NEURO", "OTHER"))]

vars_need <- c("death30", "band", COVARS)
cc <- pf[complete.cases(pf[, ..vars_need])]
cat(sprintf("complete cases: %d / %d (dropped %d, %.2f%%)\n", nrow(cc), nrow(pf),
            nrow(pf) - nrow(cc), 100 * (nrow(pf) - nrow(cc)) / nrow(pf)))

f_adj <- as.formula(paste("death30 ~ band +", paste(COVARS, collapse = " + ")))
n_par <- ncol(model.matrix(f_adj, data = cc))
cat(sprintf("EPV = %.1f (events %d / %d parameters)\n\n", sum(cc$death30) / n_par,
            sum(cc$death30), n_par))

# ------------------------------------------------------------
# 3. Complete-case logistic
# ------------------------------------------------------------
m <- glm(f_adj, data = cc, family = binomial)
b <- summary(m)$coefficients
idx <- grep("^band", rownames(b))
res <- data.table(band = sub("^band", "", rownames(b)[idx]),
                  OR = round(exp(b[idx, 1]), 3),
                  lo = round(exp(b[idx, 1] - 1.96 * b[idx, 2]), 3),
                  hi = round(exp(b[idx, 1] + 1.96 * b[idx, 2]), 3),
                  p = signif(b[idx, 4], 3))
print(res)

or_x <- res[band == BAND_EXPOSE, OR]
lo_x <- res[band == BAND_EXPOSE, lo]
hi_x <- res[band == BAND_EXPOSE, hi]
cat(sprintf("\nplanted truth for 142-145: OR = %.3f; estimate on synthetic data: %.3f (%.3f-%.3f)\n",
            exp(0.55), or_x, lo_x, hi_x))

# ------------------------------------------------------------
# 4. Multiple imputation (m = 20, pmm, same settings as the main analysis)
# ------------------------------------------------------------
dat <- as.data.frame(pf[, ..vars_need])
miss_vars <- names(dat)[colSums(is.na(dat)) > 0]
meth <- make.method(dat)
meth[] <- ""
for (v in miss_vars) meth[v] <- "pmm"
set.seed(20261206)
imp <- mice(dat, m = 20, method = meth, seed = 20261206, printFlag = FALSE, maxit = 5)
fits <- lapply(seq_len(20), function(i) glm(f_adj, data = complete(imp, i),
                                            family = binomial))
s <- summary(pool(fits))
j <- grep(paste0("^band", BAND_EXPOSE, "$"), s$term)
q <- qt(0.975, s$df[j])
or_mi <- exp(s$estimate[j])
lo_mi <- exp(s$estimate[j] - q * s$std.error[j])
hi_mi <- exp(s$estimate[j] + q * s$std.error[j])
cat(sprintf("\nimputed variables: %s\n", paste(sprintf("%s(%d)", miss_vars,
            colSums(is.na(dat))[miss_vars]), collapse = ", ")))
cat(sprintf("MI 142-145: %.3f (%.3f-%.3f)\n", or_mi, lo_mi, hi_mi))
cat(sprintf("deviation from complete cases: %.1f%%\n", 100 * (or_mi - or_x) / or_x))

# ------------------------------------------------------------
# 5. Cluster-robust SE (hadm-level panel)
# ------------------------------------------------------------
pa <- fread(file.path(stage, "out", "t1_pa.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"))
pa[, band := factor(band, levels = BAND_LEVELS)]
pa[, band := relevel(band, ref = BAND_REF)]
pa[, gender_m := as.integer(gender == "M")]
pa[, is_home := as.integer(as.character(is_home) %in% c("T", "TRUE", "1"))]
pa[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
    fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
      fifelse(grepl("Neuro", first_careunit), "NEURO",
        fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))
]
pa[, careunit_grp := factor(careunit_grp,
                            levels = c("MICU", "MICU_SICU", "SICU", "CVICU_CCU",
                                       "NEURO", "OTHER"))]
pa_cc <- pa[complete.cases(pa[, ..COVARS])]
m_pa <- glm(f_adj, data = pa_cc, family = binomial)
ct <- coeftest(m_pa, vcov. = vcovCL(m_pa, cluster = ~ subject_id, type = "HC0"))
k <- grep(paste0("^band", BAND_EXPOSE, "$"), rownames(ct))
cat(sprintf("\ncluster branch: %d rows / %d patients; 142-145 cluster OR %.3f (%.3f-%.3f)\n",
            nrow(pa_cc), uniqueN(pa_cc$subject_id), exp(ct[k, 1]),
            exp(ct[k, 1] - 1.96 * ct[k, 2]), exp(ct[k, 1] + 1.96 * ct[k, 2])))

# ------------------------------------------------------------
# 5b. Absolute risk: band-level observed risk and the risk difference against the reference band
#     R/44_absrisk_readm.R does this arithmetic on the paper panel; the same arithmetic runs here on
#     synthetic data, so that a reader can see an OR and a risk difference produced by one script.
# ------------------------------------------------------------
risk_tab <- cc[, .(n = .N, events = sum(death30), risk = mean(death30)), by = band]
setorder(risk_tab, band)
risk_ref <- risk_tab[band == BAND_REF, risk]
n_ref <- risk_tab[band == BAND_REF, n]
risk_tab[, rd_pp := 100 * (risk - risk_ref)]
se_rd <- sqrt(risk_tab$risk * (1 - risk_tab$risk) / risk_tab$n +
              risk_ref * (1 - risk_ref) / n_ref)
risk_tab[, `:=`(rd_lo = 100 * (risk - risk_ref) - 100 * 1.96 * se_rd,
                rd_hi = 100 * (risk - risk_ref) + 100 * 1.96 * se_rd)]

cat("\nband-level absolute risk (synthetic panel, complete cases)\n")
print(risk_tab[, .(band, n, events, risk_pct = round(100 * risk, 2),
                   rd_pp = round(rd_pp, 2), rd_lo = round(rd_lo, 2), rd_hi = round(rd_hi, 2))])
cat(sprintf("reference band %s: %.2f%% of %d cases\n",
            BAND_REF, 100 * risk_ref, n_ref))

rd_pp_x <- risk_tab[band == BAND_EXPOSE, rd_pp]
rd_lo_x <- risk_tab[band == BAND_EXPOSE, rd_lo]
rd_hi_x <- risk_tab[band == BAND_EXPOSE, rd_hi]
cat(sprintf("risk difference for %s: %.2f pp (%.2f to %.2f)\n",
            BAND_EXPOSE, rd_pp_x, rd_lo_x, rd_hi_x))

# ------------------------------------------------------------
# 6. Assertions: only ask whether the code path is right
# ------------------------------------------------------------
cat("\n", strrep("-", 72), "\nAssertions\n", strrep("-", 72), "\n", sep = "")
chk <- function(label, ok, detail) {
  cat(sprintf("[%s] %s: %s\n", if (isTRUE(ok)) "PASS" else "FAIL", label, detail))
  isTRUE(ok)
}
ok <- c(
  chk("row count matches", nrow(pf) == N_SYNTH, sprintf("%d / %d", nrow(pf), N_SYNTH)),
  chk("event rate between 2 and 8%", mean(pf$death30) > 0.02 && mean(pf$death30) < 0.08,
      sprintf("%.2f%%", 100 * mean(pf$death30))),
  chk("complete cases fewer than the full sample", nrow(cc) < nrow(pf),
      sprintf("%d < %d", nrow(cc), nrow(pf))),
  chk("design matrix full rank", qr(model.matrix(f_adj, data = cc))$rank == n_par,
      sprintf("rank %d / %d columns", qr(model.matrix(f_adj, data = cc))$rank, n_par)),
  chk("main exposure points upward", or_x > 1, sprintf("OR %.3f", or_x)),
  chk(sprintf("main exposure CI %s", if (N_SYNTH >= 8000) "excludes 1" else "brackets its point estimate"),
      if (N_SYNTH >= 8000) lo_x > 1 else (lo_x < or_x && or_x < hi_x),
      sprintf("%.3f-%.3f (n = %d; below 8000 the CI can cross 1 by sampling noise)", lo_x, hi_x, N_SYNTH)),
  chk("point estimate close to the planted value", abs(log(or_x) - 0.55) < 0.25,
      sprintf("log(OR) %.3f vs 0.55", log(or_x))),
  chk("MI agrees with complete cases", abs(or_mi - or_x) / or_x < 0.15,
      sprintf("deviation %.1f%%", 100 * (or_mi - or_x) / or_x)),
  chk("direction unchanged after clustering", exp(ct[k, 1]) > 1, sprintf("OR %.3f", exp(ct[k, 1]))),
  chk("estimates all finite", all(is.finite(c(or_x, lo_x, hi_x, or_mi, lo_mi, hi_mi))),
      "all finite"),
  chk("exposure band risk above the reference band",
      risk_tab[band == BAND_EXPOSE, risk] > risk_ref,
      sprintf("%.2f%% vs %.2f%%", 100 * risk_tab[band == BAND_EXPOSE, risk], 100 * risk_ref)),
  chk("risk difference is reported in percentage points, not as an OR",
      is.finite(rd_pp_x) && abs(rd_pp_x) < 50, sprintf("%.2f pp", rd_pp_x)),
  chk("risk-difference CI brackets its point estimate",
      rd_lo_x < rd_pp_x && rd_pp_x < rd_hi_x,
      sprintf("%.2f in %.2f to %.2f", rd_pp_x, rd_lo_x, rd_hi_x))
)

cat(sprintf("\nresult: %d / %d passed%s\n", sum(ok), length(ok),
            if (all(ok)) ", the code path runs without MIMIC access" else ", some assertions failed"))

sink()
close(con)
cat(sprintf("\nlog written to %s\n", log_path))
if (!all(ok)) quit(status = 1L)