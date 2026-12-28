# X3V SEO Automation

Fully automated SEO for the X3V static site: technical audit, on-page fixes, sitemap,
Search Console / GA4 reporting, and AI-generated blog publishing on a schedule.
PowerShell scripts (run on Windows today; same scripts run in GitHub Actions on Linux)
plus three scheduled GitHub Actions workflows. This folder is excluded from the
Vercel deployment via `../.vercelignore` and is git-ignored where it holds secrets/reports.

## Layout

```text
seo-automation/
  config.json              # domain, GSC/GA4 ids, AI settings, contact details
  topics.json              # article queue (first queued topic is taken next)
  templates/               # article + blog index HTML templates
  scripts/
    lib.ps1                # shared helpers (pages, config, UTF-8, Google auth)
    audit.ps1              # technical audit -> reports/audit-*.{md,json}
    fix.ps1                # idempotent fixes (-Apply to write; default dry-run)
    update-sitemap.ps1     # regenerate sitemap.xml + robots.txt line
    new-article.ps1        # AI article generation, or -BodyFile import, -> blog/
    publish.ps1            # sitemap + audit + IndexNow + GSC sitemap submit + git commit/push
    gsc-report.ps1         # Search Console + GA4 report -> reports/gsc-*.{md,json}
    monthly-report.ps1     # executive month-end report -> reports/monthly/monthly-YYYY-MM.{md,json}
    run-all.ps1            # master orchestrator
  reports/                 # generated reports (git-ignored)
  drafts/                  # unpublished scaffolds/drafts (git-ignored)
../.github/workflows/      # seo-audit.yml, seo-publish.yml, seo-gsc-report.yml, seo-monthly-report.yml
../vercel.json             # redirects for /digital-strategy/ and /presentation-design/
```

## One-time setup (required for autonomy)

Automation runs in GitHub Actions, so the site must live in a GitHub repo connected to Vercel:

1. Install Git, then from the `x3v/` folder: `git init`, `git add .`, commit, push to a new GitHub repo (see site README).
2. Vercel: import that repo (or connect the existing `x3v` project to it). Deploy.
   Note: the currently live site is an older codebase — deploying this repo replaces it.
3. GitHub repo secrets (Settings -> Secrets and variables -> Actions):
   - `OPENAI_API_KEY` — enables autonomous AI article publishing. Default provider is now **Groq free tier** (`ai.baseUrl`/`ai.model` in `config.json` = `api.groq.com/openai/v1` + `llama-3.3-70b-versatile`, OpenAI-compatible): create a free key at console.groq.com → API Keys, and paste it into this secret (name kept for compatibility). Or use any OpenAI-compatible key and set `ai.baseUrl`/`ai.model` accordingly.
   - `GOOGLE_SERVICE_ACCOUNT_JSON` — enables GSC sitemap submit + weekly reports (see below).
4. Search Console verification (see next section), then done — workflows run on schedule:
   audit Mondays, articles Mon–Sat (needs `OPENAI_API_KEY`), GSC report Sundays (UTC),
   monthly executive report + email on the 1st (see below).

## Search Console verification for x3v.vercel.app

`x3v.vercel.app` is a subdomain of `vercel.app`, whose DNS zone belongs to Vercel.
A DNS TXT record therefore **cannot** be added for it by anyone except Vercel.
Use a **URL-prefix property** (`https://x3v.vercel.app/`) instead. Two methods are armed in code:

- **HTML file (ready now):** `../googled6682db07b8e6101.html` sits at the site root with the
  exact content Google expects. After deploying, select "HTML file" in GSC and click VERIFY.
  Leave the file in place permanently (it is excluded from audit/sitemap automatically).
- **HTML tag:** the homepage already carries
  `<meta name="google-site-verification" content="...">` from `config.json` (`gsc.verificationToken`).
  If the token shown under GSC's "HTML tag" method differs, paste that token into
  `config.json`, re-run `fix.ps1 -Apply`, redeploy, then VERIFY.

DNS TXT verification becomes possible only for a domain you own (e.g. `x3v.studio` at its
registrar, once purchased and connected in Vercel) — switch `domain` in `config.json` then,
re-run `fix.ps1 -Apply` + `update-sitemap.ps1`, and add the TXT record at the registrar.

## Google credentials (service account)

1. Google Cloud: enable **Search Console API** (+ **Analytics Data API** for GA4 reports).
2. Create a service account + JSON key; save locally as `seo-automation/credentials.json`
   (git-ignored — never commit) and/or as the `GOOGLE_SERVICE_ACCOUNT_JSON` GitHub secret.
