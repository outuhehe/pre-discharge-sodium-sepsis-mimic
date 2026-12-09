# ============================================================
# 29_reband_143_145.R
# Purpose: recut the bands on the existing first-admission panel and produce
#   A1 = 142 alone vs 139-141
#   A2 = 143-145 vs 139-141
#   A3 = case and death counts for 143-145
#   B2 = 142-145 vs 138-141 (the key number for the B frame)
# Requires: t1_pf.rds (written by 01, 18,467 rows / 847 events)
# Discipline: no change to the data, the covariate set or the model family; only the band cut changes
#           reproduce the original five-band result first (142-145 = 1.43, 1.14-1.79), then discuss the new cut
# ============================================================
suppressPackageStartupMessages({ library(data.table) })
source("R/00_config.R")

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
stopifnot(nrow(pf) == N_EXPECT_FIRST, sum(pf$death30) == EV_EXPECT_FIRST)

hdr <- function(x) cat("\n", strrep("=", 66), "\n", x, "\n", strrep("=", 66), "\n", sep = "")

# ---------- 0. recompute the five bands from na and verify they match the panel band exactly ----------
pf[, band_chk := fifelse(na <  136, "<136",
                  fifelse(na <  139, "136-138",
                  fifelse(na <= 141, "139-141",
                  fifelse(na <= 145, "142-145", ">145"))))]
mism <- pf[as.character(band) != band_chk, .N]
hdr("0. recomputed five bands vs the panel band")
cat(sprintf("mismatched rows = %d (must be 0, otherwise na is not the source of band)\n", mism))
if (mism > 0) {
  print(pf[as.character(band) != band_chk, .N, by = .(band, band_chk)])
  stop("band and na disagree, stopping")
}

f_cov <- paste(COVARS, collapse = " + ")
fit_band <- function(d, bandvar, ref) {
  d <- copy(d)
  d[, b := factor(get(bandvar))]
  d[, b := relevel(b, ref = ref)]
  cc <- d[complete.cases(d[, c("death30", "b", COVARS), with = FALSE])]
  m <- glm(as.formula(paste("death30 ~ b +", f_cov)), data = cc, family = binomial)
  s <- summary(m)$coefficients
  i <- grep("^b", rownames(s))
  data.table(
    band  = sub("^b", "", rownames(s)[i]),
    n     = as.integer(table(cc$b)[sub("^b", "", rownames(s)[i])]),
    d     = as.integer(tapply(cc$death30, cc$b, sum)[sub("^b", "", rownames(s)[i])]),
    OR    = round(exp(s[i, 1]), 3),
    lo    = round(exp(s[i, 1] - 1.96 * s[i, 2]), 3),
    hi    = round(exp(s[i, 1] + 1.96 * s[i, 2]), 3),
    p     = signif(s[i, 4], 3),
    n_cc  = nrow(cc),
    ev_cc = sum(cc$death30)
  )
}

# ---------- 1. reproduce the original five bands (142-145 against 139-141) ----------
hdr("1. reproduce the original five-band main analysis (should give 142-145 = 1.43, 1.14-1.79)")
r0 <- fit_band(pf, "band_chk", "139-141")
print(r0)
chk <- r0[band == "142-145"]
cat(sprintf("\ncheck: 142-145 OR = %.3f (%.3f-%.3f)   manuscript value 1.43 (1.14-1.79)\n",
            chk$OR, chk$lo, chk$hi))
cat(sprintf("check: complete cases n = %d, events = %d   manuscript 16696 / 782\n", chk$n_cc, chk$ev_cc))
ok <- abs(chk$OR - 1.43) < 0.01 && abs(chk$lo - 1.14) < 0.011 && abs(chk$hi - 1.79) < 0.011
cat(if (ok) "result: reproduction passed, the new cut can proceed\n" else "result: reproduction failed, the new cut is not usable\n")

