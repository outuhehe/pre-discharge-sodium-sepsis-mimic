# 98d_flowB_color.R -- recolored panel B (eICU-CRD) of Figure 1, horizontal layout.
# Counts are the locked cohort numbers already printed in the submitted panel B.
suppressPackageStartupMessages({ library(ggplot2) })
OUT <- file.path(Sys.getenv("MIMIC_PROJ", unset = ""), "color")
if (!nzchar(Sys.getenv("MIMIC_PROJ", unset = ""))) stop("set MIMIC_PROJ to the project root first")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)

main <- data.frame(
  x = c(1.6, 5.0, 8.4),
  lab = c("eICU-CRD sepsis-related\nICU admissions\nAdults, first ICU stay,\nICD-9 sepsis codes\n10,148",
          "With sodium in last 24 h\nbefore ICU discharge\n8,881",
          "ICU survivors with\ndischarge sodium\n7,619 (405 deaths)\n192 hospitals"),
  fill = c("#E6F4EF", "#E6F4EF", "#E6F4EF"),
  edge = c("#009E73", "#009E73", "#009E73")
)
exc <- data.frame(
  x = c(3.3, 6.7),
  lab = c("Excluded, no sodium\n1,267", "Excluded, died in ICU\n1,262")
)

gp <- ggplot() +
  geom_rect(data = main, aes(xmin = x - 1.45, xmax = x + 1.45, ymin = 1.55, ymax = 3.45),
            fill = main$fill, colour = main$edge, linewidth = 0.6) +
  geom_text(data = main, aes(x = x, y = 2.5, label = lab), size = 3.4, lineheight = 1.0) +
  geom_rect(data = exc, aes(xmin = x - 1.05, xmax = x + 1.05, ymin = 0.15, ymax = 1.05),
            fill = "#FBE9E7", colour = "#D55E00", linewidth = 0.4, linetype = "dashed") +
  geom_text(data = exc, aes(x = x, y = 0.6, label = lab), size = 3.1,
            colour = "#8C3B2E", lineheight = 1.0) +
  annotate("segment", x = c(3.05, 6.45), xend = c(3.55, 6.95), y = 2.5, yend = 2.5,
           linewidth = 0.5, colour = "#009E73",
           arrow = arrow(length = unit(0.10, "inches"), type = "closed")) +
  annotate("segment", x = c(3.3, 6.7), xend = c(3.3, 6.7), y = 1.55, yend = 1.05,
           linetype = "dashed", linewidth = 0.35, colour = "#D55E00") +
  coord_cartesian(xlim = c(0, 10), ylim = c(0, 3.7), expand = FALSE) +
  theme_void(base_size = 11) +
  theme(plot.margin = margin(8, 8, 8, 8))

png(file.path(OUT, "fig1B_flow_color.png"), width = 2160, height = 700, res = 300, bg = "white")
print(gp)
dev.off()
cat("panel B color written\n")