# Downloads the latest results for a branch into %TEMP%\flex-shots and opens the folder.
param([string]$Branch = (git branch --show-current), [switch]$Project)
$ErrorActionPreference = "Stop"
$dest = Join-Path $env:TEMP "flex-shots"
$zip = "$dest.zip"
git fetch origin "ci-results/$Branch"
if ($LASTEXITCODE -ne 0) { throw "No results yet for $Branch" }
git -c core.autocrlf=false archive --format=zip -o $zip FETCH_HEAD
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
Expand-Archive $zip $dest
if ($Project) {
  if (Test-Path FLEX.xcodeproj) { Remove-Item FLEX.xcodeproj -Recurse -Force }
  Copy-Item (Join-Path $dest "FLEX.xcodeproj") . -Recurse
}
Invoke-Item $dest
