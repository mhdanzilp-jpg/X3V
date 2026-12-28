# Regenerate sitemap.xml from the actual pages on disk + align robots.txt sitemap line.
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$domain = $cfg.domain.TrimEnd('/')

function Get-PriorityFreq([string]$Url) {
    if ($Url -eq '/') { return @('1.0', 'weekly') }
    if ($Url -eq '/services/') { return @('0.9', 'monthly') }
    if ($Url -eq '/blog/') { return @('0.8', 'weekly') }
    if ($Url -match '^/blog/[^/]+/$') { return @('0.7', 'monthly') }
    if ($Url -eq '/contact/') { return @('0.7', 'monthly') }
    if ($Url -eq '/work/') { return @('0.7', 'monthly') }
    if ($Url -match '^/work/[^/]+/$') { return @('0.6', 'monthly') }
    return @('0.8', 'monthly')
}

# Existing sitemap lastmod values, kept as fallback for pages that have no git
# history yet (brand-new uncommitted page / non-git copy). Keeps regeneration
# stable instead of bumping dates on every run.
$existingLastMod = @{}
$sitemapPathEarly = Join-Path $script:SiteRoot 'sitemap.xml'
if (Test-Path $sitemapPathEarly) {
    $sx = Read-FileUtf8 $sitemapPathEarly
    foreach ($m in [regex]::Matches($sx, '<loc>(.*?)</loc><lastmod>(.*?)</lastmod>')) {
        $existingLastMod[$m.Groups[1].Value] = $m.Groups[2].Value
    }
}

$pages = Get-SitePages | Where-Object { -not $_.Is404 }
$urls = @()
foreach ($p in $pages) {
    $pf = Get-PriorityFreq $p.UrlPath
    $loc = $domain + $p.UrlPath
    # lastmod resolution: git commit date (deterministic, CI-safe) ->
    # existing sitemap value -> file time (only for genuinely new pages).
    $gitDate = Get-GitLastModDate $p.RelPath
    if ($gitDate) { $lastmod = $gitDate.ToString('yyyy-MM-dd') }
    elseif ($existingLastMod.ContainsKey($loc)) { $lastmod = $existingLastMod[$loc] }
    else { $lastmod = $p.LastMod.ToString('yyyy-MM-dd') }
    $urls += "  <url><loc>$loc</loc><lastmod>$lastmod</lastmod><changefreq>$($pf[1])</changefreq><priority>$($pf[0])</priority></url>"
}
$xml = "<?xml version=`"1.0`" encoding=`"UTF-8`"?>`n<urlset xmlns=`"http://www.sitemaps.org/schemas/sitemap/0.9`">`n" + ($urls -join "`n") + "`n</urlset>`n"
$sitemapPath = Join-Path $script:SiteRoot 'sitemap.xml'
Write-Utf8NoBom $sitemapPath $xml

# Align robots.txt sitemap line (preserve other lines)
$robotsPath = Join-Path $script:SiteRoot 'robots.txt'
$want = "Sitemap: $domain/sitemap.xml"
if (Test-Path $robotsPath) {
    $rb = Read-FileUtf8 $robotsPath
    if ($rb -match '(?m)^Sitemap:.*$') { $rb = [regex]::Replace($rb, '(?m)^Sitemap:.*$', $want) }
    else { $rb = $rb.TrimEnd() + "`n`n$want`n" }
    Write-Utf8NoBom $robotsPath $rb
} else {
    Write-Utf8NoBom $robotsPath "User-agent: *`nAllow: /`n`n$want`n"
}
Write-Output "sitemap.xml regenerated: $($pages.Count) URLs -> $sitemapPath"
