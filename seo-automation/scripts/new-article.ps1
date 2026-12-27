# Generate a blog article and publish it (or save as draft).
# Modes: -FromQueue (next topic in topics.json, AI), -Title/-BodyFile (supplied content),
#        -Topic <text> (AI one-off). AI mode needs $env:OPENAI_API_KEY (or config ai.apiKeyEnv).
# Without an API key and without -BodyFile, a scaffold DRAFT is created under seo-automation/drafts/.
param(
    [switch]$FromQueue,
    [string]$Topic,
    [string]$Title,
    [string]$MetaDescription,
    [string]$Excerpt,
    [string]$Keyword,
    [string]$Category = 'Insights',
    [string]$Slug,
    [string]$BodyFile,
    [string]$Date,
    [switch]$Draft,
    [switch]$Force
)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$domain = $cfg.domain.TrimEnd('/')
$blogRoot = Join-Path $script:SiteRoot $cfg.blogDir
if (-not $Date) { $Date = (Get-Date -Format 'yyyy-MM-dd') }
$dateObj = [DateTime]::ParseExact($Date, 'yyyy-MM-dd', $null)
$dateDisplay = $dateObj.ToString('d MMMM yyyy')

$queueTopic = $null
if ($FromQueue) {
    $qPath = Join-Path $script:SeoAutomationRoot 'topics.json'
    $queue = Get-Content $qPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $queueTopic = @($queue.topics | Where-Object { $_.status -eq 'queued' }) | Select-Object -First 1
    if (-not $queueTopic) { Write-Output 'Topic queue is empty - all topics published. Add more to topics.json.'; exit 0 }
    $Topic = $queueTopic.topic; $Keyword = $queueTopic.keyword; $Category = $queueTopic.category
    $links = @($queueTopic.internalLinks)
} else { $links = @('/services/', '/contact/') }

$bodyHtml = $null; $mode = ''; $scaffold = $false
if ($BodyFile) {
    if (-not (Test-Path $BodyFile)) { throw "BodyFile not found: $BodyFile" }
    if (-not $Title) { throw '-Title is required with -BodyFile' }
    $bodyHtml = Read-FileUtf8 $BodyFile
    $mode = 'body-file'
} else {
    $apiKey = [Environment]::GetEnvironmentVariable($cfg.ai.apiKeyEnv)
    if ([string]::IsNullOrEmpty($apiKey)) { $apiKey = [Environment]::GetEnvironmentVariable('OPENAI_API_KEY') }
    if (-not [string]::IsNullOrEmpty($apiKey) -and $Topic) {
        $sys = 'You are an SEO content writer for X3V, an independent digital solutions studio in Kerala, India (website development, SEO, performance marketing, branding, social media). Write in clear British English. Never invent statistics, prices, client names, testimonials or ranking guarantees. Return ONLY a JSON object, no markdown fences.'
        $usr = @"
Write a practical, genuinely useful article about: $Topic
Target keyword: $Keyword
Requirements:
- 800-1100 words of body HTML using only h2, h3, p, ul, li, strong, a tags. No h1 (the template adds it).
- Include the internal links exactly, woven naturally into the text: $($links -join ', ')
- End with a short section on when to seek professional help, linking to /seo/ or /contact/ as appropriate.
- No fabricated numbers, prices or guarantees.
Return JSON: {"title":"<=60 chars, no site suffix","metaDescription":"140-160 chars","excerpt":"1-2 sentences, max 200 chars","bodyHtml":"..."}
"@
        $payload = @{ model = $cfg.ai.model; temperature = 0.7; messages = @(
            @{ role = 'system'; content = $sys }, @{ role = 'user'; content = $usr }) } | ConvertTo-Json -Depth 6
        $headers = @{ Authorization = "Bearer $apiKey" }
        try {
            $resp = Invoke-RestMethod -Method Post -Uri ($cfg.ai.baseUrl.TrimEnd('/') + '/chat/completions') -Headers $headers -ContentType 'application/json' -Body ([Text.Encoding]::UTF8.GetBytes($payload)) -TimeoutSec 180
            $content = $resp.choices[0].message.content
            $m = [regex]::Match($content, '(?s)\{.*\}')
            if (-not $m.Success) { throw 'AI response contained no JSON object' }
            $obj = $m.Value | ConvertFrom-Json
            $Title = $obj.title; $MetaDescription = $obj.metaDescription; $Excerpt = $obj.excerpt; $bodyHtml = $obj.bodyHtml
            $mode = 'ai'
        } catch { throw "AI generation failed: $($_.Exception.Message)" }
    } else {
        $scaffold = $true; $mode = 'scaffold-draft'
        if (-not $Title) { $Title = $Topic }
        if (-not $MetaDescription) { $MetaDescription = 'TODO: write a 140-160 character meta description.' }
        if (-not $Excerpt) { $Excerpt = 'TODO: write a one-to-two sentence introduction.' }
        $bodyHtml = @"
<h2>TODO: first section heading</h2>
<p>TODO: draft content. This scaffold was created because no AI API key was set. Replace this body, or re-run with -BodyFile once written.</p>
<h2>TODO: second section heading</h2>
<ul><li>TODO: point one</li><li>TODO: point two</li></ul>
"@
        Write-Output 'WARNING: no AI API key set and no -BodyFile given. Creating a scaffold DRAFT (not published).'
    }
}
if (-not $MetaDescription) { $MetaDescription = $Excerpt }
if (-not $Excerpt) {
    $plain = ($bodyHtml -replace '<[^>]+>', ' ') -replace '\s+', ' '
    $Excerpt = $plain.Trim().Substring(0, [Math]::Min(180, $plain.Trim().Length))
}
if (-not $Slug) { $Slug = ConvertTo-Slug $Title }

