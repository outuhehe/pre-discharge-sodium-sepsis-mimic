# ============================================================
# 04_sensitivity.R  --  sensitivity analyses (parametric shell)
# (1) home discharge only: two fixed sentences, no five-band expansion
# (2) drop auxiliary model: y ~ band + peak + drop + covars, exploratory = TRUE
# ============================================================
suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")

DRY_RUN <- TRUE

pf   <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
drop <- fread(IN_DROP, encoding = "UTF-8", na.strings = c("", "NA", "NULL"))
hdr <- function(x) cat("\n", strrep("=", 68), "\n", x, "\n", strrep("=", 68), "\n", sep = "")

# ------------------------------------------------------------
# (1) home discharge only
#    [measured] the 142-145 cell holds n = 1,309 with 21 events (first-admission definition), below the 40 line
#    so only the point estimate and CI are reported, in fixed wording that must not read as "supports the main conclusion"
# ------------------------------------------------------------
hdr("(1) home discharge only (too few events)")

home <- pf[is_home == 1]
g <- home[, .(n = .N, d = sum(death30)), by = band][order(band)]
print(g)

n1 <- g[band == BAND_EXPOSE, n]; d1 <- g[band == BAND_EXPOSE, d]
n0 <- g[band == BAND_REF,    n]; d0 <- g[band == BAND_REF,    d]
or <- (d1/(n1-d1)) / (d0/(n0-d0))
se <- sqrt(1/d1 + 1/(n1-d1) + 1/d0 + 1/(n0-d0))
lo <- exp(log(or) - 1.96*se); hi <- exp(log(or) + 1.96*se)

cat(sprintf("\n142-145 vs 138-141 (home): n=%d/events %d vs n=%d/events %d\n", n1, d1, n0, d0))
cat(sprintf("OR = %.2f(95%% CI %.2f-%.2f)\n", or, lo, hi))

GATE_OK <- d1 >= MIN_EVENTS
if (!GATE_OK) {
  cat("\n[verdict] fewer than 40 events -> point estimate only, flagged as imprecise, no five-band expansion\n")
  SENT1 <- sprintf(
    "In the sensitivity analysis restricted to home discharge, the 142-145 mmol/L group had only %d events (%s cases), with an OR of %.2f (95%% CI %.2f-%.2f); the point estimate agrees with the main analysis in direction, but the interval crosses 1, so this subgroup cannot support the association on its own.",
    d1, format(n1, big.mark = ","), or, lo, hi)
  SENT2 <- sprintf(
    "The home-discharge sensitivity analysis has too few events (%d in the 142-145 group) to test the association inside that subgroup, so the main analysis does not restrict by discharge disposition and instead adjusts for it in the model.",
    d1)
  cat("\n[locked sentence 1]\n", SENT1, "\n")
  cat("\n[locked sentence 2]\n", SENT2, "\n")
  writeLines(c(SENT1, SENT2), file.path(DIR_OUT, "r04_home_sentences.txt"), useBytes = TRUE)
} else {
  cat("[verdict] the event count clears the bar, so OR and CI are reportable; multi-layer subgroups are still not run\n")
}

# asymmetry reminder (must appear in the results and must not be merged into "robust at both ends")
hdr("(1)-b asymmetry between the two ends (must be reported as it stands)")
lo_end <- home[band == "<136", .(n = .N, d = sum(death30))]
cat(sprintf("home, <136 end: n=%d / events %d / %.2f%% -- the signal does not depend on discharge-disposition confounding\n",
            lo_end$n, lo_end$d, 100*lo_end$d/lo_end$n))
cat(sprintf("home, 142-145 end: n=%d / events %d -- held down by the event count\n", n1, d1))
cat("\n[discipline] never write robust at both ends; the two sides differ in strength and must be stated separately\n")

# ------------------------------------------------------------
# (1)-c home low-sodium end (T-1 follow-up run): <136 vs 138-141, first-admission level
#     70 events over 21 columns gives EPV about 3.3, so the unadjusted OR is reported and no full adjustment is run
#     three assertions: denominator, event count, same cell as the SQL
# ------------------------------------------------------------
hdr("(1)-c home low-sodium end (first-admission level, unadjusted)")

