# Idempotent on-page fixes: domain standardisation, canonicals, OG images,
# broken mailto, placeholder footer contacts. Default is DRY-RUN; pass -Apply to write.
param([switch]$Apply)
. (Join-Path $PSScriptRoot 'lib.ps1')
$cfg = Get-SeoConfig
$domain = $cfg.domain.TrimEnd('/')
$ogImage = $domain + $cfg.defaultOgImage
$changes = @()

foreach ($p in (Get-SitePages)) {
    $txt = Read-FileUtf8 $p.FullPath
    $orig = $txt
    $expectedUrl = $domain + $p.UrlPath

    # 1. Legacy domain URLs -> configured domain
    foreach ($legacy in @($cfg.legacyDomains)) {
        if ($txt.Contains($legacy)) { $txt = $txt.Replace($legacy, $domain); $changes += "$($p.RelPath): domain $legacy -> $domain" }
    }
    # 2. Broken mailto typo from homepage schema/text
    if ($txt.Contains('mailtox3v@gmail.com')) {
        $txt = $txt.Replace('"mailtox3v@gmail.com"', '"mailto:x3v@gmail.com"')
        $txt = $txt.Replace('mailtox3v@gmail.com', "$($cfg.contact.email)")
        $changes += "$($p.RelPath): fixed broken mailto email"
    }
    # 3. Placeholder footer contacts -> real contacts from config (homepage values)
    if ($txt.Contains('hello@x3v.studio')) {
        $txt = $txt.Replace('hello@x3v.studio', $cfg.contact.email)
        $changes += "$($p.RelPath): placeholder email -> $($cfg.contact.email)"
    }
    if ($txt.Contains('wa.me/919000000000')) {
        $txt = $txt.Replace('wa.me/919000000000', "wa.me/$($cfg.contact.whatsappNumber)")
        $changes += "$($p.RelPath): placeholder WhatsApp number -> $($cfg.contact.whatsappNumber)"
    }
    if ($txt.Contains('+91 90000 00000')) {
        $txt = $txt.Replace('+91 90000 00000', $cfg.contact.whatsappDisplay)
        $changes += "$($p.RelPath): placeholder WhatsApp display -> $($cfg.contact.whatsappDisplay)"
    }
    # 3b. Google Search Console verification meta (homepage only, URL-prefix property)
    if ($p.UrlPath -eq '/' -and $cfg.gsc.verificationToken) {
        if ($txt -notmatch 'google-site-verification') {
            $meta = "  <meta name=`"google-site-verification`" content=`"$($cfg.gsc.verificationToken)`">"
            if ($txt -match '(?m)^(\s*<meta name="viewport"[^>]*>\s*)$') {
                $txt = [regex]::Replace($txt, '(?m)^(\s*<meta name="viewport"[^>]*>\s*)$', "`$1`n$meta", 1)
                $changes += "/: inserted google-site-verification meta (deploy, then click VERIFY in GSC)"
            }
        } elseif ($txt -notmatch [regex]::Escape($cfg.gsc.verificationToken)) {
            $txt = [regex]::Replace($txt, 'name="google-site-verification" content=".*?"', "name=`"google-site-verification`" content=`"$($cfg.gsc.verificationToken)`"")
            $changes += "/: updated google-site-verification token"
        }
    }
    # 3c. GA4 snippet on every page when a Measurement ID is configured
    if ($cfg.ga4.measurementId -and $txt -notmatch 'googletagmanager\.com/gtag/js') {
        $ga = "  <script async src=`"https://www.googletagmanager.com/gtag/js?id=$($cfg.ga4.measurementId)`"></script>`n  <script>window.dataLayer=window.dataLayer||[];function gtag(){dataLayer.push(arguments);}gtag('js',new Date());gtag('config','$($cfg.ga4.measurementId)');</script>`n"
        $txt = $txt.Replace('</head>', "$ga</head>")
        $changes += "$($p.RelPath): inserted GA4 gtag ($($cfg.ga4.measurementId))"
    }
    # 4. Canonical: fix wrong value, insert if missing (never on 404)
    if (-not $p.Is404) {
        if ($txt -match 'rel="canonical" href="(.*?)"') {
            if ($Matches[1] -ne $expectedUrl) {
                $txt = [regex]::Replace($txt, 'rel="canonical" href=".*?"', "rel=`"canonical`" href=`"$expectedUrl`"")
                $changes += "$($p.RelPath): canonical -> $expectedUrl"
            }
        } else {
            $txt = [regex]::Replace($txt, '(?m)^(\s*<meta name="description"[^>]*>\s*)$', "`$1`n  <link rel=`"canonical`" href=`"$expectedUrl`">", 1)
            $changes += "$($p.RelPath): inserted canonical $expectedUrl"
        }
        # 5. OG/Twitter image if missing
        if ($txt -notmatch 'property="og:image"') {
            $block = "  <meta property=`"og:image`" content=`"$ogImage`">`n  <meta property=`"og:image:width`" content=`"1200`">`n  <meta property=`"og:image:height`" content=`"630`">`n  <meta property=`"og:image:alt`" content=`"X3V - Three Visions. One Digital Future.`">"
            if ($txt -match 'property="og:url"') {
                $txt = [regex]::Replace($txt, '(?m)^(\s*<meta property="og:url"[^>]*>\s*)$', "`$1`n$block", 1)
            } else {
                $txt = [regex]::Replace($txt, '(?m)^(\s*<meta property="og:site_name"[^>]*>\s*)$', "`$1`n$block", 1)
            }
            $changes += "$($p.RelPath): added og:image"
        }
        if ($txt -notmatch 'name="twitter:image"') {
            $block = "  <meta name=`"twitter:image`" content=`"$ogImage`">"
            if ($txt -match 'name="twitter:description"') {
                $txt = [regex]::Replace($txt, '(?m)^(\s*<meta name="twitter:description"[^>]*>\s*)$', "`$1`n$block", 1)
                $changes += "$($p.RelPath): added twitter:image"
            }
        }
    }

    if ($txt -ne $orig) {
        if ($Apply) { Write-Utf8NoBom $p.FullPath $txt }
    }
}

# robots.txt - canonical form
$robotsPath = Join-Path $script:SiteRoot 'robots.txt'
$robotsNew = "User-agent: *`nAllow: /`nDisallow: /seo-automation/`n`nSitemap: $domain/sitemap.xml`n"
$robotsOld = ''
if (Test-Path $robotsPath) { $robotsOld = Read-FileUtf8 $robotsPath }
if ($robotsNew -ne $robotsOld) {
    $changes += 'robots.txt: rewritten (sitemap URL = configured domain, automation folder disallowed)'
    if ($Apply) { Write-Utf8NoBom $robotsPath $robotsNew }
}

if ($changes.Count -eq 0) { Write-Output 'No fixes needed. Everything already matches config.' }
else {
    Write-Output "$(if ($Apply) { 'APPLIED' } else { 'DRY-RUN (pass -Apply to write)' }) - $($changes.Count) change(s):"
    $changes | ForEach-Object { Write-Output "  - $_" }
}
