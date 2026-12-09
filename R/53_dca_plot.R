# 40_dca_plot.R -- decision curve plot (greyscale, 300 dpi); draws only the numbers already in out/r39_dca_curve.csv
cur <- read.csv("out/r39_dca_curve.csv")
png("out/fig5_dca.png", width = 2400, height = 1800, res = 300)
par(mar = c(4.2, 4.2, 1.6, 1.2), mgp = c(2.6, 0.7, 0), cex.axis = 0.9, cex.lab = 1)
plot(NA, xlim = c(0, 0.25), ylim = c(-0.01, 0.05), xlab = "Threshold probability",
     ylab = "Net benefit", axes = FALSE, las = 1)
axis(1, at = seq(0, 0.25, 0.05), cex.axis = 0.9)
axis(2, at = seq(-0.01, 0.05, 0.01), cex.axis = 0.9)
box(bty = "l")
abline(h = 0, col = "grey55", lwd = 1)
lines(cur$pt, cur$all,    lty = 1, lwd = 1.4, col = "grey35")
lines(cur$pt, cur$na144,  lty = 2, lwd = 1.4, col = "grey35")
lines(cur$pt, cur$band,   lty = 4, lwd = 1.4, col = "grey35")
lines(cur$pt, cur$noband, lty = 3, lwd = 1.4, col = "black")
lines(cur$pt, cur$model,  lty = 1, lwd = 2.0, col = "black")
legend(0.145, 0.049,
       legend = c("Model, 12 covariates (10-fold CV)", "Model without sodium band",
                  "Treat if sodium 144 or above", "Treat if 142-145 band",
                  "Treat all", "Treat none"),
       lty = c(1, 3, 2, 4, 1, 1), lwd = c(2, 1.4, 1.4, 1.4, 1.4, 1),
       col = c("black", "black", "grey35", "grey35", "grey35", "grey55"),
       bty = "n", cex = 0.72)
dev.off()
cat("ok fig5_dca\n")
print(file.size("out/fig5_dca.png"))