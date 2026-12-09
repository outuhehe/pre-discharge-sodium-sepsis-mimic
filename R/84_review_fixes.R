suppressPackageStartupMessages(library(data.table))
source("R/00_config.R")
pf <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
yr <- as.data.table(fread(file.path(DIR_OUT, "r44_hadm_year.csv")))[, .(hadm_id, anchor_year_group)]
pf <- merge(pf, yr, by = "hadm_id", all.x = TRUE)
pf[, b5 := fcase(na < 136, "<136", na <= 137, "136-137", na <= 141, "138-141",
                 na <= 145, "142-145", default = ">145")]
pf[, b5 := factor(b5, levels = c("<136","136-137","138-141","142-145",">145"))]

kw <- function(v) { x <- pf[[v]]; if (is.logical(x)) x <- as.integer(x); kruskal.test(x ~ pf$b5)$p.value }
ch <- function(v) { x <- pf[[v]]; if (is.logical(x)) x <- as.integer(x); suppressWarnings(chisq.test(table(x, pf$b5))$p.value) }

vars_num <- c("anchor_age","charlson","sofa_max","los_hosp","los_icu","cr","hb","na")
vars_cat <- c("gender_m","vent_invasive","vent_noninvasive","rrt_any","is_home","death30")
cat("=== Table 1 P (Kruskal-Wallis) ===\n")
for (v in vars_num) cat(sprintf("%-16s %.4g\n", v, kw(v)))
cat("=== Table 1 P (chi-square) ===\n")
for (v in vars_cat) cat(sprintf("%-16s %.4g\n", v, ch(v)))
cat(sprintf("careunit_grp      %.4g\n", ch("careunit_grp")))

cat("=== S7 mean discharge sodium, full sample ===\n")
print(pf[!is.na(na), .(n_all = .N, mean_na = round(mean(na), 2),
                       share142 = round(100 * mean(b5 == "142-145"), 1),
                       shareGE142 = round(100 * mean(na >= 142), 1)), by = anchor_year_group][order(anchor_year_group)])
