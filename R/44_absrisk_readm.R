# ============================================================
# 15_absrisk_readm.R
#   A. absolute risk difference (unadjusted, Newcombe CI plus a bootstrap check)
#   B. composite endpoint (30-day death or readmission) adjusted OR
#   C. 30-day readmission alone, adjusted OR (death is a competing event, stated as such)
# ============================================================
# E-23: RNG locked explicitly so the stream does not drift with the R version
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")
set.seed(20261206)

pf <- fread(file.path(DIR_OUT, "t1_pf_v3.csv"), encoding = "UTF-8", na.strings = c("", "NA", "NULL"))
rd <- fread(file.path(DIR_OUT, "t1_readm.csv"), encoding = "UTF-8", na.strings = c("", "NA", "NULL"))

as_bool <- function(x) as.integer(toupper(as.character(x)) %in% c("T","TRUE","1"))
pf[, `:=`(is_home = as_bool(is_home), vent_invasive = as_bool(vent_invasive),
          vent_noninvasive = as_bool(vent_noninvasive), rrt_any = as_bool(rrt_any),
          gender_m = as.integer(gender == "M"))]
pf[, careunit_grp := fifelse(
  grepl("MICU/SICU|Medical/Surgical", first_careunit), "MICU_SICU",
  fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", first_careunit), "SICU",
  fifelse(grepl("CVICU|Coronary|Cardiac", first_careunit), "CVICU_CCU",
  fifelse(grepl("Neuro", first_careunit), "NEURO",
  fifelse(grepl("MICU|Medical Intensive", first_careunit), "MICU", "OTHER")))))]
pf[, careunit_grp := factor(careunit_grp, levels = c("MICU","MICU_SICU","SICU","CVICU_CCU","NEURO","OTHER"))]
pf[, band := fcase(
  is.na(na), NA_character_,
  na <  136, "<136",
  na <  138, "136-137",
  na <= 141, "138-141",
  na <= 145, "142-145",
  default = ">145")]
pf[, band := factor(band, levels = BAND_LEVELS)]
pf[, band := relevel(band, ref = BAND_REF)]

d <- merge(pf, rd[, .(hadm_id, readm30, readm_days, comp30)], by = "hadm_id", all.x = TRUE)
stopifnot(nrow(d) == 18467, !anyNA(d$comp30))

# ---------------- Newcombe ----------------
wilson <- function(x, n, z) {
  p <- x/n; den <- 1 + z^2/n
  ctr <- (p + z^2/(2*n))/den
  hw  <- z*sqrt(p*(1-p)/n + z^2/(4*n^2))/den
  c(ctr - hw, ctr + hw)
}
newcombe <- function(x1, n1, x2, n2, conf = 0.95) {
  z <- qnorm(1 - (1-conf)/2)
  p1 <- x1/n1; p2 <- x2/n2
  w1 <- wilson(x1, n1, z); w2 <- wilson(x2, n2, z)
  est <- p1 - p2
  lo <- est - sqrt((p1 - w1[1])^2 + (w2[2] - p2)^2)
  hi <- est + sqrt((w1[2] - p1)^2 + (p2 - w2[2])^2)
  c(est, lo, hi)
}

cat("=== A. absolute risk (unadjusted) ===\n")
g <- d[, .(n = .N, ev = sum(death30)), by = band]
g[, risk := ev/n]
ref <- g[band == BAND_REF]
cat(sprintf("reference band %s: %d / %d = %.2f%%\n", BAND_REF, ref$ev, ref$n, 100*ref$risk))

