# ============================================================
# 86_eicu_ref138.R -- eICU-CRD direction check with the main reference moved to 138-141
#   After the B46 switch, the Table 4 main panel has to be rebuildable inside this package; 25_eicu_consistency.R still
#   bands on 139-141 (the old value of BAND_REF), so this script recuts the five bands from the na_last value instead:
#   <136 / 136-137 / 138-141 / 142-145 / >145.
#   the role is unchanged: a direction check, not external validation; the covariates remain the four eICU can rebuild.
# ============================================================
suppressPackageStartupMessages({ library(data.table); library(sandwich) })
source("R/00_config.R")

d <- fread(file.path(DIR_OUT, "e1_eicu_cohort.csv"), encoding = "UTF-8",
           na.strings = c("", "NA", "NULL"))
d[, male := as.integer(gender == "M")]

# recut by value: the band column is not used (it is fixed at 139-141)
d[, bandND := fcase(
  is.na(na_last), NA_character_,
  na_last <  136, "<136",
  na_last <  138, "136-137",
  na_last <  142, "138-141",
  na_last <= 145, "142-145",
  default = ">145")]
d[, bandND := factor(bandND, levels = c("<136","136-137","138-141","142-145",">145"))]
d[, bandND := relevel(bandND, ref = "138-141")]
# keep a copy of the old three-band panel on 139-141 for continuity checks
d[, bandO := fcase(
  is.na(na_last), NA_character_,
  na_last <  136, "<136",
  na_last <  139, "136-138",
  na_last <  142, "139-141",
  na_last <= 145, "142-145",
  default = ">145")]
d[, bandO := factor(bandO, levels = c("<136","136-138","139-141","142-145",">145"))]
d[, bandO := relevel(bandO, ref = "139-141")]

COV_E <- c("age_n", "male", "apache_aps", "icu_los_d")

fit <- function(expo) {
  cc <- d[complete.cases(d[, c(expo, COV_E, "death28", "hospitalid"), with = FALSE])]
  m  <- glm(as.formula(paste("death28 ~", expo, "+", paste(COV_E, collapse = " + ")),
                      env = environment()), data = cc, family = binomial)
  b  <- summary(m)$coefficients
  idx <- grep(paste0("^", expo), rownames(b))
  v  <- vcovCL(m, cluster = ~ hospitalid, type = "HC1")
  se <- sqrt(diag(v))[rownames(b)[idx]]
  data.table(term = sub(paste0("^", expo), "", rownames(b)[idx]),
             OR = exp(b[idx, 1]), lo = exp(b[idx, 1] - 1.96 * se),
             hi = exp(b[idx, 1] + 1.96 * se), p_cl = 2 * pnorm(-abs(b[idx, 1] / se)),
             n = nrow(cc), ev = sum(cc$death28))
}

sink(file.path(DIR_OUT, "r75_eicu_ref138.txt"))
hdr <- function(x) cat("\n", strrep("=", 72), "\n", x, "\n", strrep("=", 72), "\n", sep = "")

hdr("0 cohort facts")
cat(sprintf("n = %d, events = %d (%.2f%%), centres = %d\n",
            nrow(d), sum(d$death28), 100 * mean(d$death28), uniqueN(d$hospitalid)))
cat(sprintf("na_last missing = %d; APACHE APS missing = %d (%.1f%%)\n",
            sum(is.na(d$na_last)), sum(is.na(d$apache_aps)), 100 * mean(is.na(d$apache_aps))))

hdr("1 five bands (reference 138-141): n / events / crude rate")
print(d[, .(n = .N, d = sum(death28), pct = round(100 * mean(death28), 2)), by = bandND][order(bandND)])

hdr("2 adjusted OR (age, male, APACHE APS, ICU LOS; centre-clustered robust), reference 138-141")
a <- fit("bandND"); print(a[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 4) else z)])
cat(sprintf("\ntotal n = %d, events = %d; not in the model (missing APACHE APS) = %d cases / %d events\n",
            a$n[1], a$ev[1], nrow(d) - a$n[1], sum(d$death28) - a$ev[1]))

hdr("3 old panel (reference 139-141) for continuity checks")
b <- fit("bandO"); print(b[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 4) else z)])

hdr("4 side by side with the MIMIC B46 main chain")
cat("MIMIC B46:142-145 1.45 (1.17-1.79);>145 3.30 (2.47-4.40);<136 1.78 (1.46-2.17)\n")
cat(sprintf("eICU 138-141:136-137 %.2f (%.2f-%.2f); 142-145 %.2f (%.2f-%.2f); >145 %.2f (%.2f-%.2f); <136 %.2f (%.2f-%.2f)\n",
            a[term == "136-137", OR], a[term == "136-137", lo], a[term == "136-137", hi],
            a[term == "142-145", OR], a[term == "142-145", lo], a[term == "142-145", hi],
            a[term == ">145", OR], a[term == ">145", lo], a[term == ">145", hi],
            a[term == "<136", OR], a[term == "<136", lo], a[term == "<136", hi]))
cat("Reading: a point estimate above the reference on both sides is direction agreement; magnitudes are not compared. The 24 h exposure window and the 28-day in-hospital outcome differ from MIMIC.\n")
sink()
cat("\n[done] out/r75_eicu_ref138.txt\n")