# Sanitise body HTML (defence in depth for AI/imported content)
$bodyHtml = [regex]::Replace($bodyHtml, '(?is)<(script|style|iframe)[^>]*>.*?</\1>', '')
$bodyHtml = [regex]::Replace($bodyHtml, '\son\w+\s*=\s*"[^"]*"', '')
$bodyHtml = [regex]::Replace($bodyHtml, '\son\w+\s*=\s*''[^'']*''', '')
$bodyHtml = $bodyHtml.Replace('href="javascript:', 'href="#')

$words = (($bodyHtml -replace '<[^>]+>', ' ') -split '\s+' | Where-Object { $_ }).Count
$readMin = [Math]::Max(1, [Math]::Ceiling($words / 200))

$toDraft = $Draft.IsPresent -or $scaffold -or (-not $cfg.ai.autoPublish -and $mode -eq 'ai')
$destDir = if ($toDraft) { Join-Path (Join-Path $script:DraftsDir $Slug) '' } else { Join-Path (Join-Path $blogRoot $Slug) '' }
$destFile = Join-Path $destDir 'index.html'
if ((Test-Path $destFile) -and -not $Force) { throw "Article already exists: $destFile (pass -Force to overwrite)" }

$enc = { param($s) [System.Net.WebUtility]::HtmlEncode($s) }
$esc = { param($s) ($s -replace '\\', '\\' -replace '"', '\"' -replace "`r|`n", ' ') }
$ga = ''
if ($cfg.ga4.measurementId) {
    $ga = "  <script async src=`"https://www.googletagmanager.com/gtag/js?id=$($cfg.ga4.measurementId)`"></script>`n  <script>window.dataLayer=window.dataLayer||[];function gtag(){dataLayer.push(arguments);}gtag('js',new Date());gtag('config','$($cfg.ga4.measurementId)');</script>"
}
$titleFull = $Title
if ($titleFull -notmatch '\| X3V$') { $titleFull = "$Title | X3V" }
$url = "$domain/blog/$Slug/"
$tmpl = Read-FileUtf8 (Join-Path $script:SeoAutomationRoot 'templates/article.html.tmpl')
$html = $tmpl
$html = $html.Replace('%%SCHEMA_HEADLINE%%', (& $esc $Title))
$html = $html.Replace('%%SCHEMA_DESC%%', (& $esc $MetaDescription))
$html = $html.Replace('%%TITLE%%', (& $enc $titleFull))
$html = $html.Replace('%%HEADLINE%%', (& $enc $Title))
$html = $html.Replace('%%META_DESC%%', (& $enc $MetaDescription))
$html = $html.Replace('%%EXCERPT%%', (& $enc $Excerpt))
$html = $html.Replace('%%CATEGORY%%', (& $enc $Category))
$html = $html.Replace('%%URL%%', $url)
$html = $html.Replace('%%DOMAIN%%', $domain)
$html = $html.Replace('%%DATE_ISO%%', $Date)
$html = $html.Replace('%%DATE%%', $dateDisplay)
$html = $html.Replace('%%READTIME%%', "$readMin min read")
$html = $html.Replace('%%OG_IMAGE%%', $domain + $cfg.defaultOgImage)
$html = $html.Replace('%%GA%%', $ga)
$html = $html.Replace('%%BODY%%', $bodyHtml)
$html = $html.Replace('%%WHATSAPP_NUMBER%%', $cfg.contact.whatsappNumber)
$html = $html.Replace('%%WHATSAPP_DISPLAY%%', $cfg.contact.whatsappDisplay)
$html = $html.Replace('%%CONTACT_EMAIL%%', $cfg.contact.email)
if ($html -match '%%[A-Z_]+%%') { Write-Output "WARNING: unreplaced template tokens remain: $($Matches[0])" }
Write-Utf8NoBom $destFile $html
Write-Output "Article ($mode) written: $destFile"

