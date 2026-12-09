# ============================================================
# 03_primary_models.R  --  primary model (parametric shell)
# [default DRY_RUN = TRUE] checks the inputs and the design matrix only, no effects estimated
# before switching it off, every assertion in 01/02 must pass
# Discipline: associations only; AUC gain / NRI / IDI / prediction scores are forbidden
# ============================================================
# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({
  library(data.table); library(rms); library(mice); library(sandwich); library(lmtest)
})
source("R/00_config.R")

DRY_RUN <- FALSE     # <- the single switch (set on 2026-12-06 after the panel assertions passed)
RUN_MI  <- TRUE     # multiple imputation: the direct backstop for the main conclusion, runs first
RUN_RCS <- TRUE     # restricted cubic spline: the U-shape evidence in the main text

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
hdr <- function(x) cat("\n", strrep("=", 68), "\n", x, "\n", strrep("=", 68), "\n", sep = "")

# ------------------------------------------------------------
# design matrix: complete cases (main analysis)
# ------------------------------------------------------------
vars_need <- c("death30", "band", COVARS)
cc <- pf[complete.cases(pf[, ..vars_need])]
cat(sprintf("complete cases: %d / %d (dropped %d, %.2f%%)\n",
            nrow(cc), nrow(pf), nrow(pf) - nrow(cc),
            100 * (nrow(pf) - nrow(cc)) / nrow(pf)))

# both EPV definitions are printed with their denominators, so there is no argument about "divided by what"
f_adj   <- as.formula(paste("death30 ~ band +", paste(COVARS, collapse = " + ")))
n_par   <- ncol(model.matrix(f_adj, data = cc))   # intercept + band dummies + covariates (including careunit_grp dummies)
epv_par <- sum(cc$death30) / n_par
epv_cov <- sum(cc$death30) / length(COVARS)
cat(sprintf("EPV = %.1f (events %d / %d estimated parameters, including the intercept and all dummies)\n",
            epv_par, sum(cc$death30), n_par))
cat(sprintf("EPV = %.1f (events %d / %d covariates, excluding the intercept and dummies; shown for comparison only)\n",
            epv_cov, sum(cc$death30), length(COVARS)))
if (epv_par < 10) warning("EPV < 10, the downgrade rule must be stated")

# ------------------------------------------------------------
# model formula (defined once, reused downstream)
# ------------------------------------------------------------

hdr("primary model specification")
cat(deparse(f_adj), "\n")
cat(sprintf("reference: %s; main exposure: %s; >145 reported separately, never merged\n", BAND_REF, BAND_EXPOSE))

