# 99_imitate.R : imitation items 25-29 of the Thongprayoon 2020/2021 playbook
# 25 stratified analysis by admission sodium + interaction P
# 26 head-to-head contrast >145 vs <136
# 27 mean admission / discharge sodium with SD
# 28 acquisition origin of hypernatraemia (Thong 2021 definitions)
# 29 correction by hospital day 3 among community-acquired hypernatraemia
# Covariates: the locked 11 (charlson already inside); no main-model change
suppressPackageStartupMessages({ library(data.table) })
proj <- Sys.getenv("MIMIC_PROJ", unset = "")
if (!nzchar(proj)) stop("set MIMIC_PROJ to the project root first")
base_dir <- file.path(proj, "out")
inc_dir  <- proj
out_dir  <- file.path(inc_dir, "out")
sink(file.path(out_dir, "99_imitate.txt"), split = TRUE)
hdr <- function(x) cat("\n", strrep("=", 70), "\n", x, "\n", strrep("=", 70), "\n", sep = "")

pf <- readRDS(file.path(base_dir, "t1_pf.rds"))
setDT(pf)
adm <- fread(file.path(out_dir, "99_adm_na.csv"))
hsp <- fread(file.path(out_dir, "99_na_hosp.csv"))
d3  <- fread(file.path(out_dir, "99_na_d3.csv"))
pf <- merge(pf, adm, by = "hadm_id", all.x = TRUE)
pf <- merge(pf, hsp[, .(hadm_id, nadir_na, peak_na, n_na)], by = "hadm_id", all.x = TRUE)
pf <- merge(pf, d3, by = "hadm_id", all.x = TRUE)
cov11 <- c("anchor_age", "gender_m", "charlson", "sofa_max", "vent_invasive",
           "vent_noninvasive", "rrt_any", "careunit_grp", "los_hosp", "cr", "hb")
