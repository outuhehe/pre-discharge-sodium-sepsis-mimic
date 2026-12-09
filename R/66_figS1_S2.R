suppressPackageStartupMessages({
  library(data.table); library(ggplot2); library(grid); library(gridExtra)
})

proj <- Sys.getenv("MIMIC_PROJ", unset = "")
if (!nzchar(proj)) stop("Set MIMIC_PROJ to the project root before running this script")
proj <- normalizePath(proj, winslash = "/", mustWork = TRUE)
outdir <- file.path(proj, "out")
figdir <- file.path(proj, "figures_supp")
dir.create(figdir, recursive = TRUE, showWarnings = FALSE)

boot <- readRDS(file.path(outdir, "t1_nadir_boot.rds"))
bootdt <- data.table(nadir = boot$nadir)
boot_sum <- data.table(
  n = length(boot$nadir),
  point = boot$point,
  lo = as.numeric(quantile(boot$nadir, .025)),
  hi = as.numeric(quantile(boot$nadir, .975)),
  within = mean(boot$nadir >= 138 & boot$nadir <= 142)
)
fwrite(boot_sum, file.path(outdir, "supp_figS1_boot_summary.csv"))

p1 <- ggplot(bootdt, aes(x = nadir)) +
  annotate("rect", xmin = 138, xmax = 142, ymin = 0, ymax = Inf,
           fill = "grey90", colour = NA) +
  geom_histogram(binwidth = 0.2, fill = "grey55", colour = "white", linewidth = 0.25) +
  geom_vline(xintercept = boot_sum$point, linewidth = 0.8, colour = "black") +
  geom_vline(xintercept = c(boot_sum$lo, boot_sum$hi), linetype = "dashed",
             linewidth = 0.45, colour = "black") +
  scale_x_continuous(limits = c(136.8, 142.2), breaks = seq(137, 142, 1)) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(x = "Bootstrap nadir (mmol/L)", y = "Resamples",
       subtitle = sprintf("%d resamples; solid line, nadir %.1f; dashed lines, 95%% interval %.1f-%.1f; shaded, 138-142 (%.1f%%).",
                          boot_sum$n, boot_sum$point, boot_sum$lo, boot_sum$hi, 100 * boot_sum$within)) +
  theme_classic(base_size = 9) +
  theme(plot.subtitle = element_text(size = 7.2, hjust = 0),
        plot.margin = margin(8, 10, 6, 6))

ggsave(file.path(figdir, "FigureS1.png"), p1, width = 6.4, height = 3.5, dpi = 300, bg = "white")
ggsave(file.path(figdir, "FigureS1.pdf"), p1, width = 6.4, height = 3.5, bg = "white")

forest <- data.table(
  label = c("Main model",
            "Plus monitoring intensity",
            "Plus highest earlier value",
            "Admitted 135-145",
            "Admitted below 135",
            "Admitted above 145",
            "Never left 135-145"),
  or = c(1.45, 1.42, 1.35, 1.32, 2.61, 1.54, 1.45),
  lo = c(1.17, 1.15, 1.08, 1.01, 1.36, 0.74, 0.99),
  hi = c(1.79, 1.76, 1.67, 1.72, 5.04, 3.19, 2.12)
)
forest[, label := factor(label, levels = rev(label))]
forest[, y := .N:1]
fwrite(forest, file.path(outdir, "supp_figS2_forest.csv"))

pc <- ggplot(forest, aes(y = y, x = or)) +
  geom_vline(xintercept = 1, linetype = "dashed", linewidth = 0.4, colour = "grey35") +
  geom_vline(xintercept = 1.45, linetype = "dotted", linewidth = 0.35, colour = "grey55") +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.18, linewidth = 0.45,
                orientation = "y") +
  geom_point(shape = 15, size = 1.7) +
  scale_x_log10(limits = c(0.7, 5.6), breaks = c(0.8, 1, 1.5, 2, 3, 5)) +
  scale_y_continuous(breaks = forest$y, labels = forest$label, expand = expansion(add = 0.3)) +
  labs(x = "Adjusted odds ratio (log scale)", y = NULL, tag = "A") +
  theme_classic(base_size = 9) +
  theme(plot.tag = element_text(face = "bold", size = 10),
        axis.text.y = element_text(size = 8.2))

mort <- data.table(
  group = factor(c("All patients","All patients","Within 142-145","Within 142-145"),
                 levels = c("All patients","Within 142-145")),
  status = factor(c("Never above 145","Rose above 145","Never above 145","Rose above 145"),
                  levels = c("Never above 145","Rose above 145")),
  pct = c(3.51, 6.74, 3.99, 7.85)
)
fwrite(mort, file.path(outdir, "supp_figS2_mortality.csv"))

pd <- ggplot(mort, aes(x = group, y = pct, fill = status)) +
  geom_col(position = position_dodge(width = 0.62), width = 0.56,
           colour = "black", linewidth = 0.35) +
  geom_text(aes(label = sprintf("%.2f", pct)), position = position_dodge(width = 0.62),
            vjust = -0.35, size = 2.5) +
  scale_fill_manual(values = c("Never above 145" = "white", "Rose above 145" = "grey50")) +
  scale_y_continuous(limits = c(0, 9.2), breaks = seq(0, 9, 3),
                     expand = expansion(mult = c(0, 0.02))) +
  labs(x = NULL, y = "30-day mortality (%)", tag = "B") +
  theme_classic(base_size = 9) +
  theme(legend.position = "top", legend.direction = "horizontal",
        legend.title = element_blank(), legend.key.width = unit(1.0, "lines"),
        axis.text.x = element_text(size = 8.2),
        plot.tag = element_text(face = "bold", size = 10))

g2 <- arrangeGrob(pc, pd, ncol = 1, heights = c(1.35, 1))
ggsave(file.path(figdir, "FigureS2.png"), g2, width = 6.2, height = 7.2, dpi = 300, bg = "white")
ggsave(file.path(figdir, "FigureS2.pdf"), g2, width = 6.2, height = 7.2, bg = "white")
cat("saved FigureS1 and FigureS2\n")
