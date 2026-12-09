# 48_table1.R -- build the Table 1 body (full cohort 18,467, five bands plus Total and P)
# Input: out/t1_pf.rds (18,467 rows)
# Output: out/t48_table1.csv, out/t48_table1.md
suppressPackageStartupMessages(library(data.table))
source("R/00_config.R")

d <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
lv <- c("<136", "136-137", "138-141", "142-145", ">145")
d[, band := fcase(
  is.na(na), NA_character_,
  na <  136, "<136",
  na <  138, "136-137",
  na <= 141, "138-141",
  na <= 145, "142-145",
  default = ">145")]
d[, band := factor(as.character(band), levels = lv)]
stopifnot(nrow(d) == 18467, !anyNA(d$band))

fmt_n <- function(x) formatC(x, format = "d", big.mark = ",")
fmt_pct <- function(x, n) sprintf("%.1f", 100 * x / n)
med1 <- function(x) {
  x <- x[!is.na(x)]
  sprintf("%.1f (%.1f-%.1f)", median(x), quantile(x, .25), quantile(x, .75))
}
med0 <- function(x) {
  x <- x[!is.na(x)]
  sprintf("%d (%d-%d)", as.integer(median(x)), as.integer(quantile(x, .25)), as.integer(quantile(x, .75)))
}
p_kw <- function(v) {
  s <- d[!is.na(get(v))]
  format.pval(kruskal.test(s[[v]], s$band)$p.value, digits = 3, eps = 1e-4)
}
p_chisq <- function(expr) {
  tb <- table(expr, d$band)
  format.pval(suppressWarnings(chisq.test(tb)$p.value), digits = 3, eps = 1e-4)
}

ns <- sapply(lv, function(b) sum(d$band == b))
nT <- nrow(d)

rows <- list()
add <- function(label, vals, total, p) rows[[length(rows) + 1]] <<- c(label, vals, total, p)

add("Patients, n", sapply(lv, function(b) fmt_n(sum(d$band == b))), fmt_n(nT), "")
add("Age, years", sapply(lv, function(b) med0(d[band == b, anchor_age])), med0(d$anchor_age), p_kw("anchor_age"))
add("Male, n (%)", sapply(lv, function(b) { s <- d[band == b]; sprintf("%s (%.1f)", fmt_n(sum(s$gender_m == 1)), 100 * mean(s$gender_m == 1)) }),
    sprintf("%s (%.1f)", fmt_n(sum(d$gender_m == 1)), 100 * mean(d$gender_m == 1)), p_chisq(d$gender_m == 1))
add("Charlson index", sapply(lv, function(b) med0(d[band == b, charlson])), med0(d$charlson), p_kw("charlson"))
add("SOFA score, maximum", sapply(lv, function(b) med0(d[band == b, sofa_max])), med0(d$sofa_max), p_kw("sofa_max"))

for (v in c("vent_invasive", "vent_noninvasive", "rrt_any")) {
  lab <- c(vent_invasive = "Invasive ventilation, n (%)",
           vent_noninvasive = "Non-invasive ventilation, n (%)",
           rrt_any = "Renal replacement therapy, n (%)")[[v]]
  add(lab, sapply(lv, function(b) { s <- d[band == b]; sprintf("%s (%.1f)", fmt_n(sum(s[[v]] == 1)), 100 * mean(s[[v]] == 1)) }),
      sprintf("%s (%.1f)", fmt_n(sum(d[[v]] == 1)), 100 * mean(d[[v]] == 1)), p_chisq(d[[v]] == 1))
}

cu_lab <- c(MICU = "Care unit, medical",
            MICU_SICU = "Care unit, medical-surgical",
            SICU = "Care unit, surgical",
            CVICU_CCU = "Care unit, cardiovascular or coronary",
            NEURO = "Care unit, neurological",
            OTHER = "Care unit, other")
for (k in names(cu_lab)) {
  add(paste0(cu_lab[[k]], ", n (%)"),
      sapply(lv, function(b) { s <- d[band == b]; sprintf("%s (%.1f)", fmt_n(sum(s$careunit_grp == k)), 100 * mean(s$careunit_grp == k)) }),
      sprintf("%s (%.1f)", fmt_n(sum(d$careunit_grp == k)), 100 * mean(d$careunit_grp == k)),
      if (k == "MICU") p_chisq(d$careunit_grp) else "")
}

add("Hospital days", sapply(lv, function(b) med1(d[band == b, los_hosp])), med1(d$los_hosp), p_kw("los_hosp"))
add("ICU days", sapply(lv, function(b) med1(d[band == b, los_icu])), med1(d$los_icu), p_kw("los_icu"))
add("Discharged home or with home health, n (%)",
    sapply(lv, function(b) { s <- d[band == b]; sprintf("%s (%.1f)", fmt_n(sum(s$is_home == 1)), 100 * mean(s$is_home == 1)) }),
    sprintf("%s (%.1f)", fmt_n(sum(d$is_home == 1)), 100 * mean(d$is_home == 1)), p_chisq(d$is_home == 1))
add("Discharge creatinine, mg/dL", sapply(lv, function(b) med1(d[band == b, cr])), med1(d$cr), p_kw("cr"))
add("Discharge haemoglobin, g/dL", sapply(lv, function(b) med1(d[band == b, hb])), med1(d$hb), p_kw("hb"))
add("Discharge sodium, mmol/L", sapply(lv, function(b) med0(d[band == b, na])), med0(d$na), p_kw("na"))
add("30-day post-discharge death, n (%)",
    sapply(lv, function(b) { s <- d[band == b]; sprintf("%s (%.2f)", fmt_n(sum(s$death30 == 1)), 100 * mean(s$death30 == 1)) }),
    sprintf("%s (%.2f)", fmt_n(sum(d$death30 == 1)), 100 * mean(d$death30 == 1)), p_chisq(d$death30 == 1))

m <- do.call(rbind, rows)
colnames(m) <- c("Variable", lv, "Total", "P")
fwrite(as.data.table(m), file.path(DIR_OUT, "t48_table1.csv"))

hdr <- paste("|", paste(c("Variable", lv, "Total", "P"), collapse = " | "), "|")
sep <- paste("|", paste(rep("---", 8), collapse = "|"), "|")
body <- apply(m, 1, function(r) paste("|", paste(r, collapse = " | "), "|"))
writeLines(c(hdr, sep, body), file.path(DIR_OUT, "t48_table1.md"), useBytes = FALSE)

cat("rows:", nrow(m), "\n")
cat("n check:", paste(ns, collapse = "/"), "=", sum(ns), "\n")
cat("death check:", sum(d$death30), "/", nT, sprintf(" = %.2f%%\n", 100 * mean(d$death30)))
cat("cr missing:", sum(is.na(d$cr)), " hb missing:", sum(is.na(d$hb)), "\n")
print(m[, c(1, 6, 7, 8)])
