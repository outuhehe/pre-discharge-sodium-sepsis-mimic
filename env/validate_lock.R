# Strict JSON Schema validation against the draft-07 lockfile schema shipped with renv (read only, nothing installed).
# Dependency: jsonvalidate (with V8). Without it the check degrades to "renv parses it and the key fields are present".
args <- commandArgs(trailingOnly = TRUE)
path <- if (length(args)) args[1] else "env/renv.lock"

lf <- renv:::lockfile_read(path)
pk <- lf$Packages
cat(sprintf("renv %s parsed it: %d packages, R %s\n",
            as.character(packageVersion("renv")), length(pk), lf$R$Version))

schema <- system.file("schema", "draft-07.renv.lock.schema.json", package = "renv")
if (nzchar(schema) && requireNamespace("jsonvalidate", quietly = TRUE)) {
  ok <- jsonvalidate::json_validate(path, schema, engine = "ajv", verbose = TRUE)
  cat("strict schema check: ", if (isTRUE(ok)) "PASS" else "FAIL", "\n")
  if (!isTRUE(ok)) print(attr(ok, "errors"))
} else {
  cat("strict schema check: N/A (jsonvalidate missing or renv ships no schema)\n")
}

need <- c("Package", "Version", "Source", "Repository")
bad <- vapply(pk, function(x) !all(need %in% names(x)), logical(1))
okv <- vapply(pk, function(x) !inherits(try(numeric_version(x$Version), silent = TRUE),
                                        "try-error"), logical(1))
cat(sprintf("key fields present: %s (%d missing)\n",
            if (!any(bad)) "PASS" else "FAIL", sum(bad)))
cat(sprintf("versions parseable: %s (%d / %d)\n",
            if (all(okv)) "PASS" else "FAIL", sum(okv), length(okv)))

if (any(bad) || !all(okv)) quit(status = 1L)