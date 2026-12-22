# 97_v5_figs.R
# Regenerate two figures for the lean v5 manuscript:
#   fig4_sensitivity_v5.png : forest of retained sensitivity / BUN checks
#   fig5_roc_v5.png         : ROC, covariates-only vs covariates + sodium band
# All forest values are locked estimates already reported in the manuscript.
suppressPackageStartupMessages({ library(data.table); library(pROC) })
base_dir <- "out"
out_dir  <- "out"

pf <- readRDS(file.path(base_dir, "t1_pf.rds"))
cov11 <- c("anchor_age", "gender_m", "charlson", "sofa_max", "vent_invasive",
           "vent_noninvasive", "rrt_any", "careunit_grp", "los_hosp", "cr", "hb")
d <- pf[complete.cases(pf[, c("death30", "band", cov11), with = FALSE])]
d[, band := factor(band, levels = c("138-141", "<136", "136-137", "142-145", ">145"))]
d[, careunit_grp := factor(careunit_grp)]
f_base <- as.formula(paste("death30 ~", paste(cov11, collapse = " + ")))
f_band <- as.formula(paste("death30 ~ band +", paste(cov11, collapse = " + ")))
m0 <- glm(f_base, data = d, family = binomial)
m1 <- glm(f_band, data = d, family = binomial)
r0 <- roc(d$death30, fitted(m0), quiet = TRUE)
r1 <- roc(d$death30, fitted(m1), quiet = TRUE)
c0 <- as.numeric(auc(r0)); c1 <- as.numeric(auc(r1))
cat(sprintf("C base %.4f band %.4f\n", c0, c1))

png(file.path(out_dir, "fig5_roc_v5.png"), width = 1600, height = 1400, res = 150)
plot(r0, col = "#0072B2", lwd = 2.2, main = "Incremental discrimination, MIMIC-IV complete cases",
     xlab = "1 - Specificity", ylab = "Sensitivity", legacy.axes = TRUE)
plot(r1, col = "#D55E00", lwd = 2.2, add = TRUE)
abline(a = 0, b = 1, lty = 3, col = "#999999")
legend("bottomright", bty = "n", lwd = 2.2, col = c("#0072B2", "#D55E00"),
       legend = c(sprintf("Covariates only, C = %.3f", c0),
                  sprintf("Covariates + sodium band, C = %.3f", c1)))
dev.off()

hosp <- fread(file.path(base_dir, "hospice_sensitivity_models.csv"))
get_hosp <- function(v) {
  r <- hosp[variant == v & term == "142-145"]
  if (nrow(r) != 1) stop("missing hospice sensitivity row: ", v)
  c(r$OR, r$lo, r$hi)
}
h_all <- get_hosp("hospice_all_retained")
h_known <- get_hosp("hospice_only_known_disposition")

lab <- c("Primary, 142-145 mmol/L", "Death at 90 days", "Death at 365 days",
         "Exposed range re-cut 143-145", "Plus discharge urea nitrogen",
         "Plus urea nitrogen / creatinine ratio", "Ratio <= 20 stratum",
         "Ratio > 20 stratum", "Urea nitrogen always < 20 mg/dL",
         "Hospice or missing disposition retained",
         "Hospice retained, known disposition")
or <- c(1.45, 1.37, 1.32, 1.62, 1.41, 1.41, 1.44, 1.43, 1.78, h_all[1], h_known[1])
lo <- c(1.17, 1.18, 1.18, 1.29, 1.14, 1.14, 1.01, 1.09, 1.25, h_all[2], h_known[2])
hi <- c(1.79, 1.59, 1.48, 2.04, 1.74, 1.74, 2.05, 1.87, 2.54, h_all[3], h_known[3])
k <- length(or)
png(file.path(out_dir, "fig4_sensitivity_v5.png"), width = 3600, height = 2400, res = 300)
par(mar = c(5, 23, 3, 2))
plot(NA, xlim = c(0.9, 4.6), ylim = c(0.5, k + 0.5), log = "x", yaxt = "n",
     xlab = "Adjusted odds ratio (95% CI), log scale", ylab = "",
     main = "Sensitivity and volume-depletion checks, 142-145 mmol/L")
axis(2, at = k:1, labels = lab, las = 1, cex.axis = 0.80)
abline(v = 1, col = "#666666")
abline(v = 1.45, lty = 2, col = "#0072B2")
y <- k:1
ROW_COL <- c("#0072B2", "#56B4E9", "#56B4E9", "#E69F00", "#009E73", "#009E73", "#CC79A7", "#CC79A7", "#009E73", "#6A3D9A", "#6A3D9A")
segments(lo, y, hi, y, lwd = 2.2, col = ROW_COL)
points(or, y, pch = 15, cex = 1.3, col = ROW_COL)
text(hi + 0.06, y, sprintf("%.2f (%.2f-%.2f)", or, lo, hi), pos = 4, cex = 0.72, col = ROW_COL)
dev.off()
cat("figures written\n")