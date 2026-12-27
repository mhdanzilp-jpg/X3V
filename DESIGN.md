# X3V Fresh Redesign — DESIGN.md

## Brief
- Subject: X3V, independent digital solutions studio, **serving Calicut businesses remotely** (no office/address shown).
- Audience: business owners in Calicut/Kozhikode searching for "custom marketing services in Calicut" and related services (websites, SEO, ads, social, branding).
- Site job: rank for the Calicut custom-marketing keyword cluster + convert to WhatsApp/contact enquiries.
- Stack: static HTML/CSS/JS, no build (existing project stack; repo deploys root files on Vercel; fastest Core Web Vitals). Motion: vanilla JS single rAF/observer driver, no dependencies.
- Production domain: https://x3v.vercel.app (custom domain deferred).

## Concept Card
- Idea: Marketing measured to fit — bespoke, not ready-made packages.
- Metaphor: Calicut's trading/tailoring heritage; the tailor's measuring tape vs off-the-rack suits.
- Signature: "Measure your fit" builder — pick business type + goals + rhythm; a tape extends and composes a custom service mix with a prefilled WhatsApp CTA. One driver state feeds tape, summary and CTA.
- Emotion: confident, warm, precise. First 3s: a real business sees itself measured, not sold a package.
- Motion verb: measure/settle — blocks slide and settle like a tape locking; chips snap in with a short turmeric tick.
- Screenshot frame: dark hero, huge "Measured to fit Calicut businesses." headline, tape graphic mid-fill.

## Art direction
- Palette: Paper #F6F1E7 (ground), Paper-2 #EDE4D3, Ink #16211B (text/dark ground), Deep #0F1A14 (dark sections), Muted #5C665F, Line rgba(22,33,27,.16). Brand hues (user-supplied, added 2026-12-27): Blue #4285F4 (dark #185ABC for text, light #8AB4F8, pale #E8F0FE), Red #EA4335 (dark #C5221F, light #F28B82, pale #FCE8E6), Yellow #FBBC04 (dark #B06000, light #FDD663, pale #FEF7E0) = primary accent/buttons/tape, Green #34A853 (dark #188038, light #81C995, pale #E6F4EA). Application: 4-segment brand bar (top of site), eyebrow ticks, tape/meter gradients, service-row and card numbers cycle blue→yellow→green→red (3-Visions coding), hero hue glows on dark. Text on paper uses dark variants for AA contrast.
- Type: Sora (display/UI, 600-800, tight tracking) + Inter (body 400/500/600). Fluid display scale clamp().
- Grid: 1240px container, 24px gutters, 12-col feel via split rows; section rhythm alternates paper/dark/paper-2.
- Shape: 14px card radius, 999px pills/chips. One radius rule.
- Motion: ease cubic-bezier(.22,1,.36,1); reveals 18px settle; marquee of areas; tape fill = driver.
- Genericness test: avoids old site's dark-neon orbit + Google-color palette entirely; light paper + turmeric + tailoring tape is ownable to Calicut trade heritage.

## SEO architecture (primary keyword: custom marketing services in calicut)
- ONE primary URL: /custom-marketing-services-calicut/ (title/H1 intent, FAQ+Service schema, internal links from home/services/footer).
- Homepage supports brand + broader digital marketing Calicut intent, links prominently to money page.
- Service pages keep slugs: website-development, seo, performance-marketing, social-media-management, branding, digital-solutions; each with honest "serving Calicut remotely" section where relevant.
- Blog cluster (AI automation ported): Calicut cost/how-to/local guides linking to money page + services.
- Schema: Organization (areaServed Calicut/Kozhikode/Kerala, no street address — service-area business), WebSite, Service, FAQPage, BreadcrumbList, BlogPosting, ItemList on blog index.
- GBP (user-side, guided separately): service-area profile, categories (Digital marketing agency, Advertising agency, Website designer), areas, services, photos, review system. Never fake address/reviews.

## Assumptions (placeholder: true — user to confirm/correct)
- Areas served: Calicut city, Kozhikode district (incl. Koyilandy, Vadakara, Mukkam, Thamarassery, Feroke, Beypore), remote across Kerala.
- Contacts (from previous homepage): email x3v@gmail.com, phone +91 86060 68133, WhatsApp +91 89217 48518.
- English copy. No prices, client counts, ratings or testimonials invented. Only real case shown: Jibru World LLP (previous site's verified scope).
- Contact form: static-site pattern — builds WhatsApp/mailto message on submit (no backend).
