# Master orchestrator. Examples:
#   powershell -ExecutionPolicy Bypass -File run-all.ps1 -Fix
#   powershell -ExecutionPolicy Bypass -File run-all.ps1 -Fix -NewArticle -Publish
#   powershell -ExecutionPolicy Bypass -File run-all.ps1 -GscReport
param(
    [switch]$Fix,
    [switch]$NewArticle,
    [switch]$Publish,
    [switch]$Push,
    [switch]$GscReport,
    [switch]$MonthlyReport
)
$here = $PSScriptRoot
if ($Fix) { Write-Output '=== FIX ==='; & (Join-Path $here 'fix.ps1') -Apply }
Write-Output '=== SITEMAP ==='
& (Join-Path $here 'update-sitemap.ps1')
Write-Output '=== AUDIT ==='
& (Join-Path $here 'audit.ps1') -NoFail
if ($NewArticle) { Write-Output '=== NEW ARTICLE ==='; & (Join-Path $here 'new-article.ps1') -FromQueue }
if ($Publish) { Write-Output '=== PUBLISH ==='; & (Join-Path $here 'publish.ps1') -Push:$Push }
if ($GscReport) { Write-Output '=== GSC REPORT ==='; & (Join-Path $here 'gsc-report.ps1') }
if ($MonthlyReport) { Write-Output '=== MONTHLY EXECUTIVE REPORT ==='; & (Join-Path $here 'monthly-report.ps1') }
Write-Output 'Done. Reports are in seo-automation/reports/'
