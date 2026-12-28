# Downloads the latest screenshots for a branch to results\screenshots\MMDDYYYY_HHMM
# and opens the folder. The name is when they were taken, in local 24-hour time.
param([string]$Branch = (git branch --show-current), [switch]$Project)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot)
git fetch -q origin "ci-results/$Branch"
if ($LASTEXITCODE -ne 0) { throw "No results yet for $Branch" }
$taken = git log -1 --format=%cd --date=format-local:%m%d%Y_%H%M FETCH_HEAD
$dest = Join-Path (Get-Location) "results\screenshots\$taken"
$temp = Join-Path $env:TEMP "flex-shots"
if (Test-Path $temp) { Remove-Item $temp -Recurse -Force }
git -c core.autocrlf=false archive --format=zip -o "$temp.zip" FETCH_HEAD
Expand-Archive "$temp.zip" $temp -Force
New-Item -ItemType Directory -Force "$dest\report" | Out-Null
if (Test-Path "$temp\screenshots") { Copy-Item "$temp\screenshots\*.png" $dest -Force }
Get-ChildItem $temp -Exclude screenshots, FLEX.xcodeproj | Copy-Item -Destination "$dest\report" -Recurse -Force
if ($Project) {
  if (Test-Path FLEX.xcodeproj) { Remove-Item FLEX.xcodeproj -Recurse -Force }
  Copy-Item "$temp\FLEX.xcodeproj" . -Recurse
}
Write-Output "Saved to $dest"
Invoke-Item $dest
