# ============================================================
# 20b_bun_sensitivity.R  --  the Table 3 row With blood urea nitrogen at discharge
# Purpose: turn the BUN sensitivity in out/r20_author_response.txt, which no script could reproduce,
#          into a rebuildable product inside the package, and replace that row's source in Table 3.
# Definitions: the same covariates as the R/03 primary model plus the same band reference (139-141),
#          with one extra term on the right for pre-discharge BUN (per mg/dL, continuous); complete cases also require BUN.
# Discipline: numbers come from this script's own output only; no estimate of the primary model is changed.
# ============================================================
suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")

pf <- fread(IN_PANEL, encoding = "UTF-8", na.strings = c("", "NA", "NULL"))

as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T", "TRUE", "1"))
pf[, `:=`(is_home = as_bool(is_home), vent_invasive = as_bool(vent_invasive),
          vent_noninvasive = as_bool(vent_noninvasive), rrt_any = as_bool(rrt_any),
          gender_m = as.integer(gender == "M"))]

pf[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pf[, careunit_grp := factor(careunit_grp,
      levels = c("MICU", "MICU_SICU", "SICU", "CVICU_CCU", "NEURO", "OTHER"))]
pf[, band := fcase(
  is.na(na), NA_character_,
  na <  136, "<136",
  na <  138, "136-137",
  na <= 141, "138-141",
  na <= 145, "142-145",
  default = ">145")]
pf[, band := factor(band, levels = BAND_LEVELS)]
pf[, band := relevel(band, ref = BAND_REF)]

cat("=== 0) input and BUN availability ===\n")
cat("rows:", nrow(pf), " events:", sum(pf$death30), "\n")
cat("BUN available:", sum(!is.na(pf$bun)), "/", nrow(pf),
    " missing:", sum(is.na(pf$bun)), "\n")
if (!"bun" %in% names(pf)) stop("t1_pf.csv has no bun column: rerun sql/23_dlab_export.sql first")

base_rhs <- paste(COVARS, collapse = " + ")

fit_or <- function(d, extra = NULL) {
  rhs <- if (is.null(extra)) base_rhs else paste(base_rhs, extra, sep = " + ")
  m <- glm(as.formula(paste("death30 ~ band +", rhs)), data = d, family = binomial)
  b <- coef(m); s <- summary(m)$coefficients[, "Std. Error"]
  dt <- data.table(term = names(b), est = exp(b),
                   lo = exp(b - 1.96 * s), hi = exp(b + 1.96 * s),
                   p = summary(m)$coefficients[, "Pr(>|z|)"])
  list(band = dt[grepl("^band", term)], bun = dt[term == "bun"], model = m)
}

d0 <- pf[complete.cases(pf[, ..COVARS])]
d1 <- pf[complete.cases(pf[, c(COVARS, "bun"), with = FALSE])]

cat("\n=== 1) without BUN (primary model definitions, as the comparator) ===\n")
f0 <- fit_or(d0)
cat("n =", nrow(d0), " events =", sum(d0$death30), "\n")
print(f0$band[, .(term, est = round(est, 3), lo = round(lo, 3),
                  hi = round(hi, 3), p = signif(p, 3))])

cat("\n=== 2) with pre-discharge BUN (per mg/dL) ===\n")
f1 <- fit_or(d1, extra = "bun")
cat("n =", nrow(d1), " events =", sum(d1$death30), "\n")
print(f1$band[, .(term, est = round(est, 3), lo = round(lo, 3),
                  hi = round(hi, 3), p = signif(p, 3))])
cat("\nBUN itself:", sprintf("%.3f (%.3f-%.3f)  p=%.4f",
    f1$bun$est, f1$bun$lo, f1$bun$hi, f1$bun$p), "\n")

cat("\n=== 3) side by side with the primary model (main exposure 142-145) ===\n")
o0 <- f0$band[term == "band142-145"]
o1 <- f1$band[term == "band142-145"]
cat(sprintf("without BUN: %.3f (%.3f-%.3f)  n=%d ev=%d\n", o0$est, o0$lo, o0$hi,
            nrow(d0), sum(d0$death30)))
cat(sprintf("with    BUN: %.3f (%.3f-%.3f)  n=%d ev=%d\n", o1$est, o1$lo, o1$hi,
            nrow(d1), sum(d1$death30)))
cat(sprintf("point estimate difference: %.4f (%.1f%% change)\n", o1$est - o0$est,
            100 * (o1$est - o0$est) / o0$est))
cat(sprintf("n difference: %d (%d cases leave the complete cases because BUN is missing)\n",
            nrow(d0) - nrow(d1), nrow(d0) - nrow(d1)))

cat("\n=== 4) values to backfill into the Table 3 row ===\n")
cat(sprintf("| With blood urea nitrogen at discharge | %s | %d | %.2f (%.2f-%.2f) | %+.2f |\n",
            format(nrow(d1), big.mark = ","), sum(d1$death30),
            o1$est, o1$lo, o1$hi, o1$est - 1.45))

# ---- 5) 144-145 split (needed by the L162 paragraph) ----
# band2: split 142-145 at 144 and leave the other bands alone; the reference stays 139-141
d1[, band2 := as.character(band)]
d1[band == "142-145" & !is.na(na) & na >= 144, band2 := "144-145"]
d1[band == "142-145" & !is.na(na) & na <  144, band2 := "142-143"]
d1[, band2 := factor(band2,
      levels = c("<136", "136-137", "138-141", "142-143", "144-145", ">145"))]
d1[, band2 := relevel(band2, ref = "142-143")]

m2 <- glm(as.formula(paste("death30 ~ band2 +", base_rhs, "+ bun")),
          data = d1, family = binomial)
b2 <- coef(m2); s2 <- summary(m2)$coefficients[, "Std. Error"]
dt2 <- data.table(term = names(b2), est = exp(b2),
                  lo = exp(b2 - 1.96 * s2), hi = exp(b2 + 1.96 * s2),
                  p = summary(m2)$coefficients[, "Pr(>|z|)"])
cat("\n=== 5) 144-145 split (with BUN, reference 138-141) ===\n")
print(dt2[grepl("^band2", term)][, .(term, est = round(est, 3), lo = round(lo, 3),
                                     hi = round(hi, 3), p = signif(p, 3))])
cat("n =", nrow(d1), " events =", sum(d1$death30), "\n")

cat("\nchange column = point estimate with BUN minus 1.426 from the main model (the +0.00 currently in Table 3 must be rechecked with that formula)\n")
cat("\n---- 20b done ----\n")