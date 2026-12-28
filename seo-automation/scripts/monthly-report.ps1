# X3V Monthly SEO Executive Report.
# Runs a fresh technical audit (+ Search Console/GA4 report when credentials are
# configured), then writes an executive summary to reports/monthly/monthly-YYYY-MM.{md,json}.
# The monthly GitHub Actions workflow (seo-monthly-report.yml) runs this on the 1st of
# each month, commits the report back for trend tracking, uploads it as an artifact,
# and emails it to the configured recipient when mail secrets are set.
param([int]$Days = 28)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$domain = $cfg.domain.TrimEnd('/')
$now = Get-Date

# Reporting period: run on the 1st-3rd => report the completed previous month;
# run later in the month => month-to-date for the current month.
if ($now.Day -le 3) { $period = $now.AddMonths(-1); $periodLabel = 'full month' }
else { $period = $now; $periodLabel = 'month-to-date' }
$periodKey = $period.ToString('yyyy-MM')
$periodName = $period.ToString('MMMM yyyy')

$monthlyDir = Join-Path $script:ReportsDir 'monthly'
if (-not (Test-Path $monthlyDir)) { New-Item -ItemType Directory -Path $monthlyDir -Force | Out-Null }

# 1) Fresh technical audit (subprocess so an exit code can never kill this script)
$sh = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell' }
& $sh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'audit.ps1') -NoFail | Out-Null
$auditJson = Get-ChildItem (Join-Path $script:ReportsDir 'audit-*.json') -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
$audit = if ($auditJson) { Get-Content $auditJson.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }

# 2) Search Console / GA4 (graceful "not configured" report when no credentials)
& $sh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'gsc-report.ps1') -Days $Days | Out-Null
$gscJson = Get-ChildItem (Join-Path $script:ReportsDir 'gsc-*.json') -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
$gsc = if ($gscJson) { try { Get-Content $gscJson.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $null } } else { $null }
$gscConfigured = $false; $gscClicks = 0; $gscImpressions = 0; $topQueries = @(); $topPages = @()
if ($gsc -and $gsc.byQuery) {
    $gscConfigured = $true
    foreach ($r in @($gsc.byQuery.rows)) { $gscClicks += [int]$r.clicks; $gscImpressions += [int]$r.impressions }
    $topQueries = @($gsc.byQuery.rows | Select-Object -First 10)
    if ($gsc.byPage) { $topPages = @($gsc.byPage.rows | Select-Object -First 10) }
}

# 3) On-page fix recommendations (dry-run = read-only)
$fixLines = @()
try { $fixLines = @(& $sh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'fix.ps1') 2>&1) } catch { $fixLines = @("(fix dry-run unavailable: $($_.Exception.Message))") }
$fixChanges = @($fixLines | Where-Object { $_ -match '^\s*-\s' })

# 4) Content pipeline (topics.json) + sitemap size
$topics = @()
$topicsPath = Join-Path $script:SeoAutomationRoot 'topics.json'
if (Test-Path $topicsPath) { $topics = @((Get-Content $topicsPath -Raw -Encoding UTF8 | ConvertFrom-Json).topics) }
$published = @($topics | Where-Object { $_.status -eq 'published' })
$publishedThisPeriod = @($published | Where-Object { $_.date -like "$periodKey-*" })
$queued = @($topics | Where-Object { $_.status -eq 'queued' })
$sitemapPath = Join-Path $script:SiteRoot 'sitemap.xml'
$sitemapUrls = 0
if (Test-Path $sitemapPath) { $sitemapUrls = [regex]::Matches((Read-FileUtf8 $sitemapPath), '<loc>').Count }

# 5) Previous month comparison (JSON committed back by the monthly workflow)
$prevKey = $period.AddMonths(-1).ToString('yyyy-MM')
$prevJson = Join-Path $monthlyDir "monthly-$prevKey.json"
$prev = if (Test-Path $prevJson) { try { Get-Content $prevJson -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $null } } else { $null }
function Fmt-Delta([int]$Cur, $PrevVal) {
    if ($null -eq $PrevVal) { return '' }
    $d = $Cur - [int]$PrevVal
    if ($d -gt 0) { return " (was $PrevVal, +$d)" }
    if ($d -lt 0) { return " (was $PrevVal, $d)" }
    return " (unchanged vs $PrevVal)"
}

