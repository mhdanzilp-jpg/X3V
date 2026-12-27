# Search Console (+ GA4) performance report. Needs seo-automation/credentials.json
# (service account with access to the GSC property and, optionally, GA4 property).
# Without credentials it writes setup instructions and exits cleanly.
# Note: service-account JWT signing needs PowerShell 7+ (GitHub Actions provides it).
param([int]$Days = 28)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$credPath = Join-Path $script:SiteRoot $cfg.gsc.credentialsFile
$stamp = Get-Date -Format 'yyyyMMdd'
$end = Get-Date -Format 'yyyy-MM-dd'
$start = (Get-Date).AddDays(-$Days).ToString('yyyy-MM-dd')

if (-not (Test-Path $credPath)) {
    $md = @"
# Google Search Console report - not configured yet

No credentials file found at ``$($cfg.gsc.credentialsFile)``. To enable automated reports:

1. Google Cloud Console: create/select a project, enable **Google Search Console API** and **Google Analytics Data API**.
2. Create a **service account**, add a JSON key, save it as ``seo-automation/credentials.json`` (git-ignored, never commit it).
3. In Search Console (property $($cfg.gsc.siteUrl)): Settings -> Users and permissions -> Add the service-account email as a **Restricted** user.
4. (Optional, for GA4) In GA4: Admin -> Property access management -> add the same email as Viewer, and set ``ga4.propertyId`` in config.json (format ``properties/123456789``).
5. Re-run: ``powershell -ExecutionPolicy Bypass -File seo-automation/scripts/gsc-report.ps1``

Until then the audit/sitemap/publish pipeline works fully without API access.
"@
    $p = Write-Report "gsc-$stamp.md" $md
    Write-Output "No credentials.json - wrote setup instructions to $p"
    exit 0
}

try {
    $token = Get-GoogleAccessToken $credPath @('https://www.googleapis.com/auth/webmasters', 'https://www.googleapis.com/auth/analytics.readonly')
} catch {
    Write-Output "ERROR getting Google access token: $($_.Exception.Message)"
    Write-Output 'Hint: this needs PowerShell 7 (pwsh) - on Windows, run via GitHub Actions or install pwsh.'
    exit 1
}
$hdr = @{ Authorization = "Bearer $token" }
$siteEnc = [uri]::EscapeDataString($cfg.gsc.siteUrl)
$domain = $cfg.domain.TrimEnd('/')

function Query-Gsc([string[]]$Dims) {
    $body = @{ startDate = $start; endDate = $end; dimensions = $Dims; rowLimit = 25 } | ConvertTo-Json
    return Invoke-RestMethod -Method Post -Uri "https://www.googleapis.com/webmasters/v3/sites/$siteEnc/searchAnalytics/query" -Headers $hdr -ContentType 'application/json' -Body $body -TimeoutSec 60
}

$byQuery = Query-Gsc @('query')
$byPage  = Query-Gsc @('page')
$sitemaps = $null
try { $sitemaps = Invoke-RestMethod -Method Get -Uri "https://www.googleapis.com/webmasters/v3/sites/$siteEnc/sitemaps" -Headers $hdr -TimeoutSec 60 } catch { Write-Output "WARN: sitemap list failed: $($_.Exception.Message)" }

$gaRows = $null
if ($cfg.ga4.propertyId) {
    try {
        $gbody = @{ dateRanges = @(@{ startDate = $start; endDate = $end })
                    dimensions = @(@{ name = 'date' })
                    metrics = @(@{ name = 'sessions' }, @{ name = 'totalUsers' }, @{ name = 'newUsers' }, @{ name = 'conversions' }) } | ConvertTo-Json -Depth 5
        $ga = Invoke-RestMethod -Method Post -Uri "https://analyticsdata.googleapis.com/v1beta/$($cfg.ga4.propertyId):runReport" -Headers $hdr -ContentType 'application/json' -Body $gbody -TimeoutSec 60
        $gaRows = $ga.rows
    } catch { Write-Output "WARN: GA4 report failed (check ga4.propertyId + service-account access): $($_.Exception.Message)" }
}

$md = "# X3V Search Performance - $start to $end`n`nProperty: $($cfg.gsc.siteUrl)`n"
$md += "`n## Top queries`n"
if ($byQuery.rows) { foreach ($r in $byQuery.rows) { $md += "- $($r.keys[0]) - clicks $($r.clicks), impressions $($r.impressions), CTR $([Math]::Round($r.ctr * 100, 1))%, position $([Math]::Round($r.position, 1))`n" } } else { $md += "- No data yet (new property / no impressions in range)`n" }
$md += "`n## Top pages`n"
if ($byPage.rows) { foreach ($r in $byPage.rows) { $md += "- $($r.keys[0]) - clicks $($r.clicks), impressions $($r.impressions), CTR $([Math]::Round($r.ctr * 100, 1))%, position $([Math]::Round($r.position, 1))`n" } } else { $md += "- No data yet`n" }
$md += "`n## Sitemaps`n"
if ($sitemaps.sitemap) { foreach ($s in $sitemaps.sitemap) { $md += "- $($s.path) - last submitted $($s.lastSubmitted), indexed $($s.contents.web.indexed) / submitted $($s.contents.web.submitted)`n" } } else { $md += "- None submitted yet (robots.txt advertises $domain/sitemap.xml)`n" }
if ($gaRows) {
    $md += "`n## GA4 daily (sessions / users / new users / conversions)`n"
    foreach ($r in $gaRows) { $md += "- $($r.dimensionValues[0].value): $($r.metricValues[0].value) / $($r.metricValues[1].value) / $($r.metricValues[2].value) / $($r.metricValues[3].value)`n" }
}
$mdPath = Write-Report "gsc-$stamp.md" $md
$jsonPath = Write-Report "gsc-$stamp.json" (@{ start = $start; end = $end; byQuery = $byQuery; byPage = $byPage; sitemaps = $sitemaps; gaRows = $gaRows } | ConvertTo-Json -Depth 8)
Write-Output $md
Write-Output "Reports: $mdPath ; $jsonPath"
