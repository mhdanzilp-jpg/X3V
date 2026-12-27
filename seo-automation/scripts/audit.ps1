# X3V technical SEO audit. Usage: pwsh -File audit.ps1 [-NoFail]
param([switch]$NoFail)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$domain = $cfg.domain.TrimEnd('/')
$issues = New-Object System.Collections.Generic.List[object]
function Add-Issue([string]$Page, [string]$Level, [string]$Check, [string]$Detail) {
    $issues.Add([PSCustomObject]@{ Page = $Page; Level = $Level; Check = $Check; Detail = $Detail })
}
$pages = Get-SitePages
$titles = @{}; $descs = @{}

# sitemap coverage sets
$sitemapPath = Join-Path $script:SiteRoot 'sitemap.xml'
$sitemapUrls = @()
if (Test-Path $sitemapPath) {
    $sx = Read-FileUtf8 $sitemapPath
    $sitemapUrls = [regex]::Matches($sx, '<loc>(.*?)</loc>') | ForEach-Object { $_.Groups[1].Value }
} else { Add-Issue '(site)' 'CRITICAL' 'sitemap-exists' 'sitemap.xml missing at site root' }

# Redirect sources from vercel.json count as resolved targets, not broken links
$redirectSources = @()
$vercelJsonPath = Join-Path $script:SiteRoot 'vercel.json'
if (Test-Path $vercelJsonPath) {
    try {
        $vj = Get-Content $vercelJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($r in @($vj.redirects)) { if ($r.source) { $redirectSources += $r.source.TrimEnd('/') } }
    } catch { Add-Issue '(site)' 'WARN' 'vercel-json' "Could not parse vercel.json: $($_.Exception.Message)" }
}

$robotsPath = Join-Path $script:SiteRoot 'robots.txt'
if (-not (Test-Path $robotsPath)) {
    Add-Issue '(site)' 'CRITICAL' 'robots-exists' 'robots.txt missing'
} else {
    $rb = Read-FileUtf8 $robotsPath
    if ($rb -notmatch [regex]::Escape("Sitemap: $domain/sitemap.xml")) {
        Add-Issue '(site)' 'CRITICAL' 'robots-sitemap' "robots.txt must contain: Sitemap: $domain/sitemap.xml"
    }
}

# GSC verification meta on homepage (when a token is configured)
if ($cfg.gsc.verificationToken) {
    $homePage = $pages | Where-Object { $_.UrlPath -eq '/' } | Select-Object -First 1
    if ($homePage) {
        $ht = Read-FileUtf8 $homePage.FullPath
        if ($ht -notmatch 'name="google-site-verification"') {
            Add-Issue '(homepage)' 'WARN' 'gsc-verification' 'google-site-verification meta missing on homepage (run fix.ps1 -Apply, deploy, then VERIFY in GSC)'
        } elseif ($ht -notmatch [regex]::Escape($cfg.gsc.verificationToken)) {
            Add-Issue '(homepage)' 'WARN' 'gsc-verification' 'google-site-verification token on homepage differs from config.json token'
        }
    }
}

