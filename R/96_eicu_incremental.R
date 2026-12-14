# 96_eicu_incremental.R -- does sodium add discrimination in eICU-CRD?
suppressPackageStartupMessages({ library(data.table); library(pROC); library(rms) })
set.seed(20261210)
base_dir <- "out"
out_dir  <- "out"
sink(file.path(out_dir, "96_eicu_incremental.txt"), split = TRUE)
hdr <- function(x) cat("\n", strrep("=", 68), "\n", x, "\n", strrep("=", 68), "\n", sep = "")

d <- fread(file.path(base_dir, "e1_eicu_cohort.csv"), na.strings = c("", "NA", "NULL"))
d[, male := as.integer(gender %in% c("M", "Male"))]
d[, band := fcase(na_last < 136, "<136", na_last < 138, "136-137",
                  na_last < 142, "138-141", na_last <= 145, "142-145", default = ">145")]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
cv <- c("age_n", "male", "apache_aps", "icu_los_d")
cc <- d[complete.cases(d[, c("death28", "na_last", "band", cv, "hospitalid"), with = FALSE])]
hdr("eICU analysis set")
cat(sprintf("rows %d of %d, deaths %d (%.2f%%), hospitals %d\n", nrow(cc), nrow(d),
            sum(cc$death28), 100 * mean(cc$death28), uniqueN(cc$hospitalid)))
print(cc[, .(n = .N, deaths = sum(death28), mort = round(100 * mean(death28), 2)), by = band][order(band)])

dd <- datadist(cc); options(datadist = "dd")
m0 <- glm(death28 ~ age_n + male + apache_aps + icu_los_d, data = cc, family = binomial)
m1 <- glm(death28 ~ age_n + male + apache_aps + icu_los_d + band, data = cc, family = binomial)
m2 <- glm(death28 ~ age_n + male + apache_aps + icu_los_d + rcs(na_last, 4), data = cc, family = binomial)
p0 <- fitted(m0); p1 <- fitted(m1); p2 <- fitted(m2)
y  <- cc$death28

Cstat <- function(p) as.numeric(auc(roc(y, p, quiet = TRUE, direction = "<")))
c0 <- Cstat(p0); c1 <- Cstat(p1); c2 <- Cstat(p2)
dl <- function(a, b) { tt <- roc.test(roc(y, a, quiet = TRUE, direction = "<"),
                                     roc(y, b, quiet = TRUE, direction = "<"), method = "delong")
  ci <- sort(unname(tt$conf.int)); c(est = NA, lo = ci[1], hi = ci[2], p = tt$p.value) }
d1 <- dl(p1, p0); d2 <- dl(p2, p0)
brier <- function(p) mean((p - y)^2)
idi <- function(pn, po, yy) (mean(pn[yy == 1]) - mean(po[yy == 1])) - (mean(pn[yy == 0]) - mean(po[yy == 0]))
nri_c <- function(pn, po, yy) 2 * (mean(pn[yy == 1] > po[yy == 1]) - mean(pn[yy == 0] > po[yy == 0]))
nri_cat <- function(pn, po, cut, yy) {
  a <- cut(pn, c(0, cut, 1), labels = FALSE, include.lowest = TRUE)
  b <- cut(po, c(0, cut, 1), labels = FALSE, include.lowest = TRUE)
  (mean(a[yy == 1] > b[yy == 1]) - mean(a[yy == 1] < b[yy == 1])) +
  (mean(a[yy == 0] < b[yy == 0]) - mean(a[yy == 0] > b[yy == 0])) }
hdr("discrimination in eICU-CRD")
cat(sprintf("covariates only      C = %.4f  Brier %.5f\n", c0, brier(p0)))
cat(sprintf("plus sodium band     C = %.4f  dC %+.4f (%.4f to %.4f) P %.4g  Brier %.5f\n", c1, c1-c0, d1["lo"], d1["hi"], d1["p"], brier(p1)))
cat(sprintf("plus sodium spline   C = %.4f  dC %+.4f (%.4f to %.4f) P %.4g  Brier %.5f\n", c2, c2-c0, d2["lo"], d2["hi"], d2["p"], brier(p2)))
cat(sprintf("\nIDI band %.4f  spline %.4f\n", idi(p1, p0, y), idi(p2, p0, y)))
cat(sprintf("continuous NRI band %.4f  spline %.4f\n", nri_c(p1, p0, y), nri_c(p2, p0, y)))
cat(sprintf("NRI 10%% band %.4f  spline %.4f\n", nri_cat(p1, p0, 0.10, y), nri_cat(p2, p0, 0.10, y)))
cat(sprintf("NRI 5%%  band %.4f  spline %.4f\n", nri_cat(p1, p0, 0.05, y), nri_cat(p2, p0, 0.05, y)))

hdr("sodium terms in the eICU models")
b <- summary(m1)$coefficients
for (tm in rownames(b)[grep("^band", rownames(b))])
  cat(sprintf("  %-12s OR %.2f (%.2f to %.2f)\n", sub("^band", "", tm), exp(b[tm,1]),
              exp(b[tm,1]-1.96*b[tm,2]), exp(b[tm,1]+1.96*b[tm,2])))

hdr("decision curve, thresholds 2 to 30 percent")
nb <- function(p, pt) { pos <- p >= pt; if (!any(pos)) return(0)
  mean(pos & y == 1) - mean(pos & y == 0) * pt / (1 - pt) }
th <- seq(0.02, 0.30, by = 0.01)
dca <- data.table(threshold = th, nb0 = sapply(th, function(t) nb(p0, t)),
                  nb1 = sapply(th, function(t) nb(p1, t)), nb2 = sapply(th, function(t) nb(p2, t)))
dca[, `:=`(gain1 = nb1 - nb0, gain2 = nb2 - nb0)]
print(dca[threshold %in% c(0.05, 0.10, 0.15, 0.20, 0.25)])
cat(sprintf("\nmax gain band %+.5f at %.0f%%; spline %+.5f at %.0f%%\n",
            dca[, max(gain1)], 100 * dca[which.max(gain1), threshold],
            dca[, max(gain2)], 100 * dca[which.max(gain2), threshold]))
fwrite(dca, file.path(out_dir, "eicu_dca.csv"))
fwrite(cc, file.path(out_dir, "eicu_incr_cohort.csv"))
sink()