# 6) Verdict + action items (executive view)
$crit = if ($audit) { [int]$audit.critical } else { -1 }
$warn = if ($audit) { [int]$audit.warnings } else { -1 }
$actions = New-Object System.Collections.Generic.List[string]
if ($crit -gt 0) { $actions.Add("Fix $crit CRITICAL technical issue(s) listed below before next month — these block clean indexing/UX.") }
elseif ($crit -eq 0) { $actions.Add("Technical health is clean — maintain weekly audits and fix warnings as they appear.") }
if ($warn -gt 0) { $actions.Add("Clear $warn warning(s) (titles, descriptions, schema, image alt text) to protect click-through rate.") }
if (-not $gscConfigured) { $actions.Add("ACTION REQUIRED (one-time): configure GOOGLE_SERVICE_ACCOUNT_JSON + verify the GSC property, so monthly reports include real clicks/impressions/CTR/position. See seo-automation/README.md 'Google credentials'.") }
if (-not $cfg.ga4.measurementId) { $actions.Add("Set ga4.measurementId in config.json to enable traffic/conversion tracking in reports.") }
if ($cfg.reporting -and -not $cfg.reporting.sendEmail) { $actions.Add("Email delivery is OFF: set reporting.sendEmail=true (+ GitHub mail secrets/vars) to receive this report by email every month-end. Until then it is committed to the repo and uploaded as a workflow artifact.") }
if ($queued.Count -gt 0) { $actions.Add("Publish next queued article(s) — $($queued.Count) topic(s) in queue, next: '$($queued[0].topic)'.") }
else { $actions.Add("Topic queue is empty — add new target keywords/topics to topics.json (Calicut-led terms first).") }
if ($fixChanges.Count -gt 0) { $actions.Add("Apply pending on-page fixes: run fix.ps1 -Apply, review the diff, commit and deploy.") }

$recipient = ''
if ($cfg.reporting -and $cfg.reporting.recipientEmail) { $recipient = $cfg.reporting.recipientEmail }
$verdict = if ($crit -eq 0) { 'HEALTHY - no critical technical issues' } elseif ($crit -gt 0) { 'NEEDS ATTENTION - critical issues open' } else { 'Audit data unavailable this run' }

$md = "# X3V SEO Executive Report - $periodName`n`n"
$md += "Period: $periodKey ($periodLabel) | Generated: $($now.ToString('yyyy-MM-dd HH:mm')) | Domain: $domain`n"
if ($recipient) { $md += "Prepared for: $recipient`n" }
$md += "`n## Executive summary`n`n**Technical status: $verdict.** " +
      "$sitemapUrls URLs in sitemap, $($published.Count) articles published to date ($($publishedThisPeriod.Count) this period), $($queued.Count) topics queued. " +
      $(if ($gscConfigured) { "Search Console (last $Days days): $gscClicks clicks, $gscImpressions impressions." } else { "Search performance data is pending Google credentials setup (see Action items)." }) + "`n"

$md += "`n## KPI snapshot`n`n| Metric | Value |`n|---|---|`n"
$md += "| Sitemap URLs | $sitemapUrls |`n"
$md += "| Pages audited | $(if ($audit) { $audit.pagesAudited } else { 'n/a' }) |`n"
$md += "| Critical issues | $crit$(if ($prev) { Fmt-Delta $crit $prev.critical } else { '' }) |`n"
$md += "| Warnings | $warn$(if ($prev) { Fmt-Delta $warn $prev.warnings } else { '' }) |`n"
$md += "| Articles published (total) | $($published.Count) |`n"
$md += "| Articles published (this period) | $($publishedThisPeriod.Count) |`n"
$md += "| Topics queued | $($queued.Count) |`n"
if ($gscConfigured) {
    $md += "| GSC clicks (last $Days days) | $gscClicks$(if ($prev) { Fmt-Delta $gscClicks $prev.gscClicks } else { '' }) |`n"
    $md += "| GSC impressions (last $Days days) | $gscImpressions$(if ($prev) { Fmt-Delta $gscImpressions $prev.gscImpressions } else { '' }) |`n"
}
$md += "`n## Technical SEO health`n`n"
if ($audit) {
    $issueLines = @($audit.issues)
    if ($issueLines.Count -eq 0) { $md += "Full audit passes: 0 critical, 0 warnings across $($audit.pagesAudited) pages (titles, descriptions, canonicals, H1s, schema, OG/Twitter tags, internal links, sitemap coverage).`n" }
    else {
        foreach ($i in $issueLines) { $md += "- **$($i.level)** [$($i.check)] $($i.page) - $($i.detail)`n" }
    }
} else { $md += "Audit report not generated this run - see workflow logs.`n" }
if ($fixChanges.Count -gt 0) {
    $md += "`n### Pending on-page fixes (dry-run)`n"
    foreach ($f in $fixChanges) { $md += "-$($f -replace '^\s*-\s*',' ')`n" }
} else { $md += "`nOn-page canonical/OG/contact checks: nothing pending.`n" }

