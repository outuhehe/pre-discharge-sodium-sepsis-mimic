suppressPackageStartupMessages(library(data.table))
source("R/00_config.R")
pf <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
pf[, b5 := fcase(na < 136, "<136", na <= 137, "136-137", na <= 141, "138-141",
                 na <= 145, "142-145", default = ">145")]
pf[, b5 := relevel(factor(b5, levels = c("138-141","136-137","142-145","<136",">145")), ref = "138-141")]
h <- pf[is_home == 1 | is_home == TRUE]
cat("home n:", nrow(h), " deaths:", sum(h$death30), "\n")
print(h[, .(n = .N, d = sum(death30)), by = b5][order(b5)])
m <- glm(death30 ~ b5, data = h, family = binomial)
b <- coef(m); v <- vcov(m); k <- grep("142-145", names(b))
cat(sprintf("unadjusted OR 142-145: %.2f (%.2f-%.2f) p=%.3g, params=%d, EPV=%.1f\n",
            exp(b[k]), exp(b[k]-1.96*sqrt(v[k,k])), exp(b[k]+1.96*sqrt(v[k,k])),
            summary(m)$coef[k,4], length(b), sum(h$death30)/length(b)))
