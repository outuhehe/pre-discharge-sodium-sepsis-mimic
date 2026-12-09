# ================================================================
# check_ascii.ps1 - gate on non-ASCII content in code, build files and docs
#
#   powershell -ExecutionPolicy Bypass -File env\check_ascii.ps1
#
# Two tiers, because the two kinds of file tolerate different characters:
#   strict  .R .r .py .sql .sh .bat .ps1 .yml .yaml .csv
#           any byte above 127 fails. Comments, console strings and labels are
#           written in English with ASCII punctuation.
#   docs    .md
#           fails only on Chinese characters, full-width punctuation, em dashes,
#           ellipsis characters and curly quotes. Latin accents in author names,
#           Greek letters and comparison signs such as >= are allowed, because
#           removing them would corrupt a reference or a formula.
#
# Skipped on purpose: out\ and fig\ (captured console output and rendered
# figures), ms\ (manuscripts and the Chinese ledger, which are deliverables
# rather than code) and env\rlib (third-party package sources with their own
# non-ASCII documentation).
# Exit code 0 = gate passed, 1 = at least one file violates its tier.
# ================================================================
param([string]$Root = "")
$ErrorActionPreference = "Stop"

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = if ($Root) { $Root } else { Split-Path -Parent $here }

$strictExt = @(".R", ".r", ".py", ".sql", ".sh", ".bat", ".ps1", ".yml", ".yaml", ".csv")
$docExt = @(".md")
$skipDirs = @("out", "fig", "ms", ".git", "env\rlib")

# characters a documentation file may not contain
$docForbidden = @(0x2014, 0x2026, 0x2018, 0x2019, 0x201C, 0x201D)

function Test-DocOffence([string]$line) {
  foreach ($ch in $line.ToCharArray()) {
    $c = [int]$ch
    if ($c -le 127) { continue }
    if ($c -ge 0x4E00 -and $c -le 0x9FFF) { return $true }
    if ($c -ge 0x3000 -and $c -le 0x303F) { return $true }
    if ($c -ge 0xFF00 -and $c -le 0xFFEF) { return $true }
    if ($docForbidden -contains $c) { return $true }
  }
  return $false
}

$files = Get-ChildItem -LiteralPath $root -Recurse -File |
  Where-Object {
    ($strictExt -contains $_.Extension) -or ($docExt -contains $_.Extension)
  } |
  Where-Object {
    $rel = $_.FullName.Substring($root.Length).TrimStart("\")
    $skip = $false
    foreach ($d in $skipDirs) {
      if ($rel -like "$d\*") { $skip = $true }
    }
    -not $skip
  }

$bad = @()
$strictCount = 0
$docCount = 0
foreach ($f in $files) {
  $rel = $f.FullName.Substring($root.Length).TrimStart("\")
  if ($strictExt -contains $f.Extension) {
    $strictCount++
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $n = 0
    foreach ($b in $bytes) { if ($b -gt 127) { $n++ } }
    if ($n -gt 0) { $bad += [pscustomobject]@{ file = $rel; tier = "strict"; hits = $n } }
  } else {
    $docCount++
    $hits = 0
    foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
      if (Test-DocOffence $line) { $hits++ }
    }
    if ($hits -gt 0) { $bad += [pscustomobject]@{ file = $rel; tier = "docs"; hits = $hits } }
  }
}

Write-Host ("[ascii] strict files: " + $strictCount + ", doc files: " + $docCount)
if ($bad.Count -eq 0) {
  Write-Host "[ascii] PASS, no Chinese characters and no full-width punctuation"
  exit 0
}
$bad | Sort-Object -Property hits -Descending | Format-Table -AutoSize
Write-Host ("[ascii] FAIL, " + $bad.Count + " file(s) violate their tier")
exit 1