pf[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
pf[, careunit_grp := factor(careunit_grp)]
cc <- function(dt) dt[complete.cases(dt[, c("death30", "band", cov11), with = FALSE])]
or_ci <- function(fit, term) {
  b <- coef(fit)[term]; v <- vcov(fit)[term, term]
  sprintf("%.2f (%.2f to %.2f)", exp(b), exp(b - 1.96 * sqrt(v)), exp(b + 1.96 * sqrt(v)))
}
p_val <- function(fit, term) {
  b <- coef(fit)[term]; v <- vcov(fit)[term, term]
  2 * pnorm(-abs(b / sqrt(v)))
}

hdr("27 means with SD")
m1 <- pf[!is.na(na)]; m2 <- pf[!is.na(na_adm)]
cat(sprintf("discharge sodium: n %d, mean %.2f, SD %.2f\n", nrow(m1), mean(m1$na), sd(m1$na)))
cat(sprintf("admission sodium: n %d, mean %.2f, SD %.2f\n", nrow(m2), mean(m2$na_adm), sd(m2$na_adm)))
fwrite(data.table(variable = c("discharge_na", "admission_na"),
                  n = c(nrow(m1), nrow(m2)),
                  mean = round(c(mean(m1$na), mean(m2$na_adm)), 2),
                  sd = round(c(sd(m1$na), sd(m2$na_adm)), 2)),
       file.path(out_dir, "99_means.csv"))

hdr("26 head-to-head >145 vs <136 (complete-case panel)")
d <- cc(pf)
cat(sprintf("panel rows %d deaths %d\n", nrow(d), sum(d$death30)))
fb <- glm(as.formula(paste("death30 ~ band +", paste(cov11, collapse = " + "))),
          data = d, family = binomial)
b1 <- coef(fb)["band>145"]; b2 <- coef(fb)["band<136"]
V <- vcov(fb); se <- sqrt(V["band>145", "band>145"] + V["band<136", "band<136"] -
                          2 * V["band>145", "band<136"])
diff <- b1 - b2
cat(sprintf("head-to-head OR %.2f (%.2f to %.2f), P = %.4g\n",
            exp(diff), exp(diff - 1.96 * se), exp(diff + 1.96 * se), 2 * pnorm(-abs(diff / se))))
fwrite(data.table(contrast = ">145 vs <136", or = round(exp(diff), 2),
                  lo = round(exp(diff - 1.96 * se), 2), hi = round(exp(diff + 1.96 * se), 2),
                  p = signif(2 * pnorm(-abs(diff / se)), 4)), file.path(out_dir, "99_head.csv"))

hdr("25 stratified by admission sodium (<=137, 138-142, >=143)")
pf[, adm_str := cut(na_adm, breaks = c(-Inf, 137, 142, Inf),
                    labels = c("<=137", "138-142", ">=143"))]
strata_rows <- list()
for (s in levels(pf$adm_str)) {
  ds <- cc(pf[adm_str == s])
  if (nrow(ds) == 0) next
  fit <- glm(as.formula(paste("death30 ~ band +", paste(cov11, collapse = " + "))),
             data = ds, family = binomial)
  cat(sprintf("\nstratum %s: n %d deaths %d\n", s, nrow(ds), sum(ds$death30)))
  for (b in levels(ds$band)[-1]) {
    term <- paste0("band", b)
    if (term %in% names(coef(fit))) {
      cat(sprintf("  %-8s %s  P=%.4g\n", b, or_ci(fit, term), p_val(fit, term)))
      strata_rows[[length(strata_rows) + 1]] <- data.table(
        stratum = s, band = b, n = sum(ds$band == b), deaths = sum(ds$death30[ds$band == b]),
        or = round(exp(coef(fit)[term]), 2),
        lo = round(exp(coef(fit)[term] - 1.96 * sqrt(vcov(fit)[term, term])), 2),
        hi = round(exp(coef(fit)[term] + 1.96 * sqrt(vcov(fit)[term, term])), 2),
        p = signif(p_val(fit, term), 4))
    } else cat(sprintf("  %-8s not estimable\n", b))
  }
}
di <- cc(pf[!is.na(adm_str)])
f_red <- glm(as.formula(paste("death30 ~ band + adm_str +", paste(cov11, collapse = " + "))),
             data = di, family = binomial)
f_int <- glm(as.formula(paste("death30 ~ band * adm_str +", paste(cov11, collapse = " + "))),
             data = di, family = binomial)
lr <- anova(f_red, f_int, test = "LRT")
p_int <- lr$`Pr(>Chi)`[2]
cat(sprintf("\ninteraction LRT: deviance %.2f, df %d, P = %.4g (n %d)\n",
            lr$Deviance[2], lr$Df[2], p_int, nrow(di)))
st <- rbindlist(strata_rows)
st[, interaction_p := signif(p_int, 4)]
fwrite(st, file.path(out_dir, "99_strata.csv"))

hdr("28 acquisition origin (Thong 2021 definitions, admission >=138 only)")
pa <- pf[!is.na(na_adm) & na_adm >= 138]
pa[, acq := fcase(
  na_adm >= 143, "community",
  na_adm <= 142 & peak_na >= 143, "hospital",
  na_adm <= 142 & peak_na <= 142 & nadir_na >= 138, "normal",
  default = NA_character_)]
cat(sprintf("admission >=138: n %d; unclassified (dip below 138 without hyper) %d\n",
            nrow(pa), sum(is.na(pa$acq))))
pa <- pa[!is.na(acq)]
pa[, acq := factor(acq, levels = c("normal", "community", "hospital"))]
print(pa[, .(n = .N, deaths = sum(death30)), by = acq])
da <- cc(pa)
fa <- glm(as.formula(paste("death30 ~ acq +", paste(cov11, collapse = " + "))),
          data = da, family = binomial)
cat(sprintf("complete-case n %d deaths %d\n", nrow(da), sum(da$death30)))
acq_rows <- list()
for (g in c("community", "hospital")) {
  term <- paste0("acq", g)
  cat(sprintf("  %-9s vs normal: %s  P=%.4g\n", g, or_ci(fa, term), p_val(fa, term)))
  acq_rows[[length(acq_rows) + 1]] <- data.table(
    group = g, n = sum(pa$acq == g), deaths = sum(pa$death30[pa$acq == g]),
    or = round(exp(coef(fa)[term]), 2),
    lo = round(exp(coef(fa)[term] - 1.96 * sqrt(vcov(fa)[term, term])), 2),
    hi = round(exp(coef(fa)[term] + 1.96 * sqrt(vcov(fa)[term, term])), 2),
    p = signif(p_val(fa, term), 4))
}
bh <- coef(fa)["acqhospital"]; bc <- coef(fa)["acqcommunity"]
Vh <- vcov(fa); seh <- sqrt(Vh["acqhospital", "acqhospital"] + Vh["acqcommunity", "acqcommunity"] -
                            2 * Vh["acqhospital", "acqcommunity"])
dh <- bh - bc
cat(sprintf("  hospital vs community: %.2f (%.2f to %.2f), P=%.4g\n",
            exp(dh), exp(dh - 1.96 * seh), exp(dh + 1.96 * seh), 2 * pnorm(-abs(dh / seh))))
acq_rows[[length(acq_rows) + 1]] <- data.table(
  group = "hospital vs community", n = NA_integer_, deaths = NA_integer_,
  or = round(exp(dh), 2), lo = round(exp(dh - 1.96 * seh), 2), hi = round(exp(dh + 1.96 * seh), 2),
  p = signif(2 * pnorm(-abs(dh / seh)), 4))
fwrite(rbindlist(acq_rows), file.path(out_dir, "99_acq.csv"))

hdr("29 correction by hospital day 3 among community-acquired")
pc <- pa[acq == "community"]
pc[, d3cat := cut(na_d3, breaks = c(-Inf, 137, 142, Inf),
                  labels = c("over", "optimal", "persistent"))]
cat(sprintf("community n %d; without day-3 sodium %d\n", nrow(pc), sum(is.na(pc$d3cat))))
pc <- pc[!is.na(d3cat)]
pc[, d3cat := factor(d3cat, levels = c("optimal", "persistent", "over"))]
print(pc[, .(n = .N, deaths = sum(death30)), by = d3cat])
dc <- cc(pc)
fc <- glm(as.formula(paste("death30 ~ d3cat +", paste(cov11, collapse = " + "))),
          data = dc, family = binomial)
cat(sprintf("complete-case n %d deaths %d\n", nrow(dc), sum(dc$death30)))
d3_rows <- list()
for (g in c("persistent", "over")) {
  term <- paste0("d3cat", g)
  if (term %in% names(coef(fc))) {
    cat(sprintf("  %-10s vs optimal: %s  P=%.4g\n", g, or_ci(fc, term), p_val(fc, term)))
    d3_rows[[length(d3_rows) + 1]] <- data.table(
      group = g, n = sum(pc$d3cat == g), deaths = sum(pc$death30[pc$d3cat == g]),
      or = round(exp(coef(fc)[term]), 2),
      lo = round(exp(coef(fc)[term] - 1.96 * sqrt(vcov(fc)[term, term])), 2),
      hi = round(exp(coef(fc)[term] + 1.96 * sqrt(vcov(fc)[term, term])), 2),
      p = signif(p_val(fc, term), 4))
  } else cat(sprintf("  %-10s not estimable\n", g))
}
fwrite(rbindlist(d3_rows), file.path(out_dir, "99_d3.csv"))

hdr("ledger")
cat("inputs: t1_pf.rds 18467; 99_adm_na.csv 17930; 99_na_hosp.csv 18467; 99_na_d3.csv 18433\n")
cat("files: out/99_means.csv, 99_head.csv, 99_strata.csv, 99_acq.csv, 99_d3.csv\n")
cat("covariates: locked 11 (charlson included); main model unchanged\n")
sink()