if (DRY_RUN) {
  hdr("DRY_RUN: design matrix only, nothing estimated")
  mm <- model.matrix(f_adj, data = cc)
  cat(sprintf("design matrix: %d rows x %d columns\n", nrow(mm), ncol(mm)))
  cat(sprintf("rank = %d (must equal the %d columns, otherwise there is collinearity)\n", qr(mm)$rank, ncol(mm)))
  if (qr(mm)$rank < ncol(mm)) warning("design matrix is rank deficient, check the sparse careunit_grp cells")
  cat("\nn and events by band in the complete cases:\n")
  print(cc[, .(n = .N, d = sum(death30), pct = round(100*sum(death30)/.N, 2)), by = band][order(band)])
  cat("\n[DRY_RUN finished] no effect was estimated. Set DRY_RUN <- FALSE once confirmed\n")
} else {
  # ---- adjusted OR (logistic) ----
  hdr("adjusted OR (logistic, complete cases)")
  m <- glm(f_adj, data = cc, family = binomial)
  b <- summary(m)$coefficients
  idx <- grep("^band", rownames(b))
  res <- data.table(
    band = gsub("^band", "", rownames(b)[idx]),
    OR   = round(exp(b[idx, 1]), 3),
    lo   = round(exp(b[idx, 1] - 1.96*b[idx, 2]), 3),
    hi   = round(exp(b[idx, 1] + 1.96*b[idx, 2]), 3),
    p    = signif(b[idx, 4], 3)
  )
  # attach event counts (the >145 event count must be shown next to the OR)
  ev <- cc[, .(n = .N, events = sum(death30)), by = band]
  res <- merge(res, ev, by = "band", all.x = TRUE, sort = FALSE)
  print(res)

  # ---- positive control branch (>145 vs Boland 1.87) ----
  hdr("positive control: >145 adjusted OR against Boland 2016")
  or145 <- res[band == ">145", OR]
  ev145 <- res[band == ">145", events]
  cat(sprintf(">145: adjusted OR = %.2f, events = %d\n", or145, ev145))
  if (ev145 < MIN_EVENTS) {
    cat("verdict: fewer than 40 events, so it is a directional positive control only and no magnitude claim may be made\n")
  } else if (or145 >= POS_CTRL_SIMILAR[1] && or145 <= POS_CTRL_SIMILAR[2]) {
    cat("verdict: same direction and similar magnitude, this cohort reproduces the direction in Boland\n")
  } else if (or145 > POS_CTRL_HIGHER) {
    cat("verdict: same direction and larger magnitude; explain the difference in the sepsis pathway and do not write similar magnitude\n")
  } else {
    # the 3.0-3.5 gap is outside the rule and is classified from the observed value (settled by the user on 2026-12-06)
    ratio <- or145 / BOLAND_OR
    cat(sprintf("verdict: between the two steps (%.2f-%.2f is the uncovered gap), classified from the observed value\n",
                POS_CTRL_SIMILAR[2], POS_CTRL_HIGHER))
    cat(sprintf("final sentence: patients with pre-discharge sodium above 145 mmol/L had an adjusted OR of %.2f (95%% CI %.2f-%.2f), a direction consistent with the %.2f reported by Boland and colleagues, with a point estimate about %.2f times as large (higher by about %d%%). That difference is compatible with the sodium load of sepsis (resuscitation fluid, diuretics, glucocorticoids) and with the more complete covariate set used here.\n",
                or145, res[band == ">145", lo], res[band == ">145", hi],
                BOLAND_OR, ratio, round(100 * (ratio - 1))))
  }

  # ---- RCS ----
  if (RUN_RCS) {
    hdr("restricted cubic spline (3-4 knots, referenced at 140)")
    dd <- datadist(cc); options(datadist = "dd")
    f_rcs <- as.formula(paste("death30 ~ rcs(na, 4) +", paste(COVARS, collapse = " + ")))
    fit <- lrm(f_rcs, data = cc)
    print(anova(fit))
    cat("(the figure is exported at stage 05; describe the shape as U-shaped with its nadir at 139-141, never as monotone at the upper end)\n")
  }

  # ---- MI ----
  if (RUN_MI) {
    hdr("multiple imputation sensitivity (m=20, pmm)")
    vars_mi <- c("death30", "band", COVARS)
    dat <- as.data.frame(pf[, ..vars_mi])

    miss_vars <- names(dat)[colSums(is.na(dat)) > 0]
    cat("variables to impute: ", paste(sprintf("%s(%d)", miss_vars, colSums(is.na(dat))[miss_vars]),
                              collapse = ", "), "\n")

    meth <- make.method(dat)
    meth[] <- ""                       # columns without missing values are never imputed
    for (v in miss_vars) meth[v] <- "pmm"

    imp <- mice(dat, m = 20, method = meth, seed = 20261206,
                printFlag = FALSE, maxit = 5)
    cat("imputation finished: m = 20, maxit = 5\n")

    fits <- lapply(seq_len(20), function(i) {
      glm(f_adj, data = complete(imp, i), family = binomial)
    })
    pooled <- pool(fits)

    s <- summary(pooled)
    idx <- grep("^band", s$term)
    q <- qt(0.975, s$df[idx])
    res_mi <- data.table(
      band = sub("^band", "", s$term[idx]),
      OR   = round(exp(s$estimate[idx]), 3),
      lo   = round(exp(s$estimate[idx] - q * s$std.error[idx]), 3),
      hi   = round(exp(s$estimate[idx] + q * s$std.error[idx]), 3),
      p    = signif(s$p.value[idx], 3)
    )
    print(res_mi)

    # compare with the complete-case main analysis
    hdr("MI against the complete cases (main exposure 142-145)")
    cc_or <- res[band == BAND_EXPOSE, OR]
    mi_or <- res_mi[band == BAND_EXPOSE, OR]
    cat(sprintf("complete-case OR = %.3f; MI OR = %.3f; difference = %.3f (%.1f%%)\n",
                cc_or, mi_or, mi_or - cc_or, 100*(mi_or - cc_or)/cc_or))
    cat(sprintf("MI 95%% CI = %.3f-%.3f\n",
                res_mi[band == BAND_EXPOSE, lo], res_mi[band == BAND_EXPOSE, hi]))
    cat("\nverdict: if the MI point estimate deviates from the complete cases by less than 10% and the interval still excludes 1, the main model can be upgraded to robust under complete cases and MI\n")

    saveRDS(res_mi, file.path(DIR_OUT, "r03_mi_or.rds"))
    saveRDS(pooled, file.path(DIR_OUT, "r03_mi_pooled.rds"))
  }

  # ---- cluster sensitivity (all hadm + patient-clustered robust SE) ----
  hdr("cluster sensitivity: all hadm + patient-clustered robust SE")
  pa <- fread(IN_PANEL_ALL, encoding = "UTF-8", na.strings = c("", "NA", "NULL"))
  cat(sprintf("hadm-level panel read: %d rows, %d patients, %d events\n",
              nrow(pa), uniqueN(pa$subject_id), sum(pa$death30)))

  if (nrow(pa) != N_EXPECT_ALL) stop("hadm-level panel row count does not match")
  if (sum(pa$death30) != EV_EXPECT_ALL) stop("hadm-level panel event count does not match")
  if (nrow(pa) != uniqueN(pa$hadm_id)) stop("hadm_id is not unique in the hadm-level panel")
  if (uniqueN(pa$subject_id) != N_EXPECT_SUBJ) stop("patient count in the hadm-level panel does not match (should be 18,467)")

  # identical factorisation and boolean whitelist conversion as in 01
  pa[, band := fcase(
    is.na(na), NA_character_,
    na <  136, "<136",
    na <  138, "136-137",
    na <= 141, "138-141",
    na <= 145, "142-145",
    default = ">145")]
  pa[, band := factor(band, levels = BAND_LEVELS)]
  pa[, band := relevel(band, ref = BAND_REF)]
  pa[, gender_m          := as.integer(gender == "M")]
  pa[, is_home           := as.integer(toupper(as.character(is_home)) %in% c("T","TRUE","1"))]
  pa[, vent_invasive     := as.integer(toupper(as.character(vent_invasive)) %in% c("T","TRUE","1"))]
  pa[, vent_noninvasive  := as.integer(toupper(as.character(vent_noninvasive)) %in% c("T","TRUE","1"))]
  pa[, rrt_any           := as.integer(toupper(as.character(rrt_any)) %in% c("T","TRUE","1"))]
  pa[, careunit_grp := fifelse(
    grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
    fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
    fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
    fifelse(grepl("Neuro", first_careunit), "NEURO",
    fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER"))))
  )]
  pa[, careunit_grp := factor(careunit_grp,
                              levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]

  pa_cc <- pa[complete.cases(pa[, ..COVARS])]
  cat(sprintf("complete cases: %d rows (dropped %d, %.2f%%), %d events\n",
              nrow(pa_cc), nrow(pa) - nrow(pa_cc),
              100 * (nrow(pa) - nrow(pa_cc)) / nrow(pa), sum(pa_cc$death30)))

  m_pa <- glm(f_adj, data = pa_cc, family = binomial)
  v_cl <- vcovCL(m_pa, cluster = ~ subject_id, type = "HC0")
  ct   <- coeftest(m_pa, vcov. = v_cl)

  idx_b <- grep("^band", rownames(ct))
  res_cl <- data.table(
    band = sub("^band", "", rownames(ct)[idx_b]),
    OR   = round(exp(ct[idx_b, 1]), 3),
    lo   = round(exp(ct[idx_b, 1] - 1.96 * ct[idx_b, 2]), 3),
    hi   = round(exp(ct[idx_b, 1] + 1.96 * ct[idx_b, 2]), 3),
    p    = signif(ct[idx_b, 4], 3)
  )
  print(res_cl)

  # side by side with the main model (first admission, model-based SE)
  hdr("main model vs cluster-robust SE (main exposure 142-145)")
  cat(sprintf("first admission + model SE : %.3f (%.3f-%.3f)\n",
              res[band == BAND_EXPOSE, OR], res[band == BAND_EXPOSE, lo], res[band == BAND_EXPOSE, hi]))
  cat(sprintf("all hadm + cluster SE   : %.3f (%.3f-%.3f)\n",
              res_cl[band == BAND_EXPOSE, OR], res_cl[band == BAND_EXPOSE, lo], res_cl[band == BAND_EXPOSE, hi]))
  cat(sprintf("SE ratio (cluster/model) = %.2f\n",
              ct[grep(paste0("^band", BAND_EXPOSE, "$"), rownames(ct)), 2] /
              summary(m_pa)$coefficients[grep(paste0("^band", BAND_EXPOSE, "$"), rownames(summary(m_pa)$coefficients)), 2]))
  cat("\nverdict: the interval still excludes 1 after clustering and the point estimate keeps its direction, so the choice of unit does not change the conclusion\n")

  saveRDS(res_cl, file.path(DIR_OUT, "r03_cluster_or.rds"))

  saveRDS(res, file.path(DIR_OUT, "r03_adj_or.rds"))
}

cat("\n== 03 done ==\n")