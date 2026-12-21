$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
python (Join-Path $PSScriptRoot "run_sodium_all.py") @args
exit $LASTEXITCODE
