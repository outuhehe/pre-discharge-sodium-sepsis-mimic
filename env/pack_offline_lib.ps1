# ================================================================
# pack_offline_lib.ps1 - snapshot the locked R library into env\rlib
#                        and zip it to env\rlib.zip
#
#   powershell -ExecutionPolicy Bypass -File env\pack_offline_lib.ps1
#
# Reads env\package_versions.csv (119 packages, the same set as env\renv.lock),
# copies each installed package into env\rlib, writes env\rlib\MANIFEST.csv, and
# compresses the folder. The zip can then travel with the package and be unpacked
# on a machine that has R 4.6.1 but no internet access.
# ================================================================
param(
  [string]$OutDir = "",
  [switch]$NoZip
)
$ErrorActionPreference = "Stop"

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$proj = Split-Path -Parent $here
$lockCsv = Join-Path $here "package_versions.csv"
if (-not (Test-Path $lockCsv)) { throw "package_versions.csv not found next to this script" }

$rows = Import-Csv $lockCsv
Write-Host ("[pack] packages in the lock: " + $rows.Count)

# library search path: user library of any R 4.x, then the R 4.6.1 system library
$libs = @()
if ($env:R_LIBS_USER) { $libs += $env:R_LIBS_USER }
$userRoot = Join-Path $env:LOCALAPPDATA "R\win-library"
if (Test-Path $userRoot) {
  Get-ChildItem $userRoot -Directory | Sort-Object Name -Descending | ForEach-Object { $libs += $_.FullName }
}
$sysLib = Join-Path $env:ProgramFiles "R\R-4.6.1\library"
if (Test-Path $sysLib) { $libs += $sysLib }

$dest = if ($OutDir) { $OutDir } else { Join-Path $here "rlib" }
if (Test-Path $dest) {
  Write-Host ("[pack] removing the previous snapshot at " + $dest)
  Remove-Item $dest -Recurse -Force
}
New-Item -ItemType Directory -Path $dest | Out-Null

$manifest = @()
$missing = @()
foreach ($r in $rows) {
  $pkg = $r.package
  $src = $null
  foreach ($l in $libs) {
    $cand = Join-Path $l $pkg
    if (Test-Path $cand) { $src = $cand; break }
  }
  if ($src) {
    Copy-Item $src (Join-Path $dest $pkg) -Recurse -Force
    $manifest += [pscustomobject]@{ package = $pkg; version = $r.version; source = $src }
  } else {
    $missing += $pkg
  }
}
$manifest | Export-Csv (Join-Path $dest "MANIFEST.csv") -NoTypeInformation -Encoding UTF8

Write-Host ("[pack] copied: " + $manifest.Count + " / " + $rows.Count)
if ($missing.Count -gt 0) {
  Write-Host ("[pack][warn] not found in any library: " + ($missing -join ", "))
  exit 1
}

if (-not $NoZip) {
  $zip = Join-Path $here "rlib.zip"
  if (Test-Path $zip) { Remove-Item $zip -Force }
  Compress-Archive -Path $dest -DestinationPath $zip -CompressionLevel Optimal
  $mb = [math]::Round((Get-Item $zip).Length / 1MB, 1)
  Write-Host ("[pack] archive: " + $zip + " (" + $mb + " MB)")
}
Write-Host "[pack] done. On the target machine run: env\unpack_offline_lib.ps1"
