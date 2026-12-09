# 60_refit_primary.R -- primary model with reference 138-141 and discharge disposition (is_home) removed
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
suppressPackageStartupMessages({library(data.table)})
source("R/00_config.R")
pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
cv_nodisp <- setdiff(COVARS, "is_home")

cc <- pf[complete.cases(pf[, c("death30", "band", COVARS), with = FALSE])]
cc[, bandR := fcase(na >= 138 & na <= 141, "138-141",
                    na >= 136 & na <= 137, "136-137",
                    na < 136, "<136",
                    na > 145, ">145",
                    default = "142-145")]
cc[, bandR := factor(bandR, levels = c("138-141", "136-137", "<136", "142-145", ">145"))]

grab <- function(m, pref, tag) {
  b <- summary(m)$coefficients
  i <- grep(pref, rownames(b))
  data.table(model = tag, level = sub(pref, "", rownames(b)[i]),
             OR = round(exp(b[i, 1]), 2),
             lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 2),
             hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 2),
             p = signif(b[i, 4], 3))
}

f1 <- as.formula(paste("death30 ~ bandR +", paste(cv_nodisp, collapse = " + ")))
r1 <- grab(glm(f1, data = cc, family = binomial), "^bandR", "A: ref 138-141, no disposition")
f2 <- as.formula(paste("death30 ~ bandR +", paste(COVARS, collapse = " + ")))
r2 <- grab(glm(f2, data = cc, family = binomial), "^bandR", "B: ref 138-141, with disposition")

cc[, band139 := fcase(
  na <  136, "<136",
  na <  139, "136-138",
  na <= 141, "139-141",
  na <= 145, "142-145",
  default = ">145")]
cc[, band139 := factor(band139, levels = c("139-141", "<136", "136-138", "142-145", ">145"))]
f3 <- as.formula(paste("death30 ~ band139 +", paste(cv_nodisp, collapse = " + ")))
r3 <- grab(glm(f3, data = cc, family = binomial), "^band139", "C: ref 139-141, no disposition")

cc[, bandS := fcase(bandR == "142-145" & na <= 143, "142-143",
                    bandR == "142-145", "144-145",
                    bandR == "138-141", "138-141",
                    default = as.character(bandR))]
cc[, bandS := factor(bandS, levels = c("138-141", "<136", "136-137", "142-143", "144-145", ">145"))]
f4 <- as.formula(paste("death30 ~ bandS +", paste(cv_nodisp, collapse = " + ")))
r4 <- grab(glm(f4, data = cc, family = binomial), "^bandS", "D: split, ref 138-141, no disposition")

cc[, bandS2 := fcase(bandR == "142-145" & na <= 143, "142-143",
                     bandR == "142-145", "144-145",
                     default = as.character(bandR))]
cc[, bandS2 := factor(bandS2, levels = c("139-141", "<136", "136-138", "142-143", "144-145", ">145"))]
f5 <- as.formula(paste("death30 ~ bandS2 +", paste(cv_nodisp, collapse = " + ")))
r5 <- grab(glm(f5, data = cc, family = binomial), "^bandS2", "E: split, ref 139-141, no disposition")

res <- rbind(r1, r2, r3, r4, r5)
print(res)
fwrite(res, file.path(DIR_OUT, "refit_primary.csv"))

cat("\nn complete case:", nrow(cc), " deaths:", sum(cc$death30), "\n")
print(cc[, .(n = .N, d = sum(death30), pct = round(100 * sum(death30) / .N, 2)), by = bandR][order(bandR)])
