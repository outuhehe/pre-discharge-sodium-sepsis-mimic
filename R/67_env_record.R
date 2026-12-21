# 67_env_record.R -- record the environment and package versions needed to rebuild this package
# Usage (cwd = project root; set MIMIC_PROJ first):
#   Rscript R/67_env_record.R
# Output: out/r28_pkg_versions.txt
# Note: every source of 00_config.R writes that session to out/sessionInfo.txt (packages actually
#       loaded at the time). This script does the opposite: it loads every package the package uses
#       and records their versions, so this file is the complete list and sessionInfo.txt is "what this run used".

source("R/00_config.R")

pkgs <- c("cmprsk", "data.table", "ggplot2", "Hmisc", "lme4", "lmtest",
          "mice", "pROC", "rms", "sandwich", "survival", "tableone")

lines <- c(
  paste("Recorded at     :", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("R version       :", R.version.string),
  paste("Platform        :", R.version$platform),
  paste("OS              :", utils::sessionInfo()$running),
  paste("DuckDB          :", Sys.getenv("DUCKDB_VERSION", unset = "unknown"), "(in-process; no database server)"),
  paste("Time zone       :", Sys.timezone()),
  paste("Locale collate  :", Sys.getlocale("LC_COLLATE")),
  ""
)

ver <- vapply(pkgs, function(p) {
  ok <- requireNamespace(p, quietly = TRUE)
  if (!ok) return("NOT INSTALLED")
  as.character(utils::packageVersion(p))
}, character(1))

lines <- c(lines,
  sprintf("%-12s %s", names(ver), unname(ver)),
  "",
  paste("Base packages  :", paste(rownames(installed.packages(priority = "base")),
                                 collapse = ", "))
)

writeLines(lines, file.path(DIR_OUT, "r28_pkg_versions.txt"), useBytes = TRUE)
cat(paste(lines, collapse = "\n"), "\n")
cat("\nWritten to", file.path(DIR_OUT, "r28_pkg_versions.txt"), "\n")