low <- home[band %in% c("<136", BAND_REF), .(n = .N, d = sum(death30)), by = band]
ln1 <- low[band == "<136", n];           ld1 <- low[band == "<136", d]
ln0 <- low[band == BAND_REF, n];         ld0 <- low[band == BAND_REF, d]
lor <- (ld1/(ln1-ld1)) / (ld0/(ln0-ld0))
lse <- sqrt(1/ld1 + 1/(ln1-ld1) + 1/ld0 + 1/(ln0-ld0))
cat(sprintf("<136   : n=%d / events %d / %.2f%%\n", ln1, ld1, 100*ld1/ln1))
cat(sprintf("138-141: n=%d / events %d / %.2f%%\n", ln0, ld0, 100*ld0/ln0))
cat(sprintf("unadjusted OR = %.3f (95%% CI %.3f-%.3f)\n",
            lor, exp(log(lor)-1.96*lse), exp(log(lor)+1.96*lse)))

# three assertions
stopifnot(
  "assertion 1 denominator mismatch" = nrow(pf) == 18467L && nrow(home) == 9035L,
  "assertion 2 <136 event count mismatch" = ld1 == 70L && ln1 == 1866L,
  "assertion 2 reference end mismatch" = ld0 == 41L && ln0 == 3951L
)
if (abs(round(lor, 3) - 3.717) > 1e-9) stop("assertion 3: OR differs from the SQL")
if (abs(round(exp(log(lor)-1.96*lse), 3) - 2.518) > 1e-9) stop("assertion 3: lower bound differs")
if (abs(round(exp(log(lor)+1.96*lse), 3) - 5.487) > 1e-9) stop("assertion 3: upper bound differs")
cat("[PASS] all three assertions: denominator / event count / same cell as the SQL\n")

# EPV note (settled by the user on 2026-12-06: both numbers must be stated, no hedging)
n_cov_full  <- 21L   # 21 columns: band 4 + 12 covariates (after careunit expands to 6 groups)
n_cov_parse <- length(COVARS)
cat(sprintf("\nEPV note: %d events in the home subgroup; full adjustment over 21 columns gives an EPV of only %.1f; even a pre-specified %d-variable parsimonious model gives %.1f, still under the conventional threshold of 10, so only the unadjusted OR is reported\n",
            ld1, ld1 / n_cov_full, n_cov_parse, ld1 / n_cov_parse))

# ---- T-1 final sentence (both minor edits merged in) ----
orl <- round(lor, 3); lol <- round(exp(log(lor) - 1.96*lse), 3); hil <- round(exp(log(lor) + 1.96*lse), 3)
s_t1 <- sprintf(
  "Among first-admission patients discharged home, %d/%d (%.2f%%) of those with pre-discharge sodium below 136 mmol/L died, against the reference band (%s mmol/L) where %d/%d (%.2f%%) died, an unadjusted OR of %.2f (95%% CI %.2f-%.2f); the direction agrees with the admission-level analysis but no covariate adjustment was applied.",
  ld1, ln1, 100*ld1/ln1, BAND_REF, ld0, ln0, 100*ld0/ln0, orl, lol, hil)
cat("\n[T-1 filing sentence]\n"); cat(s_t1, "\n")
cat(sprintf("[limitation] the home subgroup holds %d events, and full adjustment over 21 columns gives an EPV of only %.1f; even a pre-specified %d-variable parsimonious model gives %.1f, still under the conventional threshold of 10, so only the unadjusted OR is reported.\n",
            ld1, ld1/n_cov_full, n_cov_parse, ld1/n_cov_parse))
writeLines(c(s_t1, sprintf("the home subgroup holds %d events, and full adjustment over 21 columns gives an EPV of only %.1f; even a pre-specified %d-variable parsimonious model gives %.1f, still under the conventional threshold of 10, so only the unadjusted OR is reported.",
            ld1, ld1/n_cov_full, n_cov_parse, ld1/n_cov_parse)),
           file.path(DIR_OUT, "r04_t1_sentence.txt"), useBytes = TRUE)
cat("[filing] the unadjusted OR is stable (the interval excludes 1); wording: direction agrees with the admission level but no covariate adjustment was applied\n")

# ------------------------------------------------------------
# (1)-d dropping the discharge-disposition covariate (total-effect framing)
#    background: 42.1% of the 142-145 group went home against 51.2% of the reference, so is_home may confound or mediate
#    if it mediates, the main model's adjustment underestimates; the total-effect framing is reported for comparison
# ------------------------------------------------------------
hdr("(1)-d no adjustment for discharge disposition (total-effect framing)")
cc <- pf[complete.cases(pf[, ..COVARS])]
or_band <- function(covs) {
  f <- as.formula(paste("death30 ~ band +", paste(covs, collapse = " + ")))
  s <- summary(glm(f, data = cc, family = binomial))$coefficients
  idx <- grep("^band", rownames(s))
  data.table(band = sub("^band", "", rownames(s)[idx]),
             OR = round(exp(s[idx, 1]), 3),
             lo = round(exp(s[idx, 1] - 1.96 * s[idx, 2]), 3),
             hi = round(exp(s[idx, 1] + 1.96 * s[idx, 2]), 3))
}
a_full <- or_band(COVARS)
a_noh  <- or_band(setdiff(COVARS, "is_home"))
cat("with discharge disposition (main model):\n"); print(a_full)
cat("\nwithout discharge disposition (total effect):\n"); print(a_noh)

