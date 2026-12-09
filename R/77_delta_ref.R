suppressPackageStartupMessages({library(data.table); library(mice)})
source("R/00_config.R")
cv <- setdiff(COVARS, "is_home")
lv <- c("138-141", "<136", "136-137", "142-145", ">145")
pf <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
pf[, bandN := fcase(na < 136, "<136", na >= 136 & na <= 137, "136-137",
                    na >= 138 & na <= 141, "138-141", na >= 142 & na <= 145, "142-145",
                    na > 145, ">145")]
pf[, bandN := factor(bandN, levels = lv)]
dat <- pf[, c("death30", "bandN", cv, "na"), with = FALSE]
dat$careunit_grp <- as.factor(dat$careunit_grp)
sdhb <- sd(dat$hb, na.rm = TRUE)
cat("sd hb:", round(sdhb, 2), " exposed missing hb:",
    dat[bandN == "142-145" & is.na(hb), .N], "\n")
ini <- mice(dat[, !"na", with = FALSE], maxit = 0)
meth <- ini$method; meth[c("cr", "hb")] <- "pmm"
imp <- mice(dat[, !"na", with = FALSE], m = 20, maxit = 5, method = meth, seed = 20261207, printFlag = FALSE)
f <- as.formula(paste("death30 ~ bandN +", paste(cv, collapse = " + ")))
res <- data.table()
for (sh in c(-3, -2, -1, 1)) {
  qs <- list()
  for (i in 1:20) {
    d <- as.data.table(complete(imp, i))
    d <- cbind(d, exposed_missing = dat$bandN == "142-145" & is.na(dat$hb))
    d[exposed_missing == TRUE, hb := hb + sh * sdhb]
    m <- glm(f, data = d, family = binomial)
    b <- summary(m)$coefficients
    qs[[i]] <- data.table(est = b["bandN142-145", 1], se = b["bandN142-145", 2])
  }
  Q <- rbindlist(qs)
  W <- mean(Q$se^2); Bn <- var(Q$est); Tt <- W + 1.05 * Bn; df <- 19 * (1 + W/(1.05*Bn))^2
  res <- rbind(res, data.table(shift = sh, or = exp(mean(Q$est)),
    lo = exp(mean(Q$est) - qt(0.975, df)*sqrt(Tt)), hi = exp(mean(Q$est) + qt(0.975, df)*sqrt(Tt))))
}
print(res[, .(shift, OR = round(or, 2), lo = round(lo, 2), hi = round(hi, 2))])
cat(sprintf("range %.2f to %.2f\n", min(res$or), max(res$or)))
