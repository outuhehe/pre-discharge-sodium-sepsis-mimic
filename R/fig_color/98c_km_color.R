# 64_fig4_km.R -- Figure 4, cumulative mortality within 30 days after
# hospital discharge by pre-discharge sodium band.
#
# Input:
#   out/na_hosp.csv  discharge sodium, 30-day death flag and days to death
#
# Outputs:
#   figs/fig4_km_mortality.png and .pdf
#   out/fig4_km_curves.csv  plotted cumulative mortality grid
#   out/fig4_km_risk.csv    number at risk at 0, 10, 20 and 30 days
#
# Unadjusted Kaplan-Meier curves. Death is the event; patients alive at 30
# days are censored at 30. The log-rank test compares the five bands.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = "")
if (!nzchar(PROJ)) stop("set MIMIC_PROJ to the project root first")
COL <- file.path(PROJ, "color")
dir.create(COL, recursive = TRUE, showWarnings = FALSE)
setwd(PROJ)
dir.create("figs", recursive = TRUE, showWarnings = FALSE)

nh <- read.csv(file.path("out", "na_hosp.csv"), stringsAsFactors = FALSE)
stopifnot(all(c("hadm_id", "na_dc", "death30", "days_to_death") %in% names(nh)))
stopifnot(!anyNA(nh$na_dc), !anyNA(nh$death30))

nh$band <- ifelse(nh$na_dc < 136, "<136",
           ifelse(nh$na_dc <= 137, "136-137",
           ifelse(nh$na_dc <= 141, "138-141",
           ifelse(nh$na_dc <= 145, "142-145", ">145"))))
bands <- c("<136", "136-137", "138-141", "142-145", ">145")
BAND_COL <- c("<136" = "#0072B2", "136-137" = "#56B4E9", "138-141" = "#009E73", "142-145" = "#E69F00", ">145" = "#D55E00")

nh$band <- factor(nh$band, levels = bands)
stopifnot(all(table(nh$band) == c(3839L, 3339L, 7574L, 3108L, 607L)))

d <- nh[, c("hadm_id", "band", "death30", "days_to_death")]
d$event <- as.integer(d$death30 == 1)
stopifnot(!anyNA(d$days_to_death[d$event == 1]))
d$time <- ifelse(d$event == 1, d$days_to_death, 30)
d$time <- pmin(pmax(as.numeric(d$time), 0), 30)

library(survival)
fit <- survfit(Surv(time, event) ~ band, data = d, conf.type = "none")
lr <- survdiff(Surv(time, event) ~ band, data = d)
pval <- pchisq(lr$chisq, df = length(lr$n) - 1, lower.tail = FALSE)

grid <- seq(0, 30, by = 0.25)
curves <- do.call(rbind, lapply(bands, function(b) {
  sb <- summary(survfit(Surv(time, event) ~ 1, data = d[d$band == b, ]),
                times = grid, extend = TRUE)
  data.frame(time = grid, band = b, survival = 100 * sb$surv)
}))

final <- 100 - tapply(d$event, d$band, mean) * 100
km_final <- sapply(bands, function(b) tail(curves$survival[curves$band == b], 1))
stopifnot(max(abs(km_final - final)) < 0.05)

risk_times <- c(0, 10, 20, 30)
sm <- summary(fit, times = risk_times, extend = TRUE)
risk <- data.frame(time = sm$time, n = sm$n.risk,
                   band = sub("band=", "", as.character(sm$strata)))
risk$band <- factor(risk$band, levels = bands)

write.csv(curves, file.path(COL, "fig3_km_curves.csv"), row.names = FALSE)
write.csv(risk, file.path(COL, "fig3_km_risk.csv"), row.names = FALSE)

labels <- c("<136", "136-137", "138-141 (reference)", "142-145", ">145")
ltys <- c(1, 2, 1, 3, 4)
lwds <- c(1.2, 1.0, 2.0, 1.5, 1.2)
p_text <- if (pval < 0.001) "Log-rank P < 0.001" else sprintf("Log-rank P = %.3f", pval)

draw <- function() {
  layout(matrix(c(1, 2), ncol = 1), heights = c(3.10, 1.00))
  par(mar = c(3.5, 4.3, 0.5, 0.5), mgp = c(2.1, 0.5, 0), tcl = -0.25,
      las = 0, cex.axis = 0.95, xaxs = "i", yaxs = "i")
  plot(NA, xlim = c(0, 30), ylim = c(0, 100), axes = FALSE, xlab = "", ylab = "")
  for (i in seq_along(bands)) {
    z <- curves[curves$band == bands[i], ]
    lines(z$time, z$survival, lty = ltys[i], lwd = lwds[i] + 0.4, col = BAND_COL[i])
  }
  axis(1, at = seq(0, 30, 5), cex.axis = 0.95)
  axis(2, at = seq(0, 100, 25), cex.axis = 0.95, las = 1)
  mtext("Days since hospital discharge", side = 1, line = 2.2, cex = 1)
  mtext("Survival probability (%)", side = 2, line = 2.4, cex = 1, las = 0)
  text(29.6, 45, p_text, adj = 1, cex = 0.78)
  legend("bottomright",
         legend = sprintf("%s (%.1f%%)", labels, km_final),
         lty = ltys, lwd = lwds + 0.4, col = BAND_COL, bty = "n",
         cex = 0.76, seg.len = 2.2, x.intersp = 0.8, y.intersp = 1.0,
         inset = c(0.01, 0.01))

  par(mar = c(0.2, 4.3, 0.2, 0.5))
  plot(NA, xlim = c(0, 1), ylim = c(0, 7.2), axes = FALSE, xlab = "", ylab = "")
  rw <- reshape(risk[, c("band", "time", "n")], idvar = "band",
                timevar = "time", direction = "wide")
  rw <- rw[match(bands, rw$band), ]
  short <- c("<136", "136-137", "138-141*", "142-145", ">145")
  text(0, 6.30, sprintf("%-13s %7s %7s %7s %7s",
                        "No. at risk", "0", "10", "20", "30"),
       adj = 0, family = "mono", cex = 0.62, font = 2, xpd = NA)
  for (i in seq_along(bands)) {
    y <- 5.30 - (i - 1) * 1.05
    text(0, y, sprintf("%-13s %7s %7s %7s %7s", short[i],
                       format(rw$n.0[i], big.mark = ","),
                       format(rw$n.10[i], big.mark = ","),
                       format(rw$n.20[i], big.mark = ","),
                       format(rw$n.30[i], big.mark = ",")),
         adj = 0, family = "mono", cex = 0.62, xpd = NA, col = BAND_COL[i])
  }
  text(0, 0.35, "* reference band", adj = 0, cex = 0.56, xpd = NA)
}

png(file.path(COL, "fig3_km_color.png"),
    width = 3.6, height = 3.6, units = "in", res = 300, pointsize = 7.5, type = "cairo")
draw()
dev.off()


cat(sprintf("figure 4 KM: %d admissions, %d deaths\n", nrow(d), sum(d$event)))
cat(sprintf("30-day survival: %s\n",
            paste(sprintf("%s %.1f%%", bands, km_final), collapse = "; ")))
cat(sprintf("log-rank chi-square = %.2f, df = %d, P = %s\n",
            lr$chisq, length(lr$n) - 1, format.pval(pval, digits = 3)))
cat("wrote figs/fig4_km_mortality.png and .pdf; out/fig4_km_curves.csv; out/fig4_km_risk.csv\n")