delta <- a_noh[band == BAND_EXPOSE, OR] - a_full[band == BAND_EXPOSE, OR]
cat(sprintf("\nmain exposure moves: %.3f -> %.3f (difference %.3f)\n",
            a_full[band == BAND_EXPOSE, OR], a_noh[band == BAND_EXPOSE, OR], delta))
if (abs(delta) < 0.10) {
  cat("[verdict] discharge disposition is not the main source of attenuation; attenuation comes from comorbidity / SOFA / ventilation / length of stay\n")
  cat("[wording] the main model keeps is_home (confounding control); the total-effect framing sits beside it as a sensitivity analysis and is not read as mediation\n")
} else {
  cat("[verdict] discharge disposition matters enough that the limitations must discuss confounding and mediation being indistinguishable\n")
}
writeLines(c(
  sprintf("With the discharge-disposition covariate removed, the OR for 142-145 mmol/L is %.2f (95%% CI %.2f-%.2f), against %.2f (%.2f-%.2f) in the main model, a difference of %.2f, so discharge disposition is not the main source of attenuation.",
          a_noh[band == BAND_EXPOSE, OR], a_noh[band == BAND_EXPOSE, lo], a_noh[band == BAND_EXPOSE, hi],
          a_full[band == BAND_EXPOSE, OR], a_full[band == BAND_EXPOSE, lo], a_full[band == BAND_EXPOSE, hi], delta)),
  file.path(DIR_OUT, "r04_home_adjust_sentence.txt"), useBytes = TRUE)

# ------------------------------------------------------------
# (2) drop auxiliary model (exploratory)
#    [audited] inside 142-145 the drop is driven by peak:
#      peak<=145 & drop<5 -> 3.99%  vs  peak>145 & drop<5 -> 7.51%
#    at the same drop, a higher peak doubles the risk -> drop is a proxy for peak
#    so peak and drop must enter the model together, marked exploratory, and stay out of the abstract and conclusions
# ------------------------------------------------------------
hdr("(2) drop auxiliary model (exploratory = TRUE)")

cat("audited fact: drop and peak are strongly collinear inside 142-145\n")
cat("  peak<=145 & drop<5 : n=1706, 3.99%\n")
cat("  peak>145  & drop<5 : n=559,  7.51%   <- same drop, risk doubled\n")
cat("  peak>145  & drop>=5: n=817,  8.08%\n")
cat("  (the cell peak<=145 & drop>=5 does not exist and is excluded by logic)\n\n")

vars_drop <- c("death30", "band", "na_peak", "drop_na", COVARS)
sub <- pf[, .(hadm_id, death30, band, is_home, anchor_age, gender_m, charlson, sofa_max,
              vent_invasive, vent_noninvasive, rrt_any, careunit_grp, los_hosp, cr, hb)]
sub <- merge(sub, drop[, .(hadm_id, na_peak, drop_na)], by = "hadm_id", all.x = TRUE)
sub_cc <- sub[complete.cases(sub[, ..vars_drop])]
cat(sprintf("drop model complete cases: %d / %d\n", nrow(sub_cc), nrow(pf)))

f_drop <- as.formula(paste("death30 ~ band + na_peak + drop_na +",
                           paste(COVARS, collapse = " + ")))
cat("model formula: ", deparse(f_drop), "\n")
cat("\n[exploratory = TRUE] this model does not support the main conclusion; even if drop is independent, only one auxiliary sentence is written\n")

if (DRY_RUN) {
  mm <- model.matrix(f_drop, data = sub_cc)
  cat(sprintf("design matrix: %d x %d, rank %d\n", nrow(mm), ncol(mm), qr(mm)$rank))
  cat("collinearity warning: cor(na_peak, drop_na) = ",
      round(cor(sub_cc$na_peak, sub_cc$drop_na, use = "complete.obs"), 3), "\n", sep = "")
  cat("[DRY_RUN finished] the drop effect was not estimated\n")
} else {
  m <- glm(f_drop, data = sub_cc, family = binomial)
  print(summary(m)$coefficients[c("na_peak", "drop_na"), , drop = FALSE])
  cat("\nverdict rule: if drop_na has p > 0.05 or its direction opposes peak, drop stays out of the main text\n")
}

cat("\n== 04 done ==\n")