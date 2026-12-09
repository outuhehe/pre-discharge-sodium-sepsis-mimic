suppressPackageStartupMessages({library(data.table); library(mice)})
source("R/00_config.R")
pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
pf[, bandN := fcase(na < 136, "<136", na >= 136 & na <= 137, "136-137",
                    na >= 138 & na <= 141, "138-141", na >= 142 & na <= 145, "142-145",
                    na > 145, ">145")]
pf[, bandN := factor(bandN, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
cv <- setdiff(COVARS, "is_home")
dat <- pf[, c("death30", "bandN", cv), with = FALSE]
dat$careunit_grp <- as.factor(dat$careunit_grp)
ini <- mice(dat, maxit = 0); meth <- ini$method; meth[c("cr", "hb")] <- "pmm"
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
imp <- mice(dat, m = 20, maxit = 5, method = meth, seed = 20261207, printFlag = FALSE)

lv <- character(0); estM <- numeric(0); seM <- numeric(0)
for (i in 1:20) {
  d <- complete(imp, i)
  m <- glm(death30 ~ bandN + anchor_age + gender_m + charlson + sofa_max + vent_invasive +
             vent_noninvasive + rrt_any + careunit_grp + los_hosp + cr + hb,
           data = d, family = binomial)
  b <- summary(m)$coefficients
  i2 <- grep("^bandN", rownames(b))
  lv <- c(lv, rownames(b)[i2]); estM <- c(estM, b[i2, 1]); seM <- c(seM, b[i2, 2])
}
D <- data.table(level = lv, est = estM, se = seM)
rows <- unique(D$level)
out <- data.table()
for (k in rows) {
  e <- D[level == k, est]; s <- D[level == k, se]
  W <- mean(s^2); Bn <- var(e); m_ <- length(e)
  T_ <- W + (1 + 1 / m_) * Bn
  df <- (m_ - 1) * (1 + W / ((1 + 1 / m_) * Bn))^2
  q <- qt(0.975, df)
  out <- rbind(out, data.table(level = k, OR = exp(mean(e)),
                               lo = exp(mean(e) - q * sqrt(T_)),
                               hi = exp(mean(e) + q * sqrt(T_)), df = round(df, 1)))
}
out[, `:=`(OR = round(OR, 2), lo = round(lo, 2), hi = round(hi, 2))]
print(out)
