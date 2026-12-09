suppressPackageStartupMessages(library(data.table))
source("R/00_config.R")
pf <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
pf[, b5 := fcase(na < 136, "<136", na <= 137, "136-137", na <= 141, "138-141",
                 na <= 145, "142-145", default = ">145")]
pf[, b5 := factor(b5, levels = c("<136","136-137","138-141","142-145",">145"))]
pf[, miss := is.na(cr) | is.na(hb)]
cat("=== missingness by band (all 18,467) ===\n")
print(pf[, .(n = .N, cr_na = sum(is.na(cr)), hb_na = sum(is.na(hb)), either = sum(miss)), by = b5][order(b5)])
cat("=== complete cases by band ===\n")
print(pf[miss == FALSE, .(n = .N, d = sum(death30)), by = b5][order(b5)])
cat("=== excluded (missing cr/hb) totals ===\n")
print(pf[, .(n = .N, excluded = sum(miss), deaths = sum(death30), deaths_excl = sum(death30[miss]))])
