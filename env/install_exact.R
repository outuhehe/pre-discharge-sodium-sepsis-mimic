# ============================================================
# install_exact.R  --  install packages at the pinned versions in env/renv.lock (the fallback installer)
#
# renv is preferred; without renv it falls back to remotes::install_version (CRAN source install).
# Both paths use explicit package@version pins and never resolve latest.
#
# Usage (project root):
#   Rscript env/install_exact.R            # install everything
#   Rscript env/install_exact.R cmprsk mice # install the named packages only
# ============================================================
suppressPackageStartupMessages(library(jsonlite))

lock <- fromJSON(file.path("env", "renv.lock"), simplifyVector = FALSE)
want <- vapply(lock$Packages, function(x) as.character(x$Version), "")
want <- want[order(names(want))]

args <- commandArgs(trailingOnly = TRUE)
if (length(args)) {
  unknown <- setdiff(args, names(want))
  if (length(unknown)) stop("not in the lock: ", paste(unknown, collapse = ", "))
  want <- want[names(want) %in% args]
}

db <- installed.packages()
inst <- ifelse(names(want) %in% rownames(db),
               as.character(db[names(want), "Version"]), NA_character_)
todo <- names(want)[is.na(inst) | inst != want]
if (!length(todo)) {
  cat("the local library already matches the lock, nothing to install\n"); quit(status = 0L)
}
cat(sprintf("%d package(s) to install: %s\n", length(todo), paste(todo, collapse = ", ")))

if (requireNamespace("renv", quietly = TRUE)) {
  cat("using renv::install(pkg@version)\n")
  renv::install(paste0(todo, "@", want[todo]), prompt = FALSE)
} else if (requireNamespace("remotes", quietly = TRUE)) {
  cat("using remotes::install_version()\n")
  for (p in todo) {
    remotes::install_version(p, version = want[[p]], upgrade = "never",
                             repos = "https://cloud.r-project.org")
  }
} else {
  stop("either renv or remotes is required: install.packages(c('renv')) then rerun")
}

# re-check immediately after installing, so a half-finished install is not taken as complete
r <- system2(file.path(R.home("bin"), "Rscript"), "env/check_env.R",
             stdout = TRUE, stderr = TRUE)
cat(paste(r, collapse = "\n"), "\n")
if (!is.null(attr(r, "status")) && attr(r, "status") != 0) quit(status = 1L)