if ($queueTopic) {
    $queueTopic.status = if ($toDraft) { 'drafted' } else { 'published' }
    $queueTopic | Add-Member -NotePropertyName slug -NotePropertyValue $Slug -Force
    $queueTopic | Add-Member -NotePropertyName date -NotePropertyValue $Date -Force
    @{ topics = $queue.topics } | ConvertTo-Json -Depth 6 | ForEach-Object { Write-Utf8NoBom $qPath $_ }
}

if (-not $toDraft) {
    # Ensure blog index exists, then insert card after the ARTICLES:START marker
    $blogIndex = Join-Path $blogRoot 'index.html'
    if (-not (Test-Path $blogIndex)) {
        $bt = Read-FileUtf8 (Join-Path $script:SeoAutomationRoot 'templates/blog-index.html.tmpl')
        $bt = $bt.Replace('%%BLOG_TITLE%%', (& $enc 'Blog | X3V - Insights for Calicut Businesses'))
        $bt = $bt.Replace('%%BLOG_DESC%%', (& $enc 'Practical guides on custom marketing, websites, SEO and ads for businesses in Calicut and across Kerala, from X3V. No jargon, no invented numbers.'))
        $bt = $bt.Replace('%%SCHEMA_BLOG_DESC%%', (& $esc 'Practical guides on custom marketing, websites, SEO and ads for businesses in Calicut and across Kerala, from X3V.'))
        $bt = $bt.Replace('%%BLOG_URL%%', "$domain/blog/")
        $bt = $bt.Replace('%%DOMAIN%%', $domain)
        $bt = $bt.Replace('%%OG_IMAGE%%', $domain + $cfg.defaultOgImage)
        $bt = $bt.Replace('%%GA%%', $ga)
        $bt = $bt.Replace('%%WHATSAPP_NUMBER%%', $cfg.contact.whatsappNumber)
        $bt = $bt.Replace('%%WHATSAPP_DISPLAY%%', $cfg.contact.whatsappDisplay)
        $bt = $bt.Replace('%%CONTACT_EMAIL%%', $cfg.contact.email)
        Write-Utf8NoBom $blogIndex $bt
        Write-Output "Blog index created: $blogIndex"
    }
    $idx = Read-FileUtf8 $blogIndex
    if ($idx -notmatch [regex]::Escape("/blog/$Slug/")) {
        $dateShort = $dateObj.ToString('dd MMM yyyy')
        $card = "<a class=`"post-row`" href=`"/blog/$Slug/`"><span class=`"post-date`">$dateShort</span><span><h3>$(& $enc $Title)</h3><p>$(& $enc $Excerpt)</p></span><span class=`"post-arrow`" aria-hidden=`"true`">↗</span></a>"
        $idx = $idx.Replace('<!-- ARTICLES:START -->', "<!-- ARTICLES:START -->`n        $card")
        Write-Utf8NoBom $blogIndex $idx
    }
    & (Join-Path $PSScriptRoot 'update-sitemap.ps1')
    Write-Output "Published: $domain/blog/$Slug/"
} else {
    Write-Output 'Saved as DRAFT only (not in blog/, not in sitemap). To publish: copy the folder to blog/, add its card to blog/index.html, then run update-sitemap.ps1 + publish.ps1.'
}
