# 93_eicu_cluster_boot.R -- hospital-cluster bootstrap for the eICU-CRD increment
# Usage: Rscript R/93_eicu_cluster_boot.R [out/e1_eicu_cohort.csv] [out]
suppressPackageStartupMessages({ library(data.table); library(pROC); library(rms) })
args <- commandArgs(trailingOnly = TRUE)
cohort_path <- if (length(args) >= 1) args[1] else file.path("out", "e1_eicu_cohort.csv")
out_dir <- if (length(args) >= 2) args[2] else "out"
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)

d <- fread(cohort_path, na.strings = c("", "NA", "NULL"))
d[, male := as.integer(gender %in% c("M", "Male"))]
d[, band := fcase(na_last < 136, "<136", na_last < 138, "136-137",
                  na_last < 142, "138-141", na_last <= 145, "142-145", default = ">145")]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
cv <- c("age_n", "male", "apache_aps", "icu_los_d")
cc <- d[complete.cases(d[, c("death28", "na_last", "band", cv, "hospitalid"), with = FALSE])]
cat(sprintf("n %d deaths %d hospitals %d\n", nrow(cc), sum(cc$death28), uniqueN(cc$hospitalid)))

m0 <- glm(death28 ~ age_n + male + apache_aps + icu_los_d, data = cc, family = binomial)
m1 <- glm(death28 ~ age_n + male + apache_aps + icu_los_d + band, data = cc, family = binomial)
m2 <- glm(death28 ~ age_n + male + apache_aps + icu_los_d + rcs(na_last, 4), data = cc, family = binomial)
y <- cc$death28
Cstat <- function(p) as.numeric(auc(roc(y, p, quiet = TRUE, direction = "<")))
p0 <- fitted(m0); p1 <- fitted(m1); p2 <- fitted(m2)
cat(sprintf("apparent C base %.4f band %.4f spline %.4f dC %.4f %.4f\n",
            Cstat(p0), Cstat(p1), Cstat(p2), Cstat(p1) - Cstat(p0), Cstat(p2) - Cstat(p0)))

set.seed(20261222)
hosp <- sort(unique(cc$hospitalid))
B <- 500L
res <- matrix(NA_real_, B, 2L)
colnames(res) <- c("delta_c_band", "delta_c_spline")
for (b in seq_len(B)) {
  hs <- sample(hosp, length(hosp), replace = TRUE)
  ii <- unlist(lapply(seq_along(hs), function(k) which(cc$hospitalid == hs[k])))
  db <- cc[ii]
  if (length(unique(db$band)) < 5L) next
  b0 <- try(glm(death28 ~ age_n + male + apache_aps + icu_los_d, data = db, family = binomial), silent = TRUE)
  b1 <- try(glm(death28 ~ age_n + male + apache_aps + icu_los_d + band, data = db, family = binomial), silent = TRUE)
  b2 <- try(glm(death28 ~ age_n + male + apache_aps + icu_los_d + rcs(na_last, 4), data = db, family = binomial), silent = TRUE)
  if (inherits(b0, "try-error") || inherits(b1, "try-error") || inherits(b2, "try-error")) next
  yb <- db$death28
  aucb <- function(p) as.numeric(auc(roc(yb, p, quiet = TRUE, direction = "<")))
  res[b, ] <- c(aucb(fitted(b1)) - aucb(fitted(b0)), aucb(fitted(b2)) - aucb(fitted(b0)))
}
dt <- data.table(replicate = seq_len(B), delta_c_band = res[, 1], delta_c_spline = res[, 2])
fwrite(dt, file.path(out_dir, "eicu_cluster_boot.csv"))
sm <- rbindlist(lapply(c("delta_c_band", "delta_c_spline"), function(v) {
  x <- dt[[v]][!is.na(dt[[v]])]
  q <- unname(quantile(x, c(0.025, 0.975)))
  data.table(metric = v, n_boot = B, n_valid = length(x), median = median(x),
             ci_low = q[1], ci_high = q[2])
}))
fwrite(sm, file.path(out_dir, "eicu_cluster_boot_summary.csv"))
print(sm)