suppressPackageStartupMessages({library(data.table)})
source("R/00_config.R")
pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
pf[, bandN := fcase(na < 136, "<136",
                    na >= 136 & na <= 137, "136-137",
                    na >= 138 & na <= 141, "138-141",
                    na >= 142 & na <= 145, "142-145",
                    na > 145, ">145")]
pf[, bandN := factor(bandN, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]

# ---- 1. full-cohort Table 2 rows: n / deaths / crude OR / RD ----
full <- pf[!is.na(bandN), .(n = .N, d = sum(death30, na.rm = TRUE)), by = bandN]
ref <- full[bandN == "138-141"]
full[, `:=`(pct = round(100 * d / n, 2),
            crude = round((d / (n - d)) / (ref$d / (ref$n - ref$d)), 2),
            rd = round(100 * (d / n - ref$d / ref$n), 2))]
print(full)

# Newcombe RD interval from the designated absolute-risk script (R/44)
rd <- fread(file.path(DIR_OUT, "t1_absrisk.csv"))
row <- rd[band == "142-145"]
stopifnot(nrow(row) == 1L)
cat(sprintf("RD 142-145: %.2f (%.2f to %.2f) pp; per 1000 %.1f (%.1f to %.1f)\n",
            row$rd_pp, row$rd_lo, row$rd_hi, row$per1000, row$per1000_lo, row$per1000_hi))

# ---- 2. adjusted OR (primary model, reference 138-141, no disposition) ----
cv <- setdiff(COVARS, "is_home")
cc <- pf[complete.cases(pf[, c("death30", "bandN", COVARS), with = FALSE])]
f1 <- as.formula(paste("death30 ~ bandN +", paste(cv, collapse = " + ")))
m <- glm(f1, data = cc, family = binomial)
b <- summary(m)$coefficients; i <- grep("^bandN", rownames(b))
tab <- data.table(band = sub("^bandN", "", rownames(b)[i]),
                  adj = round(exp(b[i, 1]), 2),
                  lo = round(exp(b[i, 1] - 1.96 * b[i, 2]), 2),
                  hi = round(exp(b[i, 1] + 1.96 * b[i, 2]), 2),
                  p = signif(b[i, 4], 3))
print(tab)
fwrite(tab, file.path(DIR_OUT, "table2_ref138.csv"))

# ---- 3. split ratio: 142-143 taken as the reference ----
cc[, bandS := fcase(bandN == "142-145" & na <= 143, "142-143",
                    bandN == "142-145", "144-145",
                    default = as.character(bandN))]
cc[, bandS := factor(bandS, levels = c("142-143", "144-145", "138-141", "<136", "136-137", ">145"))]
f2 <- as.formula(paste("death30 ~ bandS +", paste(cv, collapse = " + ")))
m2 <- glm(f2, data = cc, family = binomial)
b2 <- summary(m2)$coefficients
r <- grep("bandS144-145", rownames(b2))[1]
cat(sprintf("ratio 144-145 vs 142-143: %.2f (%.2f-%.2f), p=%.4f\n",
            exp(b2[r, 1]), exp(b2[r, 1] - 1.96 * b2[r, 2]), exp(b2[r, 1] + 1.96 * b2[r, 2]), b2[r, 4]))

# ---- 4. E-value ----
ev <- function(o) if (o >= 1) o + sqrt(o * (o - 1)) else 1 / o + sqrt((1 / o) * (1 / o - 1))
cat(sprintf("E: 1.45=%.2f 1.78=%.2f 3.30=%.2f 3.37=%.2f 1.86=%.2f 1.11=%.2f | CI low 1.17=%.2f 1.42=%.2f\n",
            ev(1.45), ev(1.78), ev(3.30), ev(3.37), ev(1.86), ev(1.11), ev(1.17), ev(1.42)))