out <- list()
for (i in seq_len(nrow(g))) {
  b <- g[i]
  if (b$band == BAND_REF) next
  nc <- newcombe(b$ev, b$n, ref$ev, ref$n)
  # bootstrap
  x1 <- rbinom(4000, b$n, b$risk); x2 <- rbinom(4000, ref$n, ref$risk)
  bd <- x1/b$n - x2/ref$n
  cat(sprintf("%-8s %4d/%-5d = %5.2f%%  RD=%+5.2f pp (Newcombe %+.2f to %+.2f; boot %+.2f to %+.2f)  per 1000 %+5.1f cases\n",
              b$band, b$ev, b$n, 100*b$risk, 100*nc[1], 100*nc[2], 100*nc[3],
              100*quantile(bd,.025), 100*quantile(bd,.975), 1000*nc[1]))
  out[[length(out)+1]] <- data.table(band = as.character(b$band), n = b$n, ev = b$ev,
                                     risk = round(100*b$risk,2),
                                     rd_pp = round(100*nc[1],2),
                                     rd_lo = round(100*nc[2],2), rd_hi = round(100*nc[3],2),
                                     per1000 = round(1000*nc[1],1),
                                     per1000_lo = round(1000*nc[2],1), per1000_hi = round(1000*nc[3],1))
}
# 144-145 split
sub <- d[band == "142-145"]
sub[, sub2 := fifelse(na >= 144, "144-145", "142-143")]
g2 <- sub[, .(n = .N, ev = sum(death30)), by = sub2]
g2[, risk := ev/n]
for (i in seq_len(nrow(g2))) {
  b <- g2[i]
  nc <- newcombe(b$ev, b$n, ref$ev, ref$n)
  cat(sprintf("%-8s %4d/%-5d = %5.2f%%  RD=%+5.2f pp (Newcombe %+.2f to %+.2f)  per 1000 %+5.1f cases  NNT=%.0f\n",
              b$sub2, b$ev, b$n, 100*b$risk, 100*nc[1], 100*nc[2], 100*nc[3], 1000*nc[1],
              ifelse(nc[1] > 0, 1/nc[1], NA)))
  out[[length(out)+1]] <- data.table(band = as.character(b$sub2), n = b$n, ev = b$ev,
                                     risk = round(100*b$risk,2),
                                     rd_pp = round(100*nc[1],2),
                                     rd_lo = round(100*nc[2],2), rd_hi = round(100*nc[3],2),
                                     per1000 = round(1000*nc[1],1),
                                     per1000_lo = round(1000*nc[2],1), per1000_hi = round(1000*nc[3],1))
}
abs_out <- rbindlist(out)
fwrite(abs_out, file.path(DIR_OUT, "t1_absrisk.csv"))

# ---------------- B/C adjustment ----------------
rhs0 <- paste(COVARS, collapse = " + ")
fit_show <- function(dat, y, lab) {
  dat <- dat[complete.cases(dat[, c(COVARS, y), with = FALSE])]
  m <- glm(as.formula(paste(y, "~ band +", rhs0)), data = dat, family = binomial)
  cf <- summary(m)$coefficients
  cat(sprintf("\n--- %s (n=%d, events=%d) ---\n", lab, nrow(dat), sum(dat[[y]])))
  for (t in grep("^band", rownames(cf))) {
    cat(sprintf("%-22s OR=%.2f (%.2f-%.2f)\n", rownames(cf)[t],
                exp(cf[t,"Estimate"]),
                exp(cf[t,"Estimate"] - 1.96*cf[t,"Std. Error"]),
                exp(cf[t,"Estimate"] + 1.96*cf[t,"Std. Error"])))
  }
  invisible(m)
}

cat("\n=== B. composite endpoint: 30-day death or readmission ===\n")
cat("full-sample rate:", sprintf("%.2f%%", 100*mean(d$comp30)), "\n")
fit_show(d, "comp30", "composite endpoint adjusted OR")

cat("\n=== C. 30-day readmission alone (death is a competing event; this estimate ignores competition and is therefore conservative) ===\n")
cat("full-sample rate:", sprintf("%.2f%%", 100*mean(d$readm30)), "\n")
fit_show(d, "readm30", "readmission adjusted OR")

# crude readmission and composite rates by band
cat("\n=== D. crude rates by band ===\n")
print(d[, .(n = .N,
            death = round(100*mean(death30),2),
            readm = round(100*mean(readm30),2),
            comp  = round(100*mean(comp30),2)), by = band][order(band)])

cat("\n=== E. discharge disposition and readmission (structural signal) ===\n")
print(d[, .(n = .N, readm_pct = round(100*mean(readm30),2)), by = is_home])

cat("\n---- done ----\n")
