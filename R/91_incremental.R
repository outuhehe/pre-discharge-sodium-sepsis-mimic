# ============================================================
# 91_incremental_value.R
# Question: does pre-discharge sodium add discrimination, reclassification
# and decision value beyond the 11 adjusted covariates?
# Design: nested logistic models in the complete-case panel (16,694 / 782)
# Output: out/inc_metrics.csv, out/inc_dca.csv, out/91_incremental.txt,
#         out/fig6_incremental.png
# Discipline: apparent discrimination with DeLong intervals (no resampling)
# ============================================================
suppressPackageStartupMessages({ library(data.table); library(pROC); library(rms) })
set.seed(20261210)
RNGkind(kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")

base_dir <- "out"
out_dir  <- "out"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

sink(file.path(out_dir, "91_incremental.txt"), split = TRUE)
hdr <- function(x) cat("\n", strrep("=", 70), "\n", x, "\n", strrep("=", 70), "\n", sep = "")

pf <- readRDS(file.path(base_dir, "t1_pf.rds"))
cov11 <- c("anchor_age", "gender_m", "charlson", "sofa_max", "vent_invasive",
           "vent_noninvasive", "rrt_any", "careunit_grp", "los_hosp", "cr", "hb")

d <- pf[complete.cases(pf[, c("death30", "band", "na", cov11), with = FALSE])]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
d[, careunit_grp := factor(careunit_grp)]
n <- nrow(d); ev <- sum(d$death30)
hdr("panel")
cat(sprintf("rows %d, deaths %d (%.2f%%)\n", n, ev, 100 * ev / n))
print(d[, .(n = .N, d = sum(death30)), by = band][order(band)])

dd <- datadist(d); options(datadist = "dd")
f_base <- as.formula(paste("death30 ~", paste(cov11, collapse = " + ")))
f_band <- as.formula(paste("death30 ~ band +", paste(cov11, collapse = " + ")))
f_lin  <- as.formula(paste("death30 ~ na +", paste(cov11, collapse = " + ")))
f_spl  <- as.formula(paste("death30 ~ rcs(na, 4) +", paste(cov11, collapse = " + ")))

fit <- list(base = glm(f_base, data = d, family = binomial),
            band = glm(f_band, data = d, family = binomial),
            lin  = glm(f_lin,  data = d, family = binomial),
            spl  = glm(f_spl,  data = d, family = binomial))
p <- lapply(fit, fitted)
cat("\nmodel parameters: ", paste(names(fit), sapply(fit, function(m) length(coef(m))), collapse = "; "), "\n")

hdr("apparent discrimination")
roc_l <- lapply(p, function(x) roc(d$death30, x, quiet = TRUE))
auc_v <- sapply(roc_l, function(r) as.numeric(auc(r)))
print(round(auc_v, 4))
cat("\nDeLong tests against the base model\n")
for (k in names(fit)[-1]) {
  tt <- roc.test(roc_l$base, roc_l[[k]], method = "delong")
  cat(sprintf("  %-4s dAUC = %+.4f (%+.5f to %+.5f), p = %.4g\n", k,
              auc_v[k] - auc_v["base"], tt$conf.int[1], tt$conf.int[2], tt$p.value))
}

hdr("reclassification and fit")
idi <- function(p0, p1, y) (mean(p1[y == 1]) - mean(p1[y == 0])) - (mean(p0[y == 1]) - mean(p0[y == 0]))
nri_c <- function(p0, p1, y) mean(p1[y == 1] > p0[y == 1]) + mean(p1[y == 0] < p0[y == 0]) - 1
nri_cat <- function(p0, p1, y, br = c(0.05, 0.10)) {
  c0 <- cut(p0, c(-Inf, br, Inf)); c1 <- cut(p1, c(-Inf, br, Inf))
  up <- as.integer(c1) > as.integer(c0); dn <- as.integer(c1) < as.integer(c0)
  mean(up[y == 1]) + mean(dn[y == 0]) - 1
}
brier <- function(p, y) mean((p - y)^2)
cal_slope <- function(p, y) unname(coef(glm(y ~ qlogis(p), family = binomial))[2])
cal_int   <- function(p, y) unname(coef(glm(y ~ offset(qlogis(p)), family = binomial))[1])

tab <- data.table(model = names(fit),
                  auc = round(auc_v, 4),
                  brier = round(sapply(p, brier, y = d$death30), 5),
                  cal_slope = round(sapply(p, cal_slope, y = d$death30), 3),
                  cal_intercept = round(sapply(p, cal_int, y = d$death30), 3))
for (k in c("band", "lin", "spl")) {
  tab[model == k, idi := round(idi(p$base, p[[k]], d$death30), 5)]
  tab[model == k, nri_cont := round(nri_c(p$base, p[[k]], d$death30), 4)]
  tab[model == k, nri_cat := round(nri_cat(p$base, p[[k]], d$death30), 4)]
}
print(tab)

hdr("decision curve analysis")
thr <- seq(0.02, 0.30, 0.01)
nb <- function(pp, y, t) {
  n <- length(y)
  tp <- sum(pp >= t & y == 1); fp <- sum(pp >= t & y == 0)
  tp / n - fp / n * t / (1 - t)
}
dca <- data.table(threshold = thr,
                  nb_base = sapply(thr, function(t) nb(p$base, d$death30, t)),
                  nb_band = sapply(thr, function(t) nb(p$band, d$death30, t)),
                  nb_spl  = sapply(thr, function(t) nb(p$spl,  d$death30, t)),
                  nb_all  = sapply(thr, function(t) ev / n - (n - ev) / n * t / (1 - t)))
dca[, d_band := nb_band - nb_base][, d_spl := nb_spl - nb_base]
print(round(dca, 4))
cat(sprintf("\nmax net benefit gain: band %+.4f at %.2f; spline %+.4f at %.2f\n",
            dca[which.max(d_band), d_band], dca[which.max(d_band), threshold],
            dca[which.max(d_spl), d_spl],  dca[which.max(d_spl), threshold]))
cat(sprintf("thresholds with positive gain: band >= %.2f to %.2f; spline >= %.2f to %.2f\n",
            min(dca[d_band > 0, threshold]), max(dca[d_band > 0, threshold]),
            min(dca[d_spl > 0, threshold]),  max(dca[d_spl > 0, threshold])))

hdr("figure 6")
png(file.path(out_dir, "fig6_incremental.png"), width = 3200, height = 1400, res = 300)
par(mfrow = c(1, 2), mar = c(4.5, 4.5, 1.2, 1), family = "sans", cex = 0.95)
plot(roc_l$base, col = "grey40", lwd = 1.6, legacy.axes = TRUE, grid = FALSE,
     xlab = "1 - specificity", ylab = "Sensitivity", main = "")
plot(roc_l$spl, col = "black", lwd = 1.8, add = TRUE)
legend("bottomright",
       legend = c(sprintf("Covariates only (C = %.3f)", auc_v["base"]),
                  sprintf("Covariates plus sodium, spline (C = %.3f)", auc_v["spl"])),
       col = c("grey40", "black"), lwd = c(1.6, 1.8), bty = "n", cex = 0.8)
text(0.62, 0.12, sprintf("dAUC = %+.4f", auc_v["spl"] - auc_v["base"]), cex = 0.85)
plot(dca$threshold, dca$nb_base, type = "l", col = "grey40", lwd = 1.6,
     ylim = c(0, max(dca$nb_all, dca$nb_base) * 1.05),
     xlab = "Threshold probability", ylab = "Net benefit", main = "")
lines(dca$threshold, dca$nb_spl, col = "black", lwd = 1.8)
lines(dca$threshold, dca$nb_all, col = "grey70", lwd = 1.2, lty = 2)
abline(h = 0, col = "grey85")
legend("topright", legend = c("Covariates only", "Covariates plus sodium", "Treat all"),
       col = c("grey40", "black", "grey70"), lwd = c(1.6, 1.8, 1.2), lty = c(1, 1, 2), bty = "n", cex = 0.8)
dev.off()
cat("figure written\n")

fwrite(tab, file.path(out_dir, "inc_metrics.csv"))
fwrite(dca, file.path(out_dir, "inc_dca.csv"))
hdr("ledger")
cat(sprintf("panel: t1_pf.rds, %d rows, %d deaths, complete cases only\n", n, ev))
cat("files: out/inc_metrics.csv, out/inc_dca.csv, out/fig6_incremental.png\n")
sink()
