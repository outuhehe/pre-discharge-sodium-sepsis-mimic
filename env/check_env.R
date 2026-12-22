# ============================================================
# check_env.R  --  check whether the local R library matches env/renv.lock
# Usage (from any directory):
#   Rscript env/check_env.R                       # reads the project's env/renv.lock
#   Rscript env/check_env.R path/to/renv.lock
# Exit code: 0 fully aligned; 1 something missing or a version differs
# ============================================================
suppressPackageStartupMessages(library(jsonlite))

arg <- commandArgs(trailingOnly = TRUE)
lock_path <- if (length(arg)) arg[1] else file.path("env", "renv.lock")
if (!file.exists(lock_path)) stop("lock file not found: ", lock_path)

lock <- fromJSON(lock_path, simplifyVector = FALSE)
db <- installed.packages()

rv_lock <- lock$R$Version
rv_now  <- paste(R.version$major, R.version$minor, sep = ".")
r_ok <- identical(sub("\\.[0-9]+$", "", rv_lock), sub("\\.[0-9]+$", "", rv_now))

cat(sprintf("lock: %s (%d packages)\n", lock_path, length(lock$Packages)))
cat(sprintf("R version: lock %s / local %s -> %s\n", rv_lock, rv_now,
            if (r_ok) "PASS" else "FAIL"))

rows <- lapply(names(lock$Packages), function(p) {
  want <- as.character(lock$Packages[[p]]$Version)
  got  <- if (p %in% rownames(db)) as.character(db[p, "Version"]) else NA_character_
  data.frame(package = p, lock = want, installed = got,
             status = ifelse(is.na(got), "missing",
                      ifelse(identical(want, got), "same", "version mismatch")),
             stringsAsFactors = FALSE)
})
res <- do.call(rbind, rows)

n_bad <- sum(res$status != "same")
cat(sprintf("packages: same %d / %d; missing %d; version mismatch %d\n",
            sum(res$status == "same"), nrow(res),
            sum(res$status == "missing"), sum(res$status == "version mismatch")))
if (n_bad) {
  print(res[res$status != "same", ], row.names = FALSE)
}
extra <- setdiff(rownames(db), names(lock$Packages))
cat(sprintf("the local library also holds %d packages not in the lock (they do not affect reproduction and are listed for reference only)\n", length(extra)))

ok <- r_ok && n_bad == 0
cat(sprintf("\nresult: %s\n", if (ok) "PASS, environment matches the lock" else "FAIL, close the gaps before running the analysis"))
if (!ok) quit(status = 1L)