foreach ($p in $pages) {
    $txt = Read-FileUtf8 $p.FullPath
    $rel = $p.RelPath
    $expectedUrl = $domain + $p.UrlPath

    # Title
    $title = $null
    if ($txt -match '(?s)<title>(.*?)</title>') { $title = ($Matches[1] -replace '\s+', ' ').Trim() }
    if ([string]::IsNullOrWhiteSpace($title)) { Add-Issue $rel 'CRITICAL' 'title' 'Missing <title>' }
    else {
        if ($titles.ContainsKey($title)) { Add-Issue $rel 'WARN' 'duplicate-title' "Duplicate of $($titles[$title])" } else { $titles[$title] = $rel }
        if ($title.Length -gt 65) { Add-Issue $rel 'WARN' 'title-length' "Title is $($title.Length) chars (aim <=65): $title" }
    }

    # Meta description
    $desc = $null
    if ($txt -match '(?s)<meta name="description" content="(.*?)"') { $desc = $Matches[1] }
    if ([string]::IsNullOrWhiteSpace($desc)) { Add-Issue $rel 'CRITICAL' 'meta-description' 'Missing meta description' }
    else {
        if ($descs.ContainsKey($desc)) { Add-Issue $rel 'WARN' 'duplicate-description' "Duplicate of $($descs[$desc])" } else { $descs[$desc] = $rel }
        if ($desc.Length -lt 70 -or $desc.Length -gt 170) { Add-Issue $rel 'WARN' 'description-length' "Description is $($desc.Length) chars (aim 70-170)" }
    }

    # Canonical (404 page excluded - it should not be indexed)
    $canon = $null
    if ($txt -match 'rel="canonical" href="(.*?)"') { $canon = $Matches[1] }
    if (-not $p.Is404) {
        if ([string]::IsNullOrEmpty($canon)) { Add-Issue $rel 'CRITICAL' 'canonical' 'Missing canonical link' }
        elseif ($canon -ne $expectedUrl) { Add-Issue $rel 'CRITICAL' 'canonical' "Canonical is $canon, expected $expectedUrl" }
    }

    # H1 count
    $h1count = [regex]::Matches($txt, '<h1[\s>]').Count
    if ($h1count -ne 1) { Add-Issue $rel 'CRITICAL' 'h1-count' "Found $h1count <h1> elements (expected exactly 1)" }

    # GA4 wiring (only checked when a Measurement ID is configured)
    if ($cfg.ga4.measurementId -and $txt -notmatch 'googletagmanager\.com/gtag/js') {
        Add-Issue $rel 'WARN' 'ga4' "GA4 gtag missing (config measurementId=$($cfg.ga4.measurementId)); run fix.ps1 -Apply"
    }

    # Open Graph / Twitter (404 page excluded - it is not shared/indexed)
    if (-not $p.Is404) {
        if ($txt -notmatch 'property="og:title"') { Add-Issue $rel 'WARN' 'og-title' 'Missing og:title' }
        if ($txt -notmatch 'property="og:image"') { Add-Issue $rel 'WARN' 'og-image' 'Missing og:image' }
        if ($txt -notmatch 'name="twitter:card"') { Add-Issue $rel 'WARN' 'twitter-card' 'Missing twitter:card' }
    }

    # JSON-LD validity
    $lds = [regex]::Matches($txt, '(?s)<script type="application/ld\+json">(.*?)</script>')
    if ($lds.Count -eq 0 -and -not $p.Is404) { Add-Issue $rel 'WARN' 'schema' 'No JSON-LD structured data' }
    foreach ($ld in $lds) {
        try { $null = $ld.Groups[1].Value | ConvertFrom-Json }
        catch { Add-Issue $rel 'CRITICAL' 'schema-json' "Invalid JSON-LD: $($_.Exception.Message)" }
    }

    # Images alt
    $imgs = [regex]::Matches($txt, '<img[^>]+>')
    foreach ($im in $imgs) { if ($im.Value -notmatch 'alt=') { Add-Issue $rel 'WARN' 'img-alt' "Image without alt: $($im.Value.Substring(0, [Math]::Min(90, $im.Value.Length)))" } }

    # Placeholder contact details still present?
    if ($txt -match '90000 ?00000|hello@x3v\.studio') { Add-Issue $rel 'WARN' 'placeholder-contact' 'Placeholder phone/email still present in page' }
    if ($txt -match 'mailtox3v@gmail\.com') { Add-Issue $rel 'CRITICAL' 'email-typo' 'Broken email "mailtox3v@gmail.com" (missing colon after mailto)' }

    # Word count (thin content) - skip 404 and the blog listing page (short by design)
    if (-not $p.Is404 -and -not $p.IsBlogIndex) {
        $words = (($txt -replace '(?s)<script.*?</script>', ' ' -replace '<[^>]+>', ' ') -split '\s+' | Where-Object { $_ }).Count
        if ($words -lt 250) { Add-Issue $rel 'WARN' 'thin-content' "Only ~$words words of text" }
    }

    # Broken internal links / assets
    $links = [regex]::Matches($txt, '(?:href|src)="(/[^"]*)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
    foreach ($l in $links) {
        $pathOnly = ($l -split '#')[0]
        if ([string]::IsNullOrEmpty($pathOnly)) { continue }
        $target = Join-Path $script:SiteRoot $pathOnly.TrimStart('/')
        $isFile = $pathOnly -match '\.[a-z0-9]{2,5}$'
        $ok = $false
        if ($redirectSources -contains $pathOnly.TrimEnd('/')) { $ok = $true }
        elseif ($isFile) { $ok = Test-Path $target }
        else { $ok = (Test-Path $target) -or (Test-Path (Join-Path $target 'index.html')) }
        if (-not $ok) { Add-Issue $rel 'CRITICAL' 'broken-link' "Broken internal target: $l" }
    }

    # Sitemap coverage
    if (-not $p.Is404) {
        if ($sitemapUrls -notcontains $expectedUrl) { Add-Issue $rel 'CRITICAL' 'sitemap-coverage' "Page not in sitemap.xml: $expectedUrl" }
    }
}

# Sitemap URLs with no page
foreach ($u in $sitemapUrls) {
    $found = $false
    foreach ($p in $pages) { if (($domain + $p.UrlPath) -eq $u) { $found = $true; break } }
    if (-not $found) { Add-Issue '(sitemap)' 'CRITICAL' 'sitemap-stale-url' "Sitemap URL has no matching page: $u" }
}

$crit = @($issues | Where-Object { $_.Level -eq 'CRITICAL' }).Count
$warn = @($issues | Where-Object { $_.Level -eq 'WARN' }).Count
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$md = "# X3V SEO Audit - $(Get-Date -Format 'yyyy-MM-dd HH:mm')`n`nDomain: $domain | Pages audited: $($pages.Count) | Critical: $crit | Warnings: $warn`n"
foreach ($lv in @('CRITICAL', 'WARN')) {
    $md += "`n## $lv`n"
    $sel = @($issues | Where-Object { $_.Level -eq $lv })
    if ($sel.Count -eq 0) { $md += "- None`n" }
    foreach ($i in $sel) { $md += "- [$($i.Check)] $($i.Page) - $($i.Detail)`n" }
}
$jsonObj = [PSCustomObject][ordered]@{
    generated = (Get-Date -Format 'o'); domain = [string]$domain; pagesAudited = [int]$pages.Count
    critical = [int]$crit; warnings = [int]$warn
    issues = @($issues | ForEach-Object { [PSCustomObject]@{ page = [string]$_.Page; level = [string]$_.Level; check = [string]$_.Check; detail = [string]$_.Detail } })
}
$mdPath  = Write-Report "audit-$stamp.md" $md
$jsonPath = Write-Report "audit-$stamp.json" ($jsonObj | ConvertTo-Json -Depth 5)
Write-Output $md
Write-Output "Reports: $mdPath ; $jsonPath"
if ($crit -gt 0 -and -not $NoFail) { exit 1 }
