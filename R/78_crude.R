suppressPackageStartupMessages(library(data.table))
source("R/00_config.R")
d <- as.data.table(readRDS(file.path(DIR_OUT, "t1_pf.rds")))
d[, band := fcase(na < 136, "<136", na >= 136 & na <= 137, "136-137",
                  na >= 138 & na <= 141, "138-141", na >= 142 & na <= 145, "142-145",
                  na > 145, ">145")]
cr <- function(a, b) {  # a: table of 2x2 (exposed rows) with n,d
  o <- (a$d / (a$n - a$d)) / (b$d / (b$n - b$d))
  se <- sqrt(1 / a$d + 1 / (a$n - a$d) + 1 / b$d + 1 / (b$n - b$d))
  sprintf("%.2f (%.2f-%.2f)", o, exp(log(o) - 1.96 * se), exp(log(o) + 1.96 * se))
}
ref <- d[band == "138-141", .(n = .N, d = sum(death30))]
for (g in c("<136", "136-137", "142-145", ">145")) {
  a <- d[band == g, .(n = .N, d = sum(death30))]
  cat("138ref crude", g, cr(a, ref), "\n")
}
ref2 <- d[na >= 139 & na <= 141, .(n = .N, d = sum(death30))]
for (g in c("<136", "136-138", "142-145", ">145")) {
  a <- if (g == "136-138") d[na >= 136 & na <= 138, .(n = .N, d = sum(death30))] else d[band == g, .(n = .N, d = sum(death30))]
  cat("139ref crude", g, cr(a, ref2), " n=", a$n, " d=", a$d, "\n")
}
