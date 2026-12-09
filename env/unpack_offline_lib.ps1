# ================================================================
# unpack_offline_lib.ps1 - expand env\rlib.zip into env\rlib on a target machine
#
#   powershell -ExecutionPolicy Bypass -File env\unpack_offline_lib.ps1
#
# Then run: run.bat offline
# The bundled library is used through R_LIBS_USER and does not touch the system
# library, so an existing R installation is left unchanged.
# ================================================================
param(
  [string]$Zip = "",
  [string]$OutDir = ""
)
$ErrorActionPreference = "Stop"

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$proj = Split-Path -Parent $here
$zipPath = if ($Zip) { $Zip } else { Join-Path $here "rlib.zip" }
if (-not (Test-Path $zipPath)) { throw "rlib.zip not found: $zipPath" }

$dest = if ($OutDir) { $OutDir } else { Join-Path $here "rlib" }
if (Test-Path $dest) {
  Write-Host ("[unpack] removing the previous copy at " + $dest)
  Remove-Item $dest -Recurse -Force
}

$parent = Split-Path -Parent $dest
if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent | Out-Null }
Expand-Archive -Path $zipPath -DestinationPath $parent -Force
$created = Join-Path $parent "rlib"
if ($created -ne $dest) {
  if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
  Move-Item $created $dest -Force
}
if (-not (Test-Path $dest)) { throw "expected a package folder at $dest after expanding the archive" }

$manifest = Join-Path $dest "MANIFEST.csv"
if (Test-Path $manifest) {
  $n = (Import-Csv $manifest).Count
  Write-Host ("[unpack] packages unpacked: " + $n)
} else {
  Write-Host "[unpack][warn] MANIFEST.csv is absent inside the archive"
}

Write-Host ("[unpack] done. Now run: run.bat offline   (or: ./run.sh offline)")
