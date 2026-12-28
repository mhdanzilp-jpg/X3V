# X3V Keyword Research — Calicut / Kozhikode / Kerala (2026-12-28)

Method: competitor SERPs and published 2026 Kerala agency pricing guides (no paid
volume tool connected yet — treat demand as directional; refine with Search Console
query data once `GOOGLE_SERVICE_ACCOUNT_JSON` is configured). Money page:
`/custom-marketing-services-calicut/`.

## Market facts that shape every keyword

- **Two city names, one market.** Customers search both "Calicut" and "Kozhikode".
  Content must cover both spellings naturally; never keyword-stuff the business name.
- **Two audiences.** Local Malabar buyers + Gulf-based families (Dubai/Doha/Riyadh)
  researching before visits to Calicut (Karipur arrivals). A Gulf angle is a real
  differentiator competitors already use.
- **Local intent dominates.** "near me", "in Kozhikode", "best X in Calicut",
  Google Maps / Business Profile visibility decides who gets the call.
- **WhatsApp-first contact.** Enquiries close on WhatsApp; content and ads must
  route to call/WhatsApp, and measurement must count them.
- **Malayalam + English mix.** A share of searches happens in Malayalam; English-only
  sites miss customers (queued topic #5).

## Published 2026 Kerala price benchmarks (for honest cost content)

Ranges below are from multiple published agency guides (SilverHost, Riolabz via
Captica/Pappayas/MarketLube roundups), not X3V prices. Use as "market ranges" in
content; never present as our rates or guarantees.

| Service | Typical Kerala range | Notes |
|---|---|---|
| SEO (small business) | Rs 15,000–35,000 / month | Growth tiers to Rs 60,000+ |
| Social media management | Rs 15,000–50,000 / month | 8–12 posts, 1–2 platforms |
| Ads management | Flat fee or ~12% of spend | Ad budget separate, start ~Rs 15k–30k/mo |
| Full digital retainer | Rs 25,000–1,00,000+ / month | By channel count |
| Template website | Rs 20,000–60,000 one-time | 2–4 weeks |
| Custom business website | Rs 60,000–2,00,000 one-time | 5–8 weeks |
| Online store | Rs 1,20,000+ one-time | 8–14 weeks |

## Competitor landscape (Calicut SERPs, Dec 2026)

Ranking repeatedly: Ivoniz, Media 360 Concept (HiLITE), Pixel Pro Solution,
SilverHost, Captica, BrandPilot, Sizcom Digital, Bloombiz Creatives, WiseUp,
dozens of freelancers ("digital marketing expert in Calicut"). Listicles
("best digital marketing agency in Calicut") are a strong earned-link target.
Differentiation available to X3V: measured-to-fit positioning, transparent
monthly reporting, Calicut+Kozhikode+Gulf coverage, honest cost content.

## Cluster map (pillar -> blog support)

| Pillar page | Blog cluster (30-topic Jan plan in topics.json) |
|---|---|
| /seo/ | Local SEO & GBP (5), SEO cost/timeline/technical (5) |
| /website-development/ | Website cost, speed, WhatsApp conversion, e-commerce (5) |
| /social-media-management/ | Retailer rhythm, reels, WhatsApp marketing, calendars (5) |
| /performance-marketing/ | Google vs Meta, budgets, landing pages, ROI tracking (4) |
| /branding/ | Identity cost, rebranding, retail playbook (3) |
| /custom-marketing-services-calicut/ | Agency comparison, agency vs freelancer, Gulf marketing (3) + cross-links |

## Cadence: 30 blogs/month — how it runs

- Queue: 30 topics loaded in `topics.json` (status `queued`), each with keyword,
  category and internal links so every post supports a pillar + the money page.
- Automation: `seo-publish.yml` now runs **Mon–Sat 06:00 UTC** (~26 runs/month,
  1 article/run) — autonomous generation needs the `OPENAI_API_KEY` secret;
  until then only drafts are scaffolded and **no low-quality post can go live**
  (audit gate: titles, descriptions, word count, internal links must pass).
- Quality gate before any batch is pushed: `audit.ps1` must show 0 CRITICAL.
- Monthly: review GSC queries (once credentials set) and reprioritise the queue.

## Backlinks (ethical system — see backlinks/README.md)

Citations first (Google Business Profile #1, Justdial, Sulekha, IndiaMART, Clutch,
Bark), then earned links: guest contributions, partner pages, honest
best-agency listicle inclusion. No bought links, no fake reviews, exact NAP
everywhere. Owner action needed: create/verify the accounts (logins stay with X3V);
execution tracking in `backlinks/targets.csv`.
