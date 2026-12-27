# Publish pipeline: regenerate sitemap, audit, notify IndexNow + Google (GSC sitemap submit
# when credentials exist), then commit/push with git when available (always available in GitHub Actions).
param(
    [switch]$Push,
    [string[]]$Urls,
    [string]$CommitMessage
)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$domain = $cfg.domain.TrimEnd('/')
if (-not $CommitMessage) { $CommitMessage = "SEO update $(Get-Date -Format 'yyyy-MM-dd HH:mm')" }

Write-Output '== 1/4 Regenerating sitemap =='
& (Join-Path $PSScriptRoot 'update-sitemap.ps1')

Write-Output '== 2/4 Auditing =='
& (Join-Path $PSScriptRoot 'audit.ps1') -NoFail

# URL list for indexers: homepage, blog index, newest article, extras
$publishUrls = New-Object System.Collections.Generic.List[string]
$publishUrls.Add("$domain/")
$blogRoot = Join-Path $script:SiteRoot $cfg.blogDir
if (Test-Path (Join-Path $blogRoot 'index.html')) { $publishUrls.Add("$domain/blog/") }
$articles = Get-ChildItem -Path $blogRoot -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
if ($articles) { $publishUrls.Add("$domain/blog/$($articles[0].Name)/") }
foreach ($u in @($Urls)) { if ($u) { $publishUrls.Add($u) } }

Write-Output '== 3/4 Notifying search engines =='
if ($cfg.indexNow.enabled) {
    # IndexNow key file: a random-named .txt at the web root containing the same key.
    $keyFile = Get-ChildItem -Path $script:SiteRoot -File -Filter '*.txt' | Where-Object { $_.BaseName -match '^[a-f0-9]{32}$' } | Select-Object -First 1
    if (-not $keyFile) {
        $key = [guid]::NewGuid().ToString('N')
        $keyFile = Join-Path $script:SiteRoot "$key.txt"
        Write-Utf8NoBom $keyFile $key
        Write-Output "IndexNow key file created: $key.txt (commit + deploy it, then re-run publish)"
    } else { $key = $keyFile.BaseName }
    try {
        $body = @{ host = ([uri]$domain).Host; key = $key; keyLocation = "$domain/$key.txt"; urlList = @($publishUrls) } | ConvertTo-Json
        $r = Invoke-RestMethod -Method Post -Uri 'https://api.indexnow.org/indexnow' -ContentType 'application/json' -Body $body -TimeoutSec 30
        Write-Output "IndexNow accepted $($publishUrls.Count) URL(s)."
    } catch { Write-Output "WARN: IndexNow ping failed (non-fatal): $($_.Exception.Message)" }
}

# Google: submit sitemap via Search Console API when service-account credentials exist.
$credPath = Join-Path $script:SiteRoot $cfg.gsc.credentialsFile
if (Test-Path $credPath) {
    try {
        $token = Get-GoogleAccessToken $credPath @('https://www.googleapis.com/auth/webmasters')
        $siteEnc = [uri]::EscapeDataString($cfg.gsc.siteUrl)
        $mapEnc = [uri]::EscapeDataString("$domain/sitemap.xml")
        Invoke-RestMethod -Method Put -Uri "https://www.googleapis.com/webmasters/v3/sites/$siteEnc/sitemaps/$mapEnc" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 30 | Out-Null
        Write-Output 'Google Search Console: sitemap submitted.'
    } catch { Write-Output "WARN: GSC sitemap submit failed (non-fatal; needs PowerShell 7 + valid credentials): $($_.Exception.Message)" }
} else {
    Write-Output 'Google: no credentials.json yet - sitemap will be picked up from robots.txt after deploy. (See README to enable API submit.)'
}

Write-Output '== 4/4 Git commit/push =='
if (Get-Command git -ErrorAction SilentlyContinue) {
    git -C $script:SiteRoot config user.email 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        git -C $script:SiteRoot config user.email 'seo-bot@users.noreply.github.com'
        git -C $script:SiteRoot config user.name 'X3V SEO Bot'
    }
    git -C $script:SiteRoot add -A
    $staged = git -C $script:SiteRoot status --porcelain
    if ($staged) {
        git -C $script:SiteRoot commit -m $CommitMessage
        Write-Output "Committed: $CommitMessage"
        if ($Push) { git -C $script:SiteRoot push; Write-Output 'Pushed. (Vercel/GitHub will deploy.)' }
        else { Write-Output 'Not pushed (pass -Push, or push manually).' }
    } else { Write-Output 'No changes to commit.' }
} else {
    Write-Output 'WARN: git is not installed on this machine, so nothing was committed.'
    Write-Output 'Files are ready on disk. Install Git, run `git init` + push to GitHub as in the site README,'
    Write-Output 'or let GitHub Actions (seo-publish.yml) commit and push automatically on schedule.'
}
