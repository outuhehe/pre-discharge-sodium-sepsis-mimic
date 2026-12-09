# ============================================================
# make_renv_lock.R  --  build env/renv.lock from the locally installed library
#
# Why this is written by hand rather than renv::snapshot():
#   renv is not part of this machine's setup, and installing it only to take a snapshot hands the dependency graph to another set of rules;
#   instead tools::package_dependencies() expands installed.packages() recursively,
#   so every pinned version is the one on the machine that actually produced the paper numbers.
#
# Afterwards env/check_env.R can verify on any machine that the lock and the local library agree.
# Usage (project root): Rscript env/make_renv_lock.R
# ============================================================
suppressPackageStartupMessages({
  library(jsonlite); library(data.table)
})

PROJ <- Sys.getenv("MIMIC_PROJ", unset = NA_character_)
if (is.na(PROJ) || !nzchar(PROJ)) stop("set MIMIC_PROJ first")
PROJ <- normalizePath(PROJ, winslash = "/", mustWork = TRUE)
dir.create(file.path(PROJ, "env"), showWarnings = FALSE)

REPOS <- list(list(Name = "CRAN", URL = "https://cloud.r-project.org"))

# Direct dependencies: the same 12 packages recorded in out/r28_pkg_versions.txt
DIRECT <- c("cmprsk", "data.table", "ggplot2", "Hmisc", "lme4", "lmtest",
            "mice", "pROC", "rms", "sandwich", "survival", "tableone")

db <- installed.packages()
have <- rownames(db)
missing_direct <- setdiff(DIRECT, have)
if (length(missing_direct)) {
  stop("direct dependencies missing locally: ", paste(missing_direct, collapse = ", "))
}

# Recursive expansion; base and recommended packages ship with R and stay out of the lock (the R version fixes them)
base_pkgs <- rownames(installed.packages(priority = "base"))
rec_deps <- tools::package_dependencies(DIRECT, db = db,
                                        which = c("Depends", "Imports", "LinkingTo"),
                                        recursive = TRUE)
raw_pkgs <- sort(unique(c(DIRECT, unlist(rec_deps))))
# LinkingTo entries that are only needed at compile time and are not installed here (RcppArmadillo, say) stay out of the lock,
# otherwise renv::restore stalls on a machine without a toolchain; env/README.md notes them instead.
not_installed <- setdiff(raw_pkgs, have)
all_pkgs <- intersect(raw_pkgs, have)
all_pkgs <- setdiff(all_pkgs, c(base_pkgs, "R"))

one_level <- tools::package_dependencies(all_pkgs, db = db,
                                         which = c("Depends", "Imports", "LinkingTo"),
                                         recursive = FALSE)

pkgs <- lapply(all_pkgs, function(p) {
  req <- setdiff(one_level[[p]], c(base_pkgs, "R"))
  req <- sort(intersect(req, all_pkgs))
  out <- list(
    Package      = p,
    Version      = as.character(db[p, "Version"]),
    Source       = "Repository",
    Repository   = "CRAN",
    Requirements = if (length(req)) req else list()
  )
  if (length(req) == 0) out$Requirements <- list()
  out
})
names(pkgs) <- all_pkgs

lock <- list(
  R = list(
    Version      = paste(R.version$major, R.version$minor, sep = "."),
    Repositories = REPOS
  ),
  Packages = pkgs
)

path <- file.path(PROJ, "env", "renv.lock")
writeLines(toJSON(lock, auto_unbox = TRUE, pretty = TRUE, null = "null"), path)

# ---- self-check: read back -> package count / version-by-version alignment / direct dependencies all present ----
back <- fromJSON(path, simplifyVector = FALSE)
ver_ok <- vapply(names(back$Packages), function(p) {
  identical(as.character(back$Packages[[p]]$Version), as.character(db[p, "Version"]))
}, logical(1))

flat <- data.table(
  package   = names(back$Packages),
  version   = vapply(back$Packages, function(x) as.character(x$Version), ""),
  direct    = names(back$Packages) %in% DIRECT,
  n_req     = vapply(back$Packages, function(x) length(x$Requirements), 0L)
)
setorder(flat, -direct, package)
fwrite(flat, file.path(PROJ, "env", "package_versions.csv"), bom = FALSE)

cat(sprintf("renv.lock: %d packages (direct %d / transitive %d), R %s\n",
            length(back$Packages), sum(flat$direct), sum(!flat$direct),
            back$R$Version))
cat(sprintf("versions aligned one by one with the local library: %s (%d / %d)\n",
            if (all(ver_ok)) "PASS" else "FAIL", sum(ver_ok), length(ver_ok)))
cat(sprintf("direct dependencies all present: %s\n",
            if (all(DIRECT %in% names(back$Packages))) "PASS" else "FAIL"))
cat(sprintf("file %s bytes\n", file.info(path)$size))
if (length(not_installed)) {
  cat("dependencies not installed and therefore not written to the lock: ", paste(not_installed, collapse = ", "), "\n")
  writeLines(not_installed, file.path(PROJ, "env", "not_installed_deps.txt"))
} else {
  suppressWarnings(file.remove(file.path(PROJ, "env", "not_installed_deps.txt")))
}
if (!all(ver_ok)) quit(status = 1L)