3. Search Console: Settings -> Users and permissions -> add the service-account email (Restricted).
4. GA4 (optional): add the same email as Viewer; set `ga4.propertyId` (`properties/123...`) in `config.json`.
   For pageview tracking set `ga4.measurementId` (`G-...`) — `fix.ps1 -Apply` then injects the
   gtag snippet into every page and the templates.

`gsc-report.ps1`/`publish.ps1` sign requests with the service-account key and need
PowerShell 7+ locally (GitHub Actions provides it); on Windows PowerShell 5.1 they degrade
gracefully with instructions.

## Local usage (Windows, no installs needed)

```powershell
cd x3v
powershell -ExecutionPolicy Bypass -File seo-automation/scripts/audit.ps1          # audit only
powershell -ExecutionPolicy Bypass -File seo-automation/scripts/fix.ps1            # dry-run fixes
powershell -ExecutionPolicy Bypass -File seo-automation/scripts/fix.ps1 -Apply     # apply fixes
powershell -ExecutionPolicy Bypass -File seo-automation/scripts/run-all.ps1 -Fix -NewArticle -Publish
powershell -ExecutionPolicy Bypass -File seo-automation/scripts/run-all.ps1 -GscReport
```

Article generation modes: `-FromQueue` (next topic, AI), `-Topic "..."` (AI one-off),
`-BodyFile body.html -Title ... -MetaDescription ...` (import written content).
Without an API key and without `-BodyFile`, a scaffold is saved under `drafts/` only.
Set `ai.autoPublish: false` in `config.json` to make AI articles land in `drafts/` for review.

Local scheduling alternative (if not using GitHub Actions): Windows Task Scheduler with
`powershell -ExecutionPolicy Bypass -File ...\run-all.ps1 -Fix -Publish` weekly.

## Sitemap lastmod & the weekly audit drift check (fixed 2026-12-28)

`<lastmod>` is now the **git commit date of the last commit that touched each page**
(`Get-GitLastModDate` in `lib.ps1`), falling back to the existing sitemap value, then
file time for genuinely new pages. Previously it used raw file `LastWriteTime`: in CI
every checkout stamps files with the run date, so the prestigious weekly "drift check"
failed on every run while nothing had actually changed. All workflows now use
`fetch-depth: 0` so per-file git history is available in CI. Drift now means a page
really changed without regenerating `sitemap.xml`.

## Monthly executive report + email (month-end)

`scripts/monthly-report.ps1` runs a fresh audit (+ GSC/GA4 when credentials exist),
then writes an executive report: KPI snapshot with month-over-month deltas, technical
health, search performance, content published/queued, indexing status, and prioritised
action items. Output: `reports/monthly/monthly-YYYY-MM.{md,json}` (committed back to
the repo by the workflow — the one exception to the reports git-ignore).

`.github/workflows/seo-monthly-report.yml` runs it on the **1st of every month**
(previous month's report), commits it, uploads a 1-year artifact, and emails it when
mail is configured:

1. Set the recipient: GitHub var `REPORT_EMAIL_TO` (or `reporting.recipientEmail` in
   `config.json`) and set `reporting.sendEmail: true` in `config.json`.
   (X3V current: recipient `x3v@gmail.com`, `sendEmail: true` — already committed.)
2. Set GitHub var `MAIL_USERNAME` (the sending Gmail address). `MAIL_SERVER` defaults
   to `smtp.gmail.com` and port to `587` for gmail.com usernames; set `MAIL_SERVER` /
   `MAIL_PORT` / `MAIL_FROM` vars only for non-Gmail SMTP.
3. Add secret `MAIL_PASSWORD` (the workflow also accepts the legacy name `SMTP_PASS`) —
   for Gmail use an **App Password** (Google Account → Security → App passwords;
   requires 2-Step Verification), never the account password.
4. Until configured, the job still succeeds: the report is in the repo + workflow
   artifact, and the run log lists exactly what is missing.

Manual run: `powershell -ExecutionPolicy Bypass -File seo-automation/scripts/run-all.ps1 -MonthlyReport`

## Fresh redesign (2026-12-27, branch `redesign`)

This automation now ships with the fresh "Bespoke Atelier" redesign (see `../DESIGN.md`) targeting
**custom marketing services in Calicut**: dedicated money page `/custom-marketing-services-calicut/`,
service-area Organization schema (no fake office address), home/services/service/blog pages in the new
design system, and this automation's templates rebuilt to match. Domain remains
`https://x3v.vercel.app`; Search Console is verified for that URL-prefix property (HTML-file method,
file live on `main` since commit `39a7558`). Deploy flow: push `redesign` branch -> Vercel preview ->
approve -> merge/push `main`.