$md += "`n## Search performance (Google Search Console / GA4)`n`n"
if ($gscConfigured) {
    $md += "Last $Days days - clicks: **$gscClicks**, impressions: **$gscImpressions**. Top queries:`n"
    if ($topQueries.Count -gt 0) { foreach ($q in $topQueries) { $md += "- $($q.keys[0]) - clicks $($q.clicks), impressions $($q.impressions), CTR $([Math]::Round([double]$q.ctr * 100, 1))%, avg position $([Math]::Round([double]$q.position, 1))`n" } }
    else { $md += "- No query data yet (new property or no impressions in range).`n" }
    $md += "`nTop pages:`n"
    if ($topPages.Count -gt 0) { foreach ($p in $topPages) { $md += "- $($p.keys[0]) - clicks $($p.clicks), impressions $($p.impressions)`n" } }
    else { $md += "- No page data yet.`n" }
} else {
    $md += "Not configured yet - no clicks/impressions/CTR/position data in this report. One-time setup: create a Google service account, enable Search Console API, add its email to the GSC property, and store the JSON key as the `GOOGLE_SERVICE_ACCOUNT_JSON` GitHub secret (details in `seo-automation/README.md`). The rest of this report works without it.`n"
}

$md += "`n## Content published`n`n"
if ($publishedThisPeriod.Count -gt 0) {
    foreach ($a in $publishedThisPeriod) { $md += "- [$($a.date)] $($a.topic) (``/blog/$($a.slug)/``)`n" }
} else { $md += "No articles published in this period. Latest published: $(if ($published.Count -gt 0) { ($published | Sort-Object date -Descending | Select-Object -First 1).topic } else { 'none yet' }).`n" }
$md += "`nNext in queue:`n"
if ($queued.Count -gt 0) { foreach ($t in ($queued | Select-Object -First 3)) { $md += "- $($t.topic) [keyword: $($t.keyword)]`n" } }
else { $md += "- Queue empty - add topics to `seo-automation/topics.json`.`n" }

$md += "`n## Indexing`n`n"
$md += "- Sitemap: $domain/sitemap.xml ($sitemapUrls URLs), advertised in robots.txt.`n"
$md += "- Publishing pipeline pings IndexNow and (when credentials exist) submits the sitemap via the Search Console API on every publish.`n"
$md += "- Weekly technical audit: Mondays 03:00 UTC. AI articles: Mondays + Thursdays (when OPENAI_API_KEY secret is set).`n"

$md += "`n## Action items for next period`n`n"
$i = 1
foreach ($a in $actions) { $md += "$i. $a`n"; $i++ }

$md += "`n## Automation status`n`n"
$md += "- Weekly audit (`seo-audit.yml`): ON`n"
$md += "- Article publishing (`seo-publish.yml`): $(if ($env:OPENAI_API_KEY) { 'key detected in this environment' } else { 'runs; AI generation needs OPENAI_API_KEY secret in GitHub' })`n"
$md += "- Monthly executive report + email (`seo-monthly-report.yml`): $(if ($cfg.reporting -and $cfg.reporting.sendEmail) { 'email ON' } else { 'report generated + committed; email pending configuration (see Action items)' })`n"
$md += "`nGenerated by seo-automation/scripts/monthly-report.ps1 - X3V SEO automation.`n"

$meta = [PSCustomObject][ordered]@{
    period = $periodKey; periodLabel = $periodLabel; generated = $now.ToString('o'); domain = $domain
    sitemapUrls = [int]$sitemapUrls; pagesAudited = if ($audit) { [int]$audit.pagesAudited } else { $null }
    critical = if ($audit) { [int]$audit.critical } else { $null }
    warnings = if ($audit) { [int]$audit.warnings } else { $null }
    articlesPublishedTotal = [int]$published.Count; articlesPublishedPeriod = [int]$publishedThisPeriod.Count
    topicsQueued = [int]$queued.Count
    gscConfigured = [bool]$gscConfigured; gscClicks = [int]$gscClicks; gscImpressions = [int]$gscImpressions
    pendingFixes = [int]$fixChanges.Count; actions = @($actions)
}
$mdPath = Join-Path $monthlyDir "monthly-$periodKey.md"
$jsonPath = Join-Path $monthlyDir "monthly-$periodKey.json"
Write-Utf8NoBom $mdPath $md
Write-Utf8NoBom $jsonPath ($meta | ConvertTo-Json -Depth 4)
Write-Output $md
Write-Output "Reports: $mdPath ; $jsonPath"