# ---------- 2. A frame: six bands, 142 alone, reference 139-141 ----------
hdr("2. A frame six bands (<136 / 136-138 / 139-141 / 142 / 143-145 / >145, reference 139-141)")
pf[, bandA := fifelse(na <  136, "<136",
               fifelse(na <  139, "136-138",
               fifelse(na <= 141, "139-141",
               fifelse(na == 142, "142",
               fifelse(na <= 145, "143-145", ">145")))))]
cat(sprintf("cut coverage check: NA rows = %d\n", sum(is.na(pf$bandA))))
cat("n and deaths by band:\n")
print(pf[, .(n = .N, deaths = sum(death30), pct = round(100 * sum(death30) / .N, 2)),
         by = bandA][order(match(bandA, c("<136","136-138","139-141","142","143-145",">145")))])
rA <- fit_band(pf, "bandA", "139-141")
print(rA)

hdr("2b. the three A-frame backfill marks")
a1 <- rA[band == "142"];  a2 <- rA[band == "143-145"]; a3 <- pf[bandA == "143-145", .(n = .N, d = sum(death30))]
cat(sprintf("{{A1}} 142 vs 139-141      : OR %.2f (%.2f-%.2f)  P = %s   n=%d d=%d\n",
            a1$OR, a1$lo, a1$hi, format(a1$p), a1$n, a1$d))
cat(sprintf("{{A2}} 143-145 vs 139-141  : OR %.2f (%.2f-%.2f)  P = %s   n=%d d=%d\n",
            a2$OR, a2$lo, a2$hi, format(a2$p), a2$n, a2$d))
cat(sprintf("{{A3}} 143-145 cases/deaths   : n = %d, deaths = %d (%.2f%%)\n",
            a3$n, a3$d, 100 * a3$d / a3$n))

# ---------- 3. B frame: reference moved to 138-141, exposure 142-145 ----------
hdr("3. B frame with reference 138-141 (the key B2 number)")
pf[, bandB := fifelse(na <  136, "<136",
               fifelse(na <  138, "136-137",
               fifelse(na <= 141, "138-141",
               fifelse(na <= 145, "142-145", ">145"))))]
print(pf[, .(n = .N, deaths = sum(death30)), by = bandB][order(match(bandB, c("<136","136-137","138-141","142-145",">145")))])
rB <- fit_band(pf, "bandB", "138-141")
print(rB)
b2 <- rB[band == "142-145"]
cat(sprintf("\n{{B2}} 142-145 vs 138-141  : OR %.2f (%.2f-%.2f)  P = %s\n", b2$OR, b2$lo, b2$hi, format(b2$p)))
cat(sprintf("       does the CI cross 1: %s\n", if (b2$lo < 1 && b2$hi > 1) "yes (B frame at risk)" else "no (B frame holds)"))

# under the 138-141 reference, how 142 alone and 143-145 behave
hdr("3b. under the 138-141 reference, split again: 142 alone / 143-145")
pf[, bandC := fifelse(na <  136, "<136",
               fifelse(na <  138, "136-137",
               fifelse(na <= 141, "138-141",
               fifelse(na == 142, "142",
               fifelse(na <= 145, "143-145", ">145")))))]
rC <- fit_band(pf, "bandC", "138-141")
print(rC)

# ---------- 4. the two frames side by side ----------
hdr("4. summary")
cat(sprintf("original five bands 142-145  vs 139-141 : %.2f (%.2f-%.2f)\n", chk$OR, chk$lo, chk$hi))
cat(sprintf("A frame  143-145  vs 139-141 : %.2f (%.2f-%.2f)\n", a2$OR, a2$lo, a2$hi))
cat(sprintf("A frame  142      vs 139-141 : %.2f (%.2f-%.2f)\n", a1$OR, a1$lo, a1$hi))
cat(sprintf("B frame  142-145  vs 138-141 : %.2f (%.2f-%.2f)\n", b2$OR, b2$lo, b2$hi))
cat("\n== 29 done ==\n")