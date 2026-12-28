# Shared helpers for X3V SEO automation. Dot-source from other scripts.
# Compatible with Windows PowerShell 5.1 and PowerShell 7.

$script:SeoAutomationRoot = Split-Path -Parent $PSScriptRoot          # seo-automation/
$script:SiteRoot           = Split-Path -Parent $script:SeoAutomationRoot # x3v/ (deploy root)
$script:ConfigPath         = Join-Path $script:SeoAutomationRoot 'config.json'
$script:ReportsDir         = Join-Path $script:SeoAutomationRoot 'reports'
$script:DraftsDir          = Join-Path $script:SeoAutomationRoot 'drafts'

function Get-SeoConfig {
    if (-not (Test-Path $script:ConfigPath)) { throw "Missing config: $script:ConfigPath" }
    return (Get-Content $script:ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Write-Utf8NoBom([string]$Path, [string]$Content) {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Read-FileUtf8([string]$Path) { return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) }

function ConvertTo-Slug([string]$Text) {
    $s = $Text.ToLowerInvariant()
    $s = $s -replace '[^a-z0-9]+', '-'
    $s = $s.Trim('-')
    if ($s.Length -gt 70) { $s = $s.Substring(0, 70).Trim('-') }
    return $s
}

# Deterministic "last modified" for a page = date of the last git commit that
# touched it. Identical on a dev machine and in CI. (File LastWriteTime is NOT
# usable: a fresh CI checkout stamps every file with the run date, which made
# sitemap <lastmod> churn daily and broke the audit drift check.)
$script:GitLastModCache = @{}
function Get-GitLastModDate([string]$RelPath) {
    if ($script:GitLastModCache.ContainsKey($RelPath)) { return $script:GitLastModCache[$RelPath] }
    $d = $null
    if ((Test-Path (Join-Path $script:SiteRoot '.git')) -and (Get-Command git -ErrorAction SilentlyContinue)) {
        try {
            $out = git -C $script:SiteRoot log -1 --format=%cs -- $RelPath 2>$null
            if ($out -and ($out.Trim() -match '^\d{4}-\d{2}-\d{2}$')) {
                $d = [datetime]::ParseExact($out.Trim(), 'yyyy-MM-dd', $null)
            }
        } catch { $d = $null }
    }
    $script:GitLastModCache[$RelPath] = $d
    return $d
}

function Get-SitePages {
    # All deployable HTML pages under site root, excluding scratch/automation folders.
    $exclude = @('_tmp', 'seo-automation', '.git', 'node_modules', '.github')
    $pages = @()
    Get-ChildItem -Path $script:SiteRoot -Recurse -Include *.html -File | ForEach-Object {
        $rel = $_.FullName.Substring($script:SiteRoot.Length + 1)
        $top = ($rel -split '[\\/]')[0]
        if ($exclude -contains $top) { return }
        if ($_.Name -eq '_qa.html') { return }
        if ($_.Name -match '^google[0-9a-f]+\.html$') { return } # Search Console HTML-file verification, not a page
        $dir = Split-Path $rel -Parent
        if ($_.Name -eq 'index.html') {
            if ([string]::IsNullOrEmpty($dir) -or $dir -eq '.') { $url = '/' }
            else { $url = '/' + ($dir -replace '\\', '/') + '/' }
        } else {
            $url = '/' + ($rel -replace '\\', '/')
        }
        $pages += [PSCustomObject]@{
            RelPath  = ($rel -replace '\\', '/')
            UrlPath  = $url
            FullPath = $_.FullName
            FileName = $_.Name
            Is404    = ($rel -eq '404.html')
            IsBlogIndex = ($url -eq '/blog/')
            IsArticle   = ($url -match '^/blog/[^/]+/$')
            LastMod  = $_.LastWriteTime
        }
    }
    return ($pages | Sort-Object UrlPath)
}

function ConvertTo-Base64Url([byte[]]$Bytes) {
    $s = [Convert]::ToBase64String($Bytes)
    return ($s.Replace('+', '-').Replace('/', '_').TrimEnd('='))
}

function Get-GoogleAccessToken([string]$CredentialsPath, [string[]]$Scopes) {
    # Service-account OAuth using a signed JWT. Requires PowerShell 7
    # (RSA.ImportFromPem); on PS 5.1, run gsc-report/publish from GitHub Actions.
    if (-not (Test-Path $CredentialsPath)) { throw "Credentials file not found: $CredentialsPath" }
    $sa = (Get-Content $CredentialsPath -Raw -Encoding UTF8 | ConvertFrom-Json)
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $header  = '{"alg":"RS256","typ":"JWT"}'
    $scopeStr = ($Scopes -join ' ')
    $claimObj = [ordered]@{ iss = $sa.client_email; scope = $scopeStr; aud = 'https://oauth2.googleapis.com/token'
                            exp = $now + 3600; iat = $now }
    $claim = ($claimObj | ConvertTo-Json -Compress)
    $unsigned = (ConvertTo-Base64Url ([Text.Encoding]::UTF8.GetBytes($header))) + '.' +
                (ConvertTo-Base64Url ([Text.Encoding]::UTF8.GetBytes($claim)))
    $rsa = [System.Security.Cryptography.RSA]::Create()
    try { $rsa.ImportFromPem($sa.private_key) }
    catch { throw "Could not import service-account key (PowerShell 7+ required): $($_.Exception.Message)" }
    $sig = $rsa.SignData([Text.Encoding]::ASCII.GetBytes($unsigned),
                         [System.Security.Cryptography.HashAlgorithmName]::SHA256,
                         [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $jwt = $unsigned + '.' + (ConvertTo-Base64Url $sig)
    $resp = Invoke-RestMethod -Method Post -Uri 'https://oauth2.googleapis.com/token' -TimeoutSec 30 -Body @{
        grant_type = 'urn:ietf:params:oauth:grant-type:jwt-bearer'; assertion = $jwt
    }
    return $resp.access_token
}

function Write-Report([string]$Name, [string]$Markdown) {
    if (-not (Test-Path $script:ReportsDir)) { New-Item -ItemType Directory -Path $script:ReportsDir -Force | Out-Null }
    $path = Join-Path $script:ReportsDir $Name
    Write-Utf8NoBom $path $Markdown
    return